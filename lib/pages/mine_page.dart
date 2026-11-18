import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../app_info.dart';
import '../backup/backup_page.dart';
import '../export/data_export_page.dart';
import '../review/review_models.dart';
import '../review/review_service.dart';
import '../review/year_review_page.dart';
import '../search/search_service.dart';
import '../theme/app_theme.dart';
import '../theme/seed_store.dart';
import '../theme/theme_store.dart';
import 'about_page.dart';

/// 顶部双面卡的高度（两面共用）。
///
/// 正面是一张名片（字标 + 名称/徽章 + 副标题 + 版本行），内容约 63；
/// 背面两段（年份与入口、三列数字），内容约 73，空态再加一行提示到 90。
/// 取 122 让两面都放得下、上下各留一段呼吸（卡太矮时三行字会挤成一坨，
/// 用户实拍点名过）；一旦两面各按自己的内容定高，翻转时卡会长高/缩矮，
/// 下面整页跟着跳一下，这是用户明确不要的观感。改字号时把这里跟着调，
/// 别退回 `AnimatedSize`。
const double _faceHeight = 122;

/// 「我的」页：外观与主题配色板
///
/// 取色链路：种子色 → `ColorScheme.fromSeed(seedColor:, brightness:)` → 组件只引用
/// 角色名（surface / surfaceContainer / onSurface / primary …），页面里不出现写死的颜色。
/// 所以换种子只换一套 token，整页所有模块同时跟着变。
///
/// 深浅不是两套颜色：同一颗种子、同一色相，只换 tone（brightness）。
/// 换色/换档统一走 `AnimatedTheme` 320ms，`ColorScheme` 在这里被逐色插值，不会硬切。
class MinePage extends StatelessWidget {
  const MinePage({super.key, this.active = true});

  /// 这一页是否正在前台显示。`IndexedStack` 里三个 Tab 常驻，翻过面的卡片
  /// 不会因为离开页面自己复位，所以由外层在切回「我的」时告诉它「到你了」。
  final bool active;

