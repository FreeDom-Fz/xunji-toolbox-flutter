import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../data/tree_repository.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_store.dart';
import '../search/search_models.dart';
import '../search/search_page.dart';
import '../search/search_service.dart';
import '../search/today_page.dart';
import '../theme/app_theme.dart';
import '../work/data/work_store.dart';
import 'home_panels.dart';
import 'module_catalog.dart';
import 'more_page.dart';
import 'quick_access_store.dart';

/// 主页：顶部标题栏（右侧留给浮动的主题按钮）+ 横向快捷栏 + 最近记录
///
/// 快捷栏默认五个模块，末尾「更多」固定在右侧；工具不再占首页一行，
/// 全部收进「更多」。认知树只是普通快捷入口，不再做唯一主卡。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.homeOffset,
    this.quickOffset,
    this.swipePage,
    this.syncTick,
    this.reportOffsets = true,
    this.onOpenRecords,
  });

  /// 换肤时旧场景与新场景各有一份首页。两条滚动位置通过同一个 notifier 同步，
  /// 否则扩散层会从顶部起跳，主题提交后再跳回原来的底部位置。
  final ValueNotifier<double>? homeOffset;

  /// 横向快捷栏同样要跨场景同步；否则滑到末尾换肤时，新场景会先从第一项开始。
  final ValueNotifier<double>? quickOffset;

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

  late final ScrollController _quickScroll = ScrollController(
    initialScrollOffset: widget.quickOffset?.value ?? 0,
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
  bool _applyingQuickExternal = false;

  @override
  void initState() {
    super.initState();
    widget.homeOffset?.addListener(_applyExternalOffset);
    widget.quickOffset?.addListener(_applyExternalQuickOffset);
    widget.syncTick?.addListener(_syncFromExternal);
    _scroll.addListener(_reportOffset);
    _quickScroll.addListener(_reportQuickOffset);
    _data.addListener(_onDataChanged);
    _ensureLoaded();
    // 新场景可能在离屏时还没有可用的滚动尺寸；首帧结束后再对齐一次。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyExternalOffset();
      _applyExternalQuickOffset();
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
    if (oldWidget.quickOffset != widget.quickOffset) {
      oldWidget.quickOffset?.removeListener(_applyExternalQuickOffset);
      widget.quickOffset?.addListener(_applyExternalQuickOffset);
      _applyExternalQuickOffset();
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

  void _reportQuickOffset() {
    if (!widget.reportOffsets) return;
    if (_applyingQuickExternal || widget.quickOffset == null) return;
    final double value = _quickScroll.offset;
    if ((widget.quickOffset!.value - value).abs() > 0.5) {
      widget.quickOffset!.value = value;
    }
  }

  void _syncFromExternal() {
    // 扩散开始那一帧离屏场景才真正拿到布局尺寸；本帧对齐不到时，下一帧再补一次。
    _applyExternalOffset();
    _applyExternalQuickOffset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyExternalOffset();
      _applyExternalQuickOffset();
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

  void _applyExternalQuickOffset() {
    final ValueNotifier<double>? source = widget.quickOffset;
    if (source == null || !mounted || !_quickScroll.hasClients) return;
    final ScrollPosition position = _quickScroll.position;
    if (!position.hasContentDimensions) return;
    final double target = source.value
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((position.pixels - target).abs() < 0.5) return;
    _applyingQuickExternal = true;
    _quickScroll.jumpTo(target);
    _applyingQuickExternal = false;
  }

  @override
  void dispose() {
    widget.homeOffset?.removeListener(_applyExternalOffset);
    widget.quickOffset?.removeListener(_applyExternalQuickOffset);
    widget.syncTick?.removeListener(_syncFromExternal);
    _scroll.removeListener(_reportOffset);
    _quickScroll.removeListener(_reportQuickOffset);
    _data.removeListener(_onDataChanged);
    _scroll.dispose();
    _quickScroll.dispose();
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
                      padding: const EdgeInsets.fromLTRB(12, 6, 0, 0),
                      child: ListenableBuilder(
                        listenable: quick,
                        builder: (BuildContext context, _) => _QuickRail(
                          palette: palette,
                          quick: quick,
                          controller: _quickScroll,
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
                              '最近记录',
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              '全部',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                      child: _RecentList(
                        palette: palette,
                        onOpenModule: _openModule,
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
}

class _QuickRail extends StatelessWidget {
  const _QuickRail({
    required this.palette,
    required this.quick,
    required this.controller,
    required this.onOpenMore,
  });

  final AppPalette palette;
  final QuickAccessStore quick;
  final ScrollController controller;
  final VoidCallback onOpenMore;

  static const double _itemWidth = 52;
  static const double _gap = 2;
  static const double _moreWidth = 52;
  static const double _moreRight = 12;

  @override
  Widget build(BuildContext context) {
    final List<AppModule> modules = <AppModule>[
      for (final String key in quick.keys)
        if (moduleByKey(key) case final AppModule module) module,
    ];

    return SizedBox(
      height: 84,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ListView.separated(
              key: const ValueKey<String>('home_quick_rail'),
              scrollDirection: Axis.horizontal,
              controller: controller,
              padding: const EdgeInsets.only(
                right: _moreWidth + _moreRight + 8,
              ),
              itemCount: modules.length,
              separatorBuilder: (_, _) => const SizedBox(width: _gap),
              itemBuilder: (BuildContext context, int index) {
                final AppModule module = modules[index];
                return _QuickItem(
                  key: ValueKey<String>('home_quick_${module.keyName}'),
                  palette: palette,
                  icon: module.icon,
                  label: module.shortLabel,
                  width: _itemWidth,
                  onTap: () => module.open(context),
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            width: _moreWidth + _moreRight,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      palette.surface.withValues(alpha: 0),
                      palette.surface.withValues(alpha: 0.82),
                      palette.surface,
                    ],
                    stops: const <double>[0, 0.45, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: _moreRight,
            bottom: 0,
            width: _moreWidth,
            child: Container(
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(
                  left: BorderSide(
                    color: palette.cardStroke.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: _QuickItem(
                key: const ValueKey<String>('home_more'),
                palette: palette,
                icon: Icons.apps_rounded,
                label: '更多',
                width: _moreWidth,
                onTap: onOpenMore,
              ),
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
    required this.width,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String label;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      containedInkWell: true,
      highlightShape: BoxShape.rectangle,
      child: SizedBox(
        width: width,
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
  const _RecentList({required this.palette, required this.onOpenModule});

  final AppPalette palette;
  final Future<void> Function(BuildContext context, String key) onOpenModule;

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
              '今天还没有记录',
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
            onTap: () => onOpenModule(context, latest[i].module.name),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                entry.module.icon,
                size: 20,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (entry.meta.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      entry.meta,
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
                fontSize: 11.5,
                color: entry.good
                    ? palette.brandBlueDark
                    : palette.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeText(DateTime? time) {
    if (time == null) return '';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}';
  }
}
