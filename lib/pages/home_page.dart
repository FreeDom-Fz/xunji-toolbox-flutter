import 'package:flutter/material.dart';

import '../calc/pages/calc_hub_page.dart';
import '../countdown/countdown_router.dart';
import '../fit/fit_router.dart';
import '../focus/focus_router.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../mistake/mistake_router.dart';
import '../search/search_page.dart';
import '../theme/app_theme.dart';
import '../work/work_router.dart';
import 'cognition_tree_page.dart';

/// 主页：置顶标题栏（左软件名 / 右侧留给浮动的主题按钮）+「认知树」入口卡片
///
/// 主题按钮不在这里画：换肤时它必须浮在圆形裁剪层之上，所以由 `MainPage` 摆在
/// 同一位置（右边距 16、标题栏正中）。这里只留一个 44×44 的空位。
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.homeOffset});

  /// 换肤时旧场景与新场景各有一份首页。两条滚动位置通过同一个 notifier 同步，
  /// 否则扩散层会从顶部起跳，主题提交后再跳回原来的底部位置。
  final ValueNotifier<double>? homeOffset;

  static const double themeButtonSlot = 44;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ScrollController _scroll = ScrollController(initialScrollOffset: widget.homeOffset?.value ?? 0);
  bool _applyingExternal = false;

  @override
  void initState() {
    super.initState();
    widget.homeOffset?.addListener(_applyExternalOffset);
    _scroll.addListener(_reportOffset);
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.homeOffset != widget.homeOffset) {
      oldWidget.homeOffset?.removeListener(_applyExternalOffset);
      widget.homeOffset?.addListener(_applyExternalOffset);
    }
  }

  void _reportOffset() {
    if (_applyingExternal || widget.homeOffset == null) return;
    final double value = _scroll.offset;
    if ((widget.homeOffset!.value - value).abs() > 0.5) {
      widget.homeOffset!.value = value;
    }
  }

  void _applyExternalOffset() {
    final ValueNotifier<double>? source = widget.homeOffset;
    if (source == null || !mounted || !_scroll.hasClients) return;
    final ScrollPosition position = _scroll.position;
    if (!position.hasContentDimensions) return;
    final double target = source.value.clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if ((position.pixels - target).abs() < 0.5) return;
    _applyingExternal = true;
    _scroll.jumpTo(target);
    _applyingExternal = false;
  }

  @override
  void dispose() {
    widget.homeOffset?.removeListener(_applyExternalOffset);
    _scroll.removeListener(_reportOffset);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 置顶标题栏
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              height: 52,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '寻烬工具箱',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('home_search'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: '/search'),
                        builder: (_) => const SearchPage(),
                      ),
                    ),
                    tooltip: '搜索',
                    icon: Icon(Icons.search_rounded, size: 21, color: palette.textSecondary),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(width: HomePage.themeButtonSlot, height: HomePage.themeButtonSlot),
                ],
              ),
            ),
          ),
          // 九张入口卡：窄屏或大字号下会撑不下，所以卡片区改为可滚动
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey<String>('home_scroll'),
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 认知树入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.account_tree_rounded,
                      title: '认知树',
                      subtitle: '按层级整理你的知识结构',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/cognition'),
                          builder: (_) => const CognitionTreePage(),
                        ),
                      ),
                    ),
                  ),
                  // 计算器入口（财税计算是其中的一个分区）
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.calculate_rounded,
                      title: '计算器',
                      subtitle: '财税 · 贷款 · 换算 · 比价',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc'),
                          builder: (_) => const CalcHubPage(),
                        ),
                      ),
                    ),
                  ),
                  // 记账入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.receipt_long_rounded,
                      title: '记账',
                      subtitle: '流水 · 分类 · 统计 · 预算',
                      onTap: () => LedgerRouter.open(context),
                    ),
                  ),
                  // 工时与工资入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.engineering_rounded,
                      title: '工时与工资',
                      subtitle: '记班次 · 算工时 · 一键记成一笔收入',
                      onTap: () => WorkRouter.open(context),
                    ),
                  ),
                  // 学习专注入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.timer_rounded,
                      title: '学习专注',
                      subtitle: '番茄计时 · 科目记录 · 连续天数',
                      onTap: () => FocusRouter.open(context),
                    ),
                  ),
                  // 体重与训练入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.monitor_weight_rounded,
                      title: '体重与训练',
                      subtitle: '称重趋势 · 动作组数 · 本周容量',
                      onTap: () => FitRouter.open(context),
                    ),
                  ),
                  // 错题本入口
                  Padding(
                    key: const ValueKey<String>('home_mistake'),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.menu_book_rounded,
                      title: '错题本',
                      subtitle: '拍照录入 · 三天一周 · 遮答案重做',
                      onTap: () => MistakeBookRouter.open(context),
                    ),
                  ),
                  // 倒计时与纪念日入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.event_note_rounded,
                      title: '倒计时与纪念日',
                      subtitle: '还剩几天 · 已过几天 · 农历与提醒',
                      onTap: () => CountdownRouter.open(context),
                    ),
                  ),
                  // 极简便签入口
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _EntryCard(
                      palette: palette,
                      icon: Icons.edit_note_rounded,
                      title: '极简便签',
                      subtitle: '随手记 · 待办 · 日记 · 按日期归档',
                      onTap: () => MemoRouter.open(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x0F111827), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.cardStroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, size: 26, color: palette.brandBlueDark),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(subtitle, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: palette.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
