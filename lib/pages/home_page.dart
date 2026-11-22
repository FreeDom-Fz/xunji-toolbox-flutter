import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../data/tree_repository.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_store.dart';
import '../search/search_models.dart';
import '../search/search_page.dart';
import '../search/search_service.dart';
import '../search/timeline_router.dart';
import '../search/today_page.dart';
import '../theme/app_theme.dart';
import '../work/data/work_store.dart';
import 'home_panels.dart';
import 'module_catalog.dart';
import 'more_page.dart';
import 'quick_access_store.dart';

/// 主页：顶部标题栏（右侧留给浮动的主题按钮）+ 平分工具行 + 最近记录
///
/// 工具行默认五个模块加末尾「更多」，整行按格数平分；其余模块都收在「更多」里。
/// 认知树只是普通快捷入口，不再做唯一主卡。
const List<String> _kMonthShort = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.homeOffset,
    this.swipePage,
    this.syncTick,
    this.reportOffsets = true,
    this.onOpenRecords,
  });

  /// 首页整体滚动位置。换肤时旧场景与新场景各有一份首页，滚动位置通过同一个
  /// notifier 同步，否则扩散层会从顶部起跳，主题提交后再跳回原来的底部位置。
  final ValueNotifier<double>? homeOffset;

  /// 左卡当前页（0 打卡 / 1 待办）。同上，属于「两套场景必须共用的 UI 状态」：
  /// 只存在某一套 State 里，换肤就会先跳回打卡页再跳回来。
  final ValueNotifier<int>? swipePage;

  /// 扩散开始时让离屏场景把位置对齐到当前值。
  final ValueNotifier<int>? syncTick;

  /// 只有可见场景能回写偏移；离屏场景首次布局时的 0 不能覆盖当前位置。
  final bool reportOffsets;

  /// 点「最近记录 → 全部」时切到「记录」Tab；独立测试页可以传 null，走独立日页。
  final VoidCallback? onOpenRecords;

  static const double themeButtonSlot = 44;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.homeOffset?.value ?? 0,
  );

  late final Listenable _data = Listenable.merge(<Listenable>[
    MemoStore.instance,
    LedgerStore.instance,
    FocusStore.instance,
    WorkStore.instance,
    FitStore.instance,
    CountdownStore.instance,
    MistakeStore.instance,
    CheckInStore.instance,
    // 认知树没有自己的 ChangeNotifier：删除笔记后首页原来收不到通知，
    // 最近记录里还挂着那篇已经没了的笔记。仓库每次写盘会自增一次版本号。
    TreeRepository.instance.revision,
  ]);

  bool _applyingExternal = false;

  @override
  void initState() {
    super.initState();
    widget.homeOffset?.addListener(_applyExternalOffset);
    widget.syncTick?.addListener(_syncFromExternal);
    _scroll.addListener(_reportOffset);
    _data.addListener(_onDataChanged);
    _ensureLoaded();
    // 新场景可能在离屏时还没有可用的滚动尺寸；首帧结束后再对齐一次。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyExternalOffset();
    });
  }

  Future<void> _ensureLoaded() async {
    await SearchService.ensureLoaded();
    if (mounted) setState(() {});
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.homeOffset != widget.homeOffset) {
      oldWidget.homeOffset?.removeListener(_applyExternalOffset);
      widget.homeOffset?.addListener(_applyExternalOffset);
    }
    if (oldWidget.syncTick != widget.syncTick) {
      oldWidget.syncTick?.removeListener(_syncFromExternal);
      widget.syncTick?.addListener(_syncFromExternal);
    }
  }

  void _reportOffset() {
    if (!widget.reportOffsets) return;
    if (_applyingExternal || widget.homeOffset == null) return;
    final double value = _scroll.offset;
    if ((widget.homeOffset!.value - value).abs() > 0.5) {
      widget.homeOffset!.value = value;
    }
  }

  void _syncFromExternal() {
    // 扩散开始那一帧离屏场景才真正拿到布局尺寸；本帧对齐不到时，下一帧再补一次。
    _applyExternalOffset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyExternalOffset();
    });
  }

  void _applyExternalOffset() {
    final ValueNotifier<double>? source = widget.homeOffset;
    if (source == null || !mounted || !_scroll.hasClients) return;
    final ScrollPosition position = _scroll.position;
    if (!position.hasContentDimensions) return;
    final double target = source.value
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((position.pixels - target).abs() < 0.5) return;
    _applyingExternal = true;
    _scroll.jumpTo(target);
    _applyingExternal = false;
  }

  @override
  void dispose() {
    widget.homeOffset?.removeListener(_applyExternalOffset);
    widget.syncTick?.removeListener(_syncFromExternal);
    _scroll.removeListener(_reportOffset);
    _data.removeListener(_onDataChanged);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final QuickAccessStore quick = QuickAccessStore.instance;

    return Material(
      color: palette.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                height: 52,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        tr(context, '寻烬工具箱'),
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
                      tooltip: tr(context, '搜索'),
                      icon: Icon(
                        Icons.search_rounded,
                        size: 21,
                        color: palette.textSecondary,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(
                      width: HomePage.themeButtonSlot,
                      height: HomePage.themeButtonSlot,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey<String>('home_scroll'),
                controller: _scroll,
                padding: EdgeInsets.only(
                  bottom: 84 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: ListenableBuilder(
                        listenable: quick,
                        builder: (BuildContext context, _) => _QuickRail(
                          palette: palette,
                          quick: quick,
                          onOpenMore: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              settings: const RouteSettings(name: '/more'),
                              builder: (_) => const MorePage(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: HomeMemoEntries(palette: palette),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: HomeSwipeCard(
                                palette: palette,
                                page: widget.swipePage,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: HomeTodayCard(
                                palette: palette,
                                onOpenToday: widget.onOpenRecords,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              tr(context, '最近记录'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const ValueKey<String>('home_recent_all'),
                            onPressed: () => _openAllRecords(context),
                            style: TextButton.styleFrom(
                              foregroundColor: palette.textSecondary,
                              // 右内边距留 0：原来右侧那 4dp 会把整组往左推。
                              padding: const EdgeInsets.only(left: 4),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            // 箭头字形在图标框里左右各留了约 5dp 空白，
                            // 不推一下，可见的箭头右端会比上面的卡片右缘、
                            // 下面的金额往里缩将近 9dp。整组右移 4dp 把右侧
                            // 推回到卡片右缘那条竖线上。
                            child: Transform.translate(
                              offset: const Offset(4, 0),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  // 颜色写死在这里，不吃 TextButton 的 foregroundColor：
                                  // 那一路由 ButtonStyle 做 200ms 补间，换肤提交那一帧
                                  // 背景是瞬间换的，文字却还在从旧色往新色掺，看上去就是
                                  // 闪一下。同行的箭头本来就是显式 palette 色，两处现在
                                  // 在同一条时间线上切换。
                                  Text(
                                    tr(context, '全部'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 15,
                                    color: palette.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                      child: _RecentList(
                        palette: palette,
                        onOpenEntry: _openEntry,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAllRecords(BuildContext context) {
    final VoidCallback? callback = widget.onOpenRecords;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/today'),
        builder: (_) => const TodayPage(showHeader: true, bottomPadding: 16),
      ),
    );
  }

  Future<void> _openModule(BuildContext context, String key) async {
    final AppModule? module = moduleByKey(key);
    if (module == null) return;
    await module.open(context);
  }

  /// 「最近记录」的一行：先看这条记录自己带没带上下文。
  ///
  /// 认知树笔记带的是「树 id + 节点 id」，只把模块名传下去就必然落默认树，
  /// 于是第二棵树里写的笔记点开看到的是默认树。这里带上树 id 直进那棵树，
  /// 并接着压到那篇笔记的编辑页（返回一次落那棵树，再返回回首页）；
  /// 其余模块只有一份列表，仍走原来的模块入口。
  Future<void> _openEntry(BuildContext context, TodayEntry entry) async {
    if (entry.module == SearchModule.cognition && entry.parentId.isNotEmpty) {
      await openTimelineEntry(
        context,
        SearchDoc(
          module: entry.module,
          title: entry.text,
          meta: entry.meta,
          time: entry.time,
          entryId: entry.entryId,
          parentId: entry.parentId,
          entryKind: entry.entryKind,
        ),
      );
      return;
    }
    await _openModule(context, entry.module.name);
  }
}

/// 一行工具入口：按实际格数把整行平分。
///
/// 上一版是「固定 52dp 的横向列表 + 右端钉住的『更多』」。那套尺寸只在
/// 360dp 逻辑宽上刚好铺满，换成常见的 393/411dp 机身右端就空出半格，
/// 看起来像少放了一个入口；补到第 6 项时，第 6 格还会被右侧预留裁掉。
/// 现在格宽由「快捷入口数 + 1（更多）」平分得出：五个入口是 6 格、
/// 六个入口是 7 格，任何屏宽都不留空档。「更多」也不再单独描边、盖渐变，
/// 与其它格同款，整行读成一条连续的工具行。
class _QuickRail extends StatelessWidget {
  const _QuickRail({
    required this.palette,
    required this.quick,
    required this.onOpenMore,
  });

  final AppPalette palette;
  final QuickAccessStore quick;
  final VoidCallback onOpenMore;

  /// 格与格的缝。平分之后这一档只负责呼吸，不参与定位。
  static const double _gap = 2;

  @override
  Widget build(BuildContext context) {
    final List<AppModule> modules = <AppModule>[
      for (final String key in quick.keys)
        if (moduleByKey(key) case final AppModule module) module,
    ];

    return SizedBox(
      key: const ValueKey<String>('home_quick_rail'),
      height: 84,
      child: Row(
        children: <Widget>[
          for (int i = 0; i < modules.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(
              child: _QuickItem(
                key: ValueKey<String>('home_quick_${modules[i].keyName}'),
                palette: palette,
                icon: modules[i].icon,
                label: tr(context, modules[i].shortLabel),
                onTap: () => modules[i].open(context),
              ),
            ),
          ],
          if (modules.isNotEmpty) const SizedBox(width: _gap),
          Expanded(
            child: _QuickItem(
              key: const ValueKey<String>('home_more'),
              palette: palette,
              icon: Icons.apps_rounded,
              label: tr(context, '更多'),
              onTap: onOpenMore,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({
    super.key,
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      containedInkWell: true,
      highlightShape: BoxShape.rectangle,
      // 宽度由外面的 Expanded 平分；整格上下撑满，点击区覆盖整条 84 高，
      // 不再是只贴着图标和文字那一小段。
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 24, color: palette.textSecondary),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.palette, required this.onOpenEntry});

  final AppPalette palette;
  final Future<void> Function(BuildContext context, TodayEntry entry) onOpenEntry;

  @override
  Widget build(BuildContext context) {
    final List<TodayEntry> latest = SearchService.recentEntries();

    if (latest.isEmpty) {
      return Container(
        key: const ValueKey<String>('home_recent_empty'),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.history_rounded, size: 20, color: palette.textTertiary),
            const SizedBox(width: 10),
            Text(
              tr(context, '今天还没有记录'),
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey<String>('home_recent_list'),
      children: <Widget>[
        for (int i = 0; i < latest.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 0.5,
              color: palette.cardStroke.withValues(alpha: 0.55),
            ),
          _RecentRow(
            key: ValueKey<String>('home_recent_${latest[i].module.name}_$i'),
            palette: palette,
            entry: latest[i],
            onTap: () => onOpenEntry(context, latest[i]),
          ),
        ],
      ],
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    super.key,
    required this.palette,
    required this.entry,
    required this.onTap,
  });

  final AppPalette palette;
  final TodayEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String right = entry.amountText.trim().isNotEmpty
        ? entry.amountText
        : _timeText(entry.time);
    final String body = entry.text.trim();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                // 图标块用调色板里固定的「图标底」，比卡面亮一档，
                // 黑白配色下也不会和底色糊在一起。
                color: palette.iconTileBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _typeIcon(entry),
                size: 19,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // 类型在上、内容在下：主行是「日记 / 随手记 / 笔记」，
                  // 副行才是写了什么。左卡与时间线仍是标题打头，这里只改首页。
                  Text(
                    _typeLabel(context, entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (body.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              right,
              style: TextStyle(
                fontSize: 12,
                color: entry.good
                    ? palette.brandBlueDark
                    : palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 最近记录的「类型」名。首页这一块只收随手记、日记、认知树笔记三类，
  /// 按 [TodayEntry.tag] 落定；模块长名（如「极简便签」）留给记录页，
  /// 放在主行既长也不具体。认知树笔记叫「笔记」而不是「认知树」，
  /// 免得和工具行里那个同名入口撞成两处同样的字。
  String _typeLabel(BuildContext context, TodayEntry entry) {
    switch (entry.tag) {
      case 'quick':
        return tr(context, '随手记');
      case 'diary':
        return tr(context, '日记');
      case 'note':
        return tr(context, '笔记');
      default:
        return tr(context, entry.module.label);
    }
  }

  /// 图标跟着类型走，不跟着模块走：随手记和日记同属 memo 这一个模块，
  /// 按模块取就会两行都是同一支笔。note 用树形，和首页三格里那支笔、
  /// 那本书区分开。
  IconData _typeIcon(TodayEntry entry) {
    switch (entry.tag) {
      case 'quick':
        return Icons.edit_note_rounded;
      case 'diary':
        return Icons.auto_stories_rounded;
      case 'note':
        return Icons.account_tree_rounded;
      default:
        return entry.module.icon;
    }
  }

  /// 右侧时间：当天只写时刻，跨天必须带日期。
  ///
  /// 这一块改成跨天取最近几条之后，光写「09:12」会分不清是今天上午还是上周的，
  /// 所以昨天写「昨天」、今年写「M月D日」、跨年才写全年份。
  String _timeText(DateTime? time) {
    if (time == null) return '';
    String two(int value) => value.toString().padLeft(2, '0');
    final DateTime now = DateTime.now();
    final int days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(time.year, time.month, time.day))
        .inDays;
    final String clock = '${two(time.hour)}:${two(time.minute)}';
    if (days <= 0) return clock;
    if (days == 1) {
      return LanguageStore.instance.isEnglish
          ? 'Yesterday $clock'
          : '昨天 $clock';
    }
    if (time.year == now.year) {
      return LanguageStore.instance.isEnglish
          ? '${_kMonthShort[time.month - 1]} ${time.day}'
          : '${time.month}月${time.day}日';
    }
    return '${time.year}/${time.month}/${time.day}';
  }
}