  /// 颜色过渡时长（提示词要求 320ms）
  static const Duration colorTransition = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        SeedStore.instance.seed,
        ThemeStore.instance.mode,
      ]),
      builder: (context, _) {
        final Color seed = SeedStore.instance.seed.value;
        final ThemeMode mode = ThemeStore.instance.mode.value;
        // 「系统默认」是真的跟随系统：这里读平台亮度，系统切换时本页自己跟着变
        final Brightness brightness = switch (mode) {
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
          ThemeMode.system => MediaQuery.platformBrightnessOf(context),
        };

        // Flutter 端直接用 Material 3 的 HCT 推导；Web/RN 那边用「种子 → HSL → 按角色分配 tone」
        // 近似同一套角色名（浓度 65% 是那套近似算法的参数），这里交给 fromSeed 处理。
        final AppPalette palette = AppPalette.fromSeed(
          seed,
          brightness,
          mono: SeedStore.instance.isMono,
        );

        return AnimatedTheme(
          data: buildAppTheme(palette, brightness),
          duration: colorTransition,
          child: _Board(mode: mode, seed: seed, active: active),
        );
      },
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({required this.mode, required this.seed, required this.active});

  final ThemeMode mode;
  final Color seed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
          children: [
            Text(
              '我的',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 18),
            // 先给「我」一个交代：这一页原本只有设置，没有任何属于使用者的东西。
            // 正面是名片，点一下翻到背面才是今年的统计；数字取年视图那份口径，
            // 不新增存储、不自造第二套算法。
            _YearGlance(active: active),
            const SizedBox(height: 12),
            _SectionLabel('外观与主题'),
            const SizedBox(height: 8),
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AppearanceSegments(mode: mode),
                  _Divider(color: scheme.outline),
                  _SeedRow(seed: seed),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionLabel('数据与迁移'),
            const SizedBox(height: 8),
            _Card(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const BackupPage()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 19,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            '备份与迁移',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _Card(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DataExportPage(),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.file_download_outlined,
                            size: 19,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            '导出数据',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SectionLabel('关于'),
            const SizedBox(height: 8),
            _Card(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _AboutTile(
                    icon: Icons.info_outline,
                    title: '关于我们',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutPage(),
                      ),
                    ),
                  ),
                  const _AboutTile(
                    icon: Icons.refresh,
                    title: '检查更新',
                    note: '更新检查稍后接入',
                  ),
                  const _AboutTile(
                    brand: FontAwesomeIcons.github,
                    title: '项目开源',
                    note: '源码地址待补',
                    external: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部那张双面卡：正面是这 App 的名片，点一下翻 180°，背面是今年的统计。
///
/// 数字走 [ReviewService.year]，和年视图、年度卡片是同一套口径——这里不新增存储，
/// 也不自己数一遍，免得三处数字对不上。各 store 由 [SearchService.ensureLoaded] 补齐：
/// 冷启动直接从这一页进来时列表还是空的，所以先加载再显示，加载期间给「—」而不是 0。
class _YearGlance extends StatefulWidget {
  const _YearGlance({required this.active});

  /// 见 [MinePage.active]：从别的 Tab 切回来时，把卡片归位成正面。
  final bool active;

  @override
  State<_YearGlance> createState() => _YearGlanceState();
}

class _YearGlanceState extends State<_YearGlance> {
  YearReview? _review;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await SearchService.ensureLoaded();
    if (!mounted) return;
    setState(() => _review = ReviewService.year(DateTime.now().year));
  }

  @override
  Widget build(BuildContext context) {
    return _FlipCard(
      key: const ValueKey<String>('mine_card'),
      active: widget.active,
      front: const _MeCard(),
      back: _GlanceFace(review: _review),
    );
  }
}

/// 双面卡：绕竖直轴翻 180°。
///
/// 两面共用 [_faceHeight] 这一个高度，翻转过程中外面那层尺寸不变，
/// 否则高度一缩一涨会把下面的内容一起顶动。90° 时切面，避免看到镜文字。
class _FlipCard extends StatefulWidget {
  const _FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.active,
  });

  final Widget front;
  final Widget back;

  /// 由外层告诉它「这一页回到前台了」：翻过面的卡要自己转回正面。
  final bool active;

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _flip,
    curve: Curves.easeInOutCubic,
  );
  bool _pressed = false;

  @override
  void didUpdateWidget(_FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 从别的 Tab 切回来：直接归位成正面，不播「倒着翻回去」的动画
    if (widget.active && !oldWidget.active) _flip.value = 0;
  }

  @override
  void dispose() {
    _curve.dispose();
    _flip.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_flip.isAnimating) return; // 连点不叠动画
    if (_flip.value < 0.5) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '名片与今年的回顾，点一下互相翻面',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          // 两面同一高度：翻转只发生在这张卡的 3D 旋转里，
          // 卡本身不长不缩，下面的内容一个像素都不动
          child: SizedBox(
            height: _faceHeight,
            child: AnimatedBuilder(
              animation: _curve,
              builder: (context, _) {
                final double t = _curve.value;
                final bool showFront = t < 0.5;
                return Transform(
                  alignment: Alignment.center,
                  // 透视系数越小透视越强；0.0012 是卡片翻转的常用量
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(t * math.pi),
                  child: showFront
                      ? widget.front
                      // 转过去的那半程背面本来就是反的，再转 180° 把字正回来
                      : Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..rotateY(math.pi),
                          child: widget.back,
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片正面：App 名片。头像位置先用字标——还没有美术图标资源，
/// 等有图了把 [_AppMark] 换成 `Image.asset` 就行，其余布局不用动。
///
/// 排法照用户给的参考图：左边一块标，右边三行文案（名称 + 徽章 / 副标题 /
/// 版本行），整组在卡内垂直居中。
///
/// 行距是这里最要紧的参数：用户实拍反馈过「三行挤在一起」。名称与副标题
/// 之间给 7、副标题与版本行给 4——差一档是为了让「名称」独立成块，
/// 下面两行读成一组说明；卡高（[_faceHeight]）跟着抬到 122 供这层呼吸。
/// 想再松就一起抬这两处，别只动卡高，否则字还是挤在中间。
class _MeCard extends StatelessWidget {
  const _MeCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return _HeroCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _AppMark(),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            kAppName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const _Badge(kBadgeLabel),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      kAppTagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      kVersionLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.35,
                        letterSpacing: 0.1,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 卡片的背面：今年的统计 + 直达年度回顾。
class _GlanceFace extends StatelessWidget {
  const _GlanceFace({required this.review});

  final YearReview? review;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final YearReview? r = review;
    final int year = r?.year ?? DateTime.now().year;

    return _HeroCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        // 顶行（年份 + 入口）贴顶、三列贴底；有数据时不留第三段说明，
        // 空态与加载态才补一行提示，那两行只在这种时候才有信息价值
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$year 年',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => YearReviewPage(initialYear: year),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 4, 5, 4),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '年度回顾',
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 1),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _GlanceCell(
                  value: r?.activeDays,
                  unit: '天',
                  label: '有记录',
                ),
              ),
              Expanded(
                child: _GlanceCell(value: r?.records, unit: '条', label: '记录'),
              ),
              Expanded(
                child: _GlanceCell(value: r?.checkins, unit: '次', label: '打卡'),
              ),
            ],
          ),
          if (r == null) ...[
            const SizedBox(height: 4),
            _GlanceNote('正在读取本机数据…'),
          ] else if (r.activeDays == 0) ...[
            const SizedBox(height: 4),
            _GlanceNote('今年还没有记录，从今天开始记一条'),
          ],
        ],
      ),
    );
  }
}

