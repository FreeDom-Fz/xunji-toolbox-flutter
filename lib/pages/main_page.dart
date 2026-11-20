import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../search/today_page.dart';
import '../theme/app_theme.dart';
import '../theme/circle_reveal.dart';
import '../theme/seed_store.dart';
import '../theme/theme_store.dart';
import '../widgets/app_tab_bar.dart';
import '../widgets/theme_button.dart';
import 'home_page.dart';
import 'mine_page.dart';

/// 主界面：三个 Tab + 悬浮玻璃导航栏，同时负责整屏换肤
///
/// 换肤结构（对齐 Mobile UI Studio 那版）：
/// 1. 同一份场景（三 Tab + 底栏）用两套配色各渲染一遍，上下叠放，布局逐像素一致；
/// 2. 上层是目标配色，套一个 `ClipPath`，圆半径跟动画从 0 长到“圆心到四角的最远距离”；
/// 3. 主题按钮单独浮在裁剪层之上，全程只有一个按钮；
/// 4. 扩散铺满的那一帧才把主题提交给 ThemeStore，同时撤掉上层 —— 底层此刻已经是新配色，看不出切换。
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage>
    with SingleTickerProviderStateMixin {
  /// 底栏三格。标签跟着界面语言走，所以不能再是 const 表
  List<AppTabItem> _items(BuildContext context) => <AppTabItem>[
    AppTabItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: tr(context, '主页'),
    ),
    AppTabItem(
      icon: Icons.history_rounded,
      activeIcon: Icons.history_rounded,
      label: tr(context, '记录'),
    ),
    AppTabItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: tr(context, '我的'),
    ),
  ];

  /// 按钮直径 44，右边距与主页标题栏一致（16）
  static const double _buttonSize = 44;
  static const double _edge = 16;
  static const double _titleBarTop = 8;
  static const double _titleBarHeight = 52;

  int _index = 0;
  bool _revealing = false;

  /// 「我的」在 `_items` 里的位置。卡片翻面后要能复位，这一页得知道自己在不在前台。
  static const int _mineIndex = 2;

  /// 首页整体滚动偏移。换肤时新旧两套场景共用这个值，避免扩散层从顶部起跳。
  final ValueNotifier<double> _homeOffset = ValueNotifier<double>(0);

  /// 首页左卡的当前页（打卡 / 待办）。第三处必须跨场景共享的 UI 状态：
  /// 它同样不存在任何 store 里，只活在组件 State 里，不共享就会在扩散时露回第一页。
  final ValueNotifier<int> _swipePage = ValueNotifier<int>(0);

  /// 扩散开始时驱动离屏场景对齐上面两条偏移。
  final ValueNotifier<int> _syncTick = ValueNotifier<int>(0);

  /// 首页「最近记录 → 全部」切到记录 Tab；保持同一个回调实例，避免换肤场景被反复重建。
  void _openRecords() => _selectTab(1);

  /// 按钮自身的形态（true = 深色态 / 太阳）。只在换肤动画那 900ms 里作数：
  /// 动画结束后一切以真实主题为准，否则去「我的」里改了外观、再回主页，
  /// 按钮会拿旧值决定底色，黑底太阳压在白页面上。
  bool? _iconDarkOverride;

  /// 换肤提交那一帧先用本地亮度顶住。
  ///
  /// `ThemeStore.setDark` 要等 MaterialApp 重建一层才让 `Theme.of` 变，
  /// 而扩散层是当场撤掉的；不顶这一帧，铺满之后会闪回一次旧配色。
  bool? _visualDark;

  /// 当前实际亮度：本地覆盖优先，其余时候跟外层主题。
  bool get _isDark =>
      _visualDark ?? (Theme.of(context).brightness == Brightness.dark);

  /// 两套场景的 Widget 缓存（键 = 种子色 | 亮度 | 当前 Tab）。同一实例重复传入时子树不重建。
  String? _sceneKey;
  Widget? _sceneBase;
  Widget? _sceneTarget;

  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: RevealSpec.duration,
  )..addStatusListener(_onRevealStatus);

  void _onRevealStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    final bool target = _iconDarkOverride ?? !_isDark;
    // 扩散铺满，这一帧提交主题；此时上层正好遮住整屏，撤掉它和提交落在同一帧。
    // 本地亮度也在同一帧生效，底层场景才会用新配色重建 —— 否则会有一帧旧色。
    ThemeStore.instance.setDark(target);
    setState(() {
      _revealing = false;
      _iconDarkOverride = null;
      _visualDark = target;
    });
    _reveal.reset();
    _syncTick.value++;
    // 下一帧 `Theme.of` 已经追上新主题，本地覆盖可以撤了。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _revealing) return;
      if (_visualDark != null) setState(() => _visualDark = null);
    });
  }

  void _toggleTheme() {
    if (_revealing || _reveal.isAnimating) {
      return;
    }
    final bool committedDark = _isDark;
    setState(() {
      _revealing = true;
      _iconDarkOverride = !committedDark;
    });
    _reveal.forward(from: 0);
    // 目标场景首帧才解除 Offstage 并完成布局；等这一帧过去再让它对齐滚动位置。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTick.value++;
    });
  }

  void _selectTab(int index) {
    setState(() => _index = index);
  }

  /// 两次返回之间的窗口：窗口内再退一次才真的退出。
  static const Duration _exitWindow = Duration(milliseconds: 2500);

  DateTime? _exitArmedAt;

  bool _exitHint = false;
  Timer? _exitHintTimer;

  /// 首页很轻，误滑一下就关掉会丢正在看的这一屏：第一次返回只提示，第二次才走。
  void _onBackRequested() {
    final DateTime now = DateTime.now();
    final DateTime? armed = _exitArmedAt;
    if (armed != null && now.difference(armed) <= _exitWindow) {
      SystemNavigator.pop();
      return;
    }
    _exitArmedAt = now;
    _showExitHint();
  }

  /// 提示条自己画，不走 SnackBar：SnackBar 只能定宽，六个字塞进去是左对齐，
  /// 宽度多余的部分全堆在右边，左右内边距就不等了。这里宽度跟着文字走，
  /// 左右各留 18，怎么换字体都是等宽的。
  void _showExitHint() {
    _exitHintTimer?.cancel();
    if (!_exitHint) {
      setState(() => _exitHint = true);
    }
    // 和「两次返回」的窗口同一时段：窗口过去，提示跟着收掉。
    _exitHintTimer = Timer(_exitWindow, () {
      if (!mounted) return;
      setState(() => _exitHint = false);
    });
  }

  Widget _exitPill(BuildContext context) {
    final SnackBarThemeData snack = Theme.of(context).snackBarTheme;
    final ShapeBorder? shape = snack.shape;
    final BorderRadius radius = shape is RoundedRectangleBorder
        ? shape.borderRadius as BorderRadius? ?? BorderRadius.circular(14)
        : BorderRadius.circular(14);
    final BorderSide side = shape is RoundedRectangleBorder
        ? shape.side
        : BorderSide.none;
    return Material(
      type: MaterialType.transparency,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: snack.backgroundColor ?? const Color(0xFF24272E),
          borderRadius: radius,
          border: side.width > 0 ? Border.fromBorderSide(side) : null,
          boxShadow: (snack.elevation ?? 0) > 0
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Text(
          tr(context, '再滑一次退出'),
          style: (snack.contentTextStyle ?? const TextStyle(fontSize: 13.5))
              .copyWith(decoration: TextDecoration.none),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _exitHintTimer?.cancel();
    SeedStore.instance.seed.removeListener(_onSeedChanged);
    ThemeStore.instance.mode.removeListener(_onModeChanged);
    _homeOffset.dispose();
    _swipePage.dispose();
    _syncTick.dispose();
    _reveal.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    SeedStore.instance.seed.addListener(_onSeedChanged);
    ThemeStore.instance.mode.addListener(_onModeChanged);
  }

  /// 主题从别处（「我的」里的外观档位）改掉时，本地覆盖必须让位给真实主题。
  void _onModeChanged() {
    if (_revealing || _reveal.isAnimating) return;
    if (_visualDark != null && mounted) setState(() => _visualDark = null);
  }

  void _onSeedChanged() {
    if (mounted) setState(() {});
  }

  /// 一份完整的场景。`palette` 决定配色，`brightness` 让里面的 `paletteOf(context)` 取到同一套。
  Widget _scene(
    AppPalette palette,
    Brightness brightness, {
    required bool reportOffsets,
  }) {
    return Theme(
      data: buildAppTheme(palette, brightness),
      // 上层必须自带底色：否则裁出来的圆里只有卡片换色，页底还是透出下层旧配色
      child: ColoredBox(
        color: palette.surface,
        child: Scaffold(
          backgroundColor: palette.surface,
          body: Stack(
            children: [
              Positioned.fill(
                child: IndexedStack(
                  index: _index,
                  children: [
                    HomePage(
                      homeOffset: _homeOffset,
                      swipePage: _swipePage,
                      syncTick: _syncTick,
                      reportOffsets: reportOffsets,
                      onOpenRecords: _openRecords,
                    ),
                    const TodayPage(),
                    MinePage(active: _index == _mineIndex),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AppTabBar(
                  selected: _index,
                  onSelect: _selectTab,
                  palette: palette,
                  items: _items(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool committedDark = _isDark;
    // 两套叠放的场景都由同一个种子色派生：换种子时整站（主页 / 认知树 / 底栏）一起换色
    final Color seed = SeedStore.instance.seed.value;
    final AppPalette basePalette = AppPalette.fromSeed(
      seed,
      committedDark ? Brightness.dark : Brightness.light,
    );
    final AppPalette targetPalette = AppPalette.fromSeed(
      seed,
      committedDark ? Brightness.light : Brightness.dark,
    );
    final Brightness baseBrightness = committedDark
        ? Brightness.dark
        : Brightness.light;
    final Brightness targetBrightness = committedDark
        ? Brightness.light
        : Brightness.dark;
    final double topInset = MediaQuery.paddingOf(context).top;
    final bool iconDark = _revealing
        ? (_iconDarkOverride ?? committedDark)
        : committedDark;

    return PopScope(
      // 这里永远不允许直接 pop：交给下面的回调决定是提示还是真退出。
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _onBackRequested();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final Size size = Size(constraints.maxWidth, constraints.maxHeight);
          // 按钮中心 = 扩散圆心
          final Offset center = Offset(
            size.width - _edge - _buttonSize / 2,
            topInset + _titleBarTop + _titleBarHeight / 2,
          );
          final double reach = RevealSpec.reach(center, size);

          // 两套场景缓存成同一个 Widget 实例：只要种子色 / 亮度 / 当前 Tab 没变，
          // 下次 build 传下去的还是同一个实例，Flutter 会直接跳过整棵子树的重建。
          // 否则每次点按钮都会把两套完整场景重新 build 一遍（真机上就是开头那一下顿）。
          final String sceneKey =
              '${seed.toARGB32()}|$committedDark|$_index|${LanguageStore.instance.language.value.name}';
          if (sceneKey != _sceneKey) {
            _sceneKey = sceneKey;
            _sceneBase = RepaintBoundary(
              child: _scene(basePalette, baseBrightness, reportOffsets: true),
            );
            _sceneTarget = RepaintBoundary(
              child: _scene(
                targetPalette,
                targetBrightness,
                reportOffsets: false,
              ),
            );
          }
          final Widget baseScene = _sceneBase!;
          final Widget targetScene = _sceneTarget!;

          return Stack(
            children: [
              Positioned.fill(child: baseScene),

              // 扩散期间吞掉底层点击，避免中途切 Tab 或重复触发
              if (_revealing)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                  ),
                ),

              // 目标配色那层，只露出圆内一块；场景用 child 传入，逐帧只有裁剪在变。
              // 用 Offstage 常驻：点击时它的 Element 树已经建好、布局过，只是不绘制，
              // 动画第一帧就不会再花几十毫秒去新建一棵完整场景（那正是“起手卡一下”的来源）。
              Positioned.fill(
                child: IgnorePointer(
                  child: Offstage(
                    offstage: !_revealing,
                    child: AnimatedBuilder(
                      animation: _reveal,
                      child: targetScene,
                      builder: (context, child) {
                        final double radius =
                            reach * RevealSpec.curve.transform(_reveal.value);
                        if (radius <= 0) {
                          return const SizedBox.expand();
                        }
                        return ClipPath(
                          clipper: CircleRevealClipper(
                            center: center,
                            radius: radius,
                          ),
                          child: child,
                        );
                      },
                    ),
                  ),
                ),
              ),

              // 按钮浮在裁剪层之上：全程只有一个，不会被裁掉；只重绘按钮自己这一小块
              if (_index == 0)
                Positioned(
                  left: size.width - _edge - _buttonSize,
                  top:
                      topInset +
                      _titleBarTop +
                      (_titleBarHeight - _buttonSize) / 2,
                  child: AnimatedBuilder(
                    animation: _reveal,
                    builder: (context, _) {
                      // 图标层与扩散共用这个控制器，只是曲线不同：同一帧起跑、同一帧收尾
                      final double progress = RevealSpec.iconCurve.transform(
                        _reveal.value,
                      );
                      final double startProgress = committedDark ? 1.0 : 0.0;
                      final double endProgress = iconDark ? 1.0 : 0.0;
                      final double iconProgress =
                          startProgress +
                          (endProgress - startProgress) * progress;
                      return ThemeButton(
                        dark: iconDark,
                        progress: iconProgress,
                        mono: paletteOf(context).mono,
                        onTap: _toggleTheme,
                      );
                    },
                  ),
                ),

              // 底部居中的短胶囊，浮在底栏上方；宽度跟着文字走，左右内边距相等
              if (_exitHint)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 104,
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 180),
                      child: Center(child: _exitPill(context)),
                      builder: (context, t, child) => Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, (1 - t) * 10),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