/// 字标，顶 App 图标的位置：圆角方块 + 「寻」字。
class _AppMark extends StatelessWidget {
  const _AppMark();

  @override
  Widget build(BuildContext context) {
    // 底色和字色都取调色板里的角色色，不再用 `primaryContainer`：
    // 黑白配色是灰色种子派生的，浅色下 primaryContainer 与卡片底
    // （surfaceContainer）几乎同色，方块整个消失，只剩一个孤零零的「寻」。
    // 黑白下再深一档用 `cardStroke`（浅 #E6E6E6 / 深 #2E2E2E）：
    // `iconTileBg` 在黑白浅色下是 #ECECEC，对卡底 #F2F2F2 只差 6 级，
    // 实机上仍像“没有底”；换成描边色后浅色差 12 级、深色差 20 级，
    // 与全站卡片的描边同一层级，54 的方块足够立住。
    // 彩色主题下 `iconTileBg` 是种子色薄化的方块，本来就分得开，保持不动。
    final AppPalette palette = paletteOf(context);
    final Color tile = palette.mono ? palette.cardStroke : palette.iconTileBg;
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tile,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Text(
        '寻',
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
      ),
    );
  }
}

/// 名称旁的小徽章，对应参考图里「PRO」那一格的位置。
class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: scheme.outlineVariant, width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          height: 1.3,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 背面底部的一行短提示。只有「还在读」和「今年没记录」两种情况会用到，
/// 有数据时不渲染这一行——统计口径那句被用户点名删掉了，别再塞回来。
class _GlanceNote extends StatelessWidget {
  const _GlanceNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 10,
        height: 1.3,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

/// 摘要里的一个数字：大字数值 + 小字单位（基线对齐），下面一行标签。
class _GlanceCell extends StatelessWidget {
  const _GlanceCell({
    required this.value,
    required this.unit,
    required this.label,
  });

  /// 空值表示还在加载。别把「还没读出来」画成 0，那会变成另一条假信息。
  final int? value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final int? v = value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              v == null ? '—' : '$v',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.15,
                letterSpacing: -0.5,
                // 等宽数字：三个数位数不同也不会左右晃。
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                color: (v != null && v == 0)
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              unit,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.3,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            height: 1.3,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 「关于」卡里的一行：图标底 + 标题（可带一句说明）+ 右侧箭头。
///
/// [onTap] 为空时整行不可点——检查更新、项目开源这轮只是占位，
/// 挂上水波却什么都不发生，比不能点更糟；等真接上功能，补一个回调就行。
/// [external] 为真时右侧换成外链图标，提示「点了会跳出 App」。
///
/// 图标两种来源：Material 的 [icon]，或品牌图标 [brand]（Font Awesome）。
/// 后者要给 [FaIcon] 而不是 `Icon`——Font Awesome 的字形不是正方形，
/// 塞进 Material `Icon` 的方形盒子里会被裁边。
class _AboutTile extends StatelessWidget {
  const _AboutTile({
    this.icon,
    this.brand,
    required this.title,
    this.note,
    this.external = false,
    this.onTap,
  }) : assert(icon != null || brand != null, '图标二选一');

  final IconData? icon;
  final FaIconData? brand;
  final String title;
  final String? note;
  final bool external;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color glyphColor = scheme.onSurfaceVariant;

    final Widget body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: brand != null
                ? FaIcon(brand, size: 19, color: glyphColor)
                : Icon(icon, size: 19, color: glyphColor),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                if (note != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    note!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            external ? Icons.open_in_new : Icons.chevron_right_rounded,
            size: external ? 15 : 20,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: body,
      ),
    );
  }
}

/// 彩色小标题（颜色取 primary）
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

/// 大圆角卡：底色 surfaceContainer、圆角 18、内边距 12
/// 顶部双面卡的底：比普通 [_Card] 更「有实体感」一点。
///
/// 圆角 20、一圈 `outlineVariant` 细边、一层很淡的落影。纯色圆角块在浅色下
/// 和页面底几乎同色，卡就「贴」在背景上；描边 + 落影给了它一层边界，
/// 深色下也靠这圈边把卡从底色里提出来。阴影用 `scheme.shadow`，翻面时
/// 跟着卡一起转，不会出现「影子留在原地」。
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      // 两面都撑满 [_faceHeight]，内部靠 spaceBetween 分配留白
      alignment: Alignment.topLeft,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.75),
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(12)});

  final Widget child;

  /// 默认 12。摘要卡信息密度高，单独给大一点的呼吸，不改其它块的既有观感。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(height: 1, color: color),
    );
  }
}

/// 三档外观分段控件
class _AppearanceSegments extends StatelessWidget {
  const _AppearanceSegments({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const labels = <ThemeMode, String>{
      ThemeMode.system: '系统默认',
      ThemeMode.light: '浅色',
      ThemeMode.dark: '深色',
    };

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.outline, width: 1),
      ),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Expanded(
              child: _Segment(
                label: entry.value,
                selected: mode == entry.key,
                onTap: () => ThemeStore.instance.setMode(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MinePage.colorTransition,
        curve: Curves.easeOut,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? scheme.outline : Colors.transparent,
            width: 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: AnimatedDefaultTextStyle(
          duration: MinePage.colorTransition,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// 一行色块：直径 42、两端对齐、下方带名称
class _SeedRow extends StatelessWidget {
  const _SeedRow({required this.seed});

  final Color seed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final option in SeedStore.options)
          _Swatch(
            option: option,
            selected: option.color.toARGB32() == seed.toARGB32(),
          ),
      ],
    );
  }
}

class _Swatch extends StatefulWidget {
  const _Swatch({required this.option, required this.selected});

  final SeedOption option;
  final bool selected;

  @override
  State<_Swatch> createState() => _SwatchState();
}

class _SwatchState extends State<_Swatch> {
  /// 七个色点要在一行内放下：38 + 4 的外环，总宽 42
  static const double _diameter = 38;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool mono = widget.option.mono;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AppPalette monoPalette = AppPalette.fromSeed(
      widget.option.color,
      Theme.of(context).brightness,
      mono: mono,
    );
    // 黑白不能借用 fromSeed 的 primaryContainer：灰种子在 HCT 里仍可能带出
    // 一点冷色。这里直接用中性墨色 + 中性浅灰，保证色点本身也是黑白。
    final Color topColor = mono ? monoPalette.brandBlue : widget.option.color;
    final Color bottom = mono
        ? monoPalette.surfaceContainer
        : ColorScheme.fromSeed(
            seedColor: widget.option.color,
            brightness: Brightness.light,
          ).primaryContainer;
    final Color monoBadge = isDark ? monoPalette.iconTileBg : Colors.white;
    final Color monoCheck = isDark ? Colors.white : Colors.black;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () => SeedStore.instance.setSeed(widget.option.color),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          width: _diameter + 4,
          child: Column(
            children: [
              AnimatedContainer(
                duration: MinePage.colorTransition,
                curve: Curves.easeOut,
                width: _diameter + 4,
                height: _diameter + 4,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // 选中的亮环：2px primary，外面留 1px 空隙
                  border: Border.all(
                    color: widget.selected
                        ? scheme.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: AnimatedContainer(
                  duration: MinePage.colorTransition,
                  curve: Curves.easeOut,
                  width: _diameter,
                  height: _diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.outline, width: 1),
                  ),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // 上深下浅，硬边（不是渐变）
                        CustomPaint(
                          painter: _TwoTonePainter(
                            top: topColor,
                            bottom: bottom,
                          ),
                        ),
                        AnimatedOpacity(
                          duration: MinePage.colorTransition,
                          opacity: widget.selected ? 1 : 0,
                          child: Center(
                            child: mono
                                ? Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: monoBadge,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 13,
                                      color: monoCheck,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              AnimatedDefaultTextStyle(
                duration: MinePage.colorTransition,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: widget.selected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: widget.selected
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                child: Text(widget.option.name, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 双色圆点：上半种子色、下半 primaryContainer，中间是硬边
class _TwoTonePainter extends CustomPainter {
  const _TwoTonePainter({required this.top, required this.bottom});

  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.height / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
    paint.color = top;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, half), paint);
    paint.color = bottom;
    canvas.drawRect(Rect.fromLTWH(0, half, size.width, half), paint);
  }

  @override
  bool shouldRepaint(covariant _TwoTonePainter old) =>
      old.top != top || old.bottom != bottom;
}
