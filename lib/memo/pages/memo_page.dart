import 'dart:async';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/spring_reorder_list.dart';
import '../data/memo_export.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../services/memo_native.dart';
import '../services/memo_reminder.dart';
import '../widgets/memo_widgets.dart';
import 'memo_calendar_sheet.dart';
import 'memo_compose_sheet.dart';
import 'memo_detail_page.dart';
import 'memo_diary_page.dart';
import 'memo_quick_page.dart';
import 'memo_trash_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 空态里「没有哪一类记录」的名词，英文要区分单复数习惯，直接用复数
String _kindNoun(MemoKind? kind) {
  if (kind == null) return 'records';
  if (kind == MemoKind.todo) return 'to-dos';
  if (kind == MemoKind.quick) return 'quick notes';
  return 'diaries';
}

/// 便签主页：一条按自然日期倒序的时间轴，外加类型 / 时间 / 排序三处筛选
///
/// - 类型选「待办」时切成待办清单视图：未完成排在上方可长按拖拽，已完成沉底；
/// - 时间区间选到月 / 年时，控件行下面出现该周期的汇总统计；
/// - 三个筛选都收在一行下拉胶囊里，列表顶部不摆一排 chip。
class MemoPage extends StatefulWidget {
  const MemoPage({super.key, this.focusId = ''});

  /// 从记录页时间线进来时要定位的那一条：进页后把它滚到屏幕中间并亮一下，
  /// 免得列表长了以后用户自己翻半天找不到刚点的那条。
  final String focusId;

  @override
  State<MemoPage> createState() => _MemoPageState();
}

class _MemoPageState extends State<MemoPage> {
  final MemoStore _store = MemoStore.instance;

  /// 定位目标用的滚动控制器与锚点
  final ScrollController _scroll = ScrollController();
  final GlobalKey _focusKey = GlobalKey();
  String? _highlightId;
  bool _focusStarted = false;

  MemoKind? _type;
  MemoRange _range = const MemoRange.all();
  MemoSort _sort = MemoSort.updated;

  /// 多选态：进入后点行是勾选而不是进详情，底部换成批量操作条
  bool _selecting = false;
  final Set<String> _selected = <String>{};

  /// 已经滑掉、正在进回收站的 id：先把它从列表里摘掉，等存储层落盘完成再放回
  /// （Dismissible 移出后如果数据还没变，列表重建会让它闪回来）
  final Set<String> _pendingDelete = <String>{};

  bool get _todoMode => _type == MemoKind.todo;

  @override
  void initState() {
    super.initState();
    // 记录一变就重排待办闹钟（内容没变时内部比对签名后直接返回）
    _store.addListener(_scheduleSync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      MemoReminder.sync(_store, force: true);
      _startFocus();
    });
  }

  @override
  void dispose() {
    _store.removeListener(_scheduleSync);
    _scroll.dispose();
    super.dispose();
  }

  // ---------- 定位到某一条 ----------

  void _startFocus() {
    if (_focusStarted || widget.focusId.isEmpty || !mounted) return;
    _focusStarted = true;
    unawaited(_focusOn(widget.focusId));
  }

  /// 把目标行滚到视口中间再亮 1.5 秒。
  ///
  /// 列表是按天分组的懒加载 ListView，目标在屏幕外时那一行还没构建，
  /// 拿不到 context 也就无法 ensureVisible，所以先按整屏步进往下推，
  /// 推到它进过构建范围，再用 ensureVisible 精确对到中间。
  Future<void> _focusOn(String id) async {
    for (int i = 0; i < 16; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final BuildContext? target = _focusKey.currentContext;
      if (target != null) {
        if (!target.mounted) return;
        await Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
        if (!mounted) return;
        setState(() => _highlightId = id);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        if (!mounted) return;
        setState(() => _highlightId = null);
        return;
      }
      if (!_scroll.hasClients) return;
      final double max = _scroll.position.maxScrollExtent;
      final double next = (_scroll.offset +
              _scroll.position.viewportDimension * 0.75)
          .clamp(0.0, max);
      if (next <= _scroll.offset + 1) return;
      _scroll.jumpTo(next);
    }
  }

  void _scheduleSync() {
    MemoReminder.sync(_store);
  }

  List<MemoItem> get _filtered {
    final List<MemoItem> list = _store.activeItems
        .where((MemoItem e) => !_pendingDelete.contains(e.id))
        .toList();
    if (_type == null) {
      return list.where((MemoItem e) => _range.contains(e.createdAt)).toList();
    }
    return list
        .where((MemoItem e) => e.kind == _type && _range.contains(e.createdAt))
        .toList();
  }

  /// 当前视图能勾选的项（待办视图是全量待办，不跟类型/区间筛选走）
  List<MemoItem> get _selectableScope => _todoMode
      ? _store.todos
            .where((MemoItem e) => !_pendingDelete.contains(e.id))
            .toList()
      : _filtered;

  bool get _allSelected {
    final List<MemoItem> scope = _selectableScope;
    return scope.isNotEmpty && _selected.length >= scope.length;
  }

  // ---------- 筛选面板 ----------

  Future<void> _openTypeSheet() async {
    final AppPalette palette = paletteOf(context);
    final Object? picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _grabber(palette),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _s('记录类型', 'Record type'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_type_all'),
              label: _s('全部', 'All'),
              subtitle: _s('三类记录混在一条时间轴上', 'All three kinds on one timeline'),
              checked: _type == null,
              onTap: () => Navigator.of(context).pop('all'),
            ),
            for (final MemoKind kind in MemoKind.values)
              MemoSheetChoice(
                key: ValueKey<String>('memo_type_${kind.name}'),
                label: kind.label,
                color: Color(kind.colorValue),
                subtitle: _typeSubtitle(kind),
                checked: _type == kind,
                onTap: () => Navigator.of(context).pop(kind),
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    // 下滑取消时 picked 为 null，保持原筛选不动
    if (!mounted || picked == null) return;
    setState(() => _type = picked is MemoKind ? picked : null);
  }

  String _typeSubtitle(MemoKind kind) {
    switch (kind) {
      case MemoKind.quick:
        return _s('随手速记，纯文本实时保存', 'Plain text, saved as you type');
      case MemoKind.todo:
        return _s(
          '清单视图，可勾选、可拖拽排序',
          'A checklist: check off, drag to reorder',
        );
      case MemoKind.diary:
        return _s('独立编辑页，可选标题', 'Its own page, title optional');
    }
  }

  Future<void> _openRangeSheet() async {
    final AppPalette palette = paletteOf(context);
    final Object? picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _grabber(palette),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _s('时间范围', 'Date range'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_range_all'),
              label: _s('全部时间', 'All time'),
              checked: _range.isAll,
              onTap: () => Navigator.of(context).pop(const MemoRange.all()),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_range_today'),
              label: _s('今天', 'Today'),
              subtitle: MemoEngine.dateText(DateTime.now()),
              checked:
                  _range.kind == MemoRangeKind.day &&
                  _range.anchor != null &&
                  MemoEngine.dateText(_range.anchor!) ==
                      MemoEngine.dateText(DateTime.now()),
              onTap: () =>
                  Navigator.of(context).pop(MemoRange.day(DateTime.now())),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_range_month'),
              label: _s('本月', 'This month'),
              subtitle: _en
                  ? '${MemoEngine.monthName(DateTime.now().month)} ${DateTime.now().year} · with a monthly summary'
                  : '${DateTime.now().year} 年 ${DateTime.now().month} 月 · 带月度汇总',
              checked: _range.kind == MemoRangeKind.month,
              onTap: () =>
                  Navigator.of(context).pop(MemoRange.month(DateTime.now())),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_range_year'),
              label: _s('本年', 'This year'),
              subtitle: _en
                  ? '${DateTime.now().year} · with a yearly summary'
                  : '${DateTime.now().year} 年 · 带年度汇总',
              checked: _range.kind == MemoRangeKind.year,
              onTap: () =>
                  Navigator.of(context).pop(MemoRange.year(DateTime.now())),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_range_calendar'),
              label: _s('按日历选日期…', 'Pick a date…'),
              subtitle: _s(
                '有记录的日期带圆点，点日期直达当日',
                'Dots mark days with records; tap one to jump there',
              ),
              onTap: () => Navigator.of(context).pop('calendar'),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (picked == 'calendar') {
      final MemoRange? pickedDay = await showMemoCalendar(
        context,
        current: _range,
        daysWithRecords: MemoEngine.daysWithRecords(_store.allItems),
      );
      if (pickedDay != null && mounted) setState(() => _range = pickedDay);
      return;
    }
    if (picked is MemoRange) setState(() => _range = picked);
  }

  Future<void> _openSortSheet() async {
    final AppPalette palette = paletteOf(context);
    final MemoSort? picked = await showModalBottomSheet<MemoSort>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _grabber(palette),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _s('排序方式', 'Sort by'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_sort_updated'),
              label: _s('最近修改', 'Last edited'),
              subtitle: _s(
                '按最后修改时间倒序，刚动过的在最上面',
                'Newest edit first',
              ),
              checked: _sort == MemoSort.updated,
              onTap: () => Navigator.of(context).pop(MemoSort.updated),
            ),
            MemoSheetChoice(
              key: const ValueKey<String>('memo_sort_created'),
              label: _s('创建时间', 'Created'),
              subtitle: _s(
                '按创建时间倒序，只看写下那一刻的先后',
                'Newest first, by when they were written',
              ),
              checked: _sort == MemoSort.created,
              onTap: () => Navigator.of(context).pop(MemoSort.created),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }

  Future<void> _openExportSheet() async {
    final AppPalette palette = paletteOf(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _grabber(palette),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _s('导出', 'Export'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            MemoSheetChoice(
              label: _s('JSON 备份', 'JSON backup'),
              subtitle: _s(
                '完整字段，含回收站；导出文件是明文',
                'All fields, trash included; the file is not encrypted',
              ),
              onTap: () async {
                Navigator.of(context).pop();
                final String? path = await MemoExport.shareBackup(_store);
                if (path == null && mounted) {
                  _toast(_s('导出没成功，稍后再试', 'Export failed, try again later'));
                }
              },
            ),
            MemoSheetChoice(
              label: _s('CSV 表格', 'CSV table'),
              subtitle: _s(
                '给表格工具看，类型 / 内容 / 时间列',
                'For spreadsheet apps: kind, content, time',
              ),
              onTap: () async {
                Navigator.of(context).pop();
                final String? path = await MemoExport.shareCsv(_store);
                if (path == null && mounted) {
                  _toast(_s('导出没成功，稍后再试', 'Export failed, try again later'));
                }
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _grabber(AppPalette palette) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 10),
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: palette.textTertiary.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
      ),
    ),
  );

  void _toast(String message) {
    AppToast.show(context,
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
          content: Text(message),
        ),
      );
  }

  // ---------- 新建 ----------

  Future<void> _newQuick() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoQuickPage()));
  }

  Future<void> _newDiary() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoDiaryPage()));
  }

  Future<void> _newTodo() async {
    final MemoTodoDraft? draft = await showMemoTodoSheet(context);
    if (draft == null) return;
    final DateTime now = DateTime.now();
    final MemoItem item = MemoItem(
      id: MemoEngine.newId(),
      kind: MemoKind.todo,
      text: draft.text,
      createdAt: now,
      updatedAt: now,
      dueAt: draft.dueAt,
    );
    await _store.upsert(item, touch: false);
    if (draft.dueAt != null) await _ensureNotifPermission();
  }

  /// 待办要发系统通知，第一次设截止时间时顺手问一次权限
  Future<void> _ensureNotifPermission() async {
    final bool granted = await MemoNative.hasNotificationPermission();
    if (granted) return;
    final bool asked = await MemoNative.requestNotificationPermission();
    if (!mounted) return;
    if (!asked) {
      _toast(
        _s(
          '通知权限没开，到点不会弹提醒；可在系统设置里给「寻烬工具箱」打开通知',
          'Notifications are off, so due reminders will not fire. '
              'Allow notifications for Xunji Toolbox in system settings',
        ),
      );
    }
  }

  Future<void> _openTrash() async {
    // 撤销条是全应用级的，跟着进回收站会挡住列表
    AppToast.hideCurrent();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoTrashPage()));
  }

  void _openCalendar() async {
    final MemoRange? picked = await showMemoCalendar(
      context,
      current: _range,
      daysWithRecords: MemoEngine.daysWithRecords(_store.allItems),
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  void _openDetail(MemoItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MemoDetailPage(id: item.id)),
    );
  }

  // ---------- 多选与删除 ----------

  void _enterSelecting() {
    setState(() {
      _selecting = true;
      _selected.clear();
    });
  }

  void _exitSelecting() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _toggleSelect(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _selectAll() {
    final List<MemoItem> scope = _selectableScope;
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(scope.map((MemoItem e) => e.id));
      }
    });
  }

  /// 左滑掉一条：先把它从列表里摘掉，等落盘完成再放开，最后给一条撤销条
  void _deleteOne(MemoItem item) {
    _selected.remove(item.id);
    setState(() => _pendingDelete.add(item.id));
    unawaited(_deleteOneAsync(item));
  }

  Future<void> _deleteOneAsync(MemoItem item) async {
    await _store.moveToTrash(item.id);
    if (!mounted) return;
    setState(() => _pendingDelete.remove(item.id));
    // 浮起的位置、胶囊的形态、两秒的撤销窗口都由 AppToast 统一管，
    // 这里只负责说什么、以及撤销做什么。
    AppToast.show(
      context,
      SnackBar(
        content: Text(
          _en
              ? 'Deleted "${item.displayTitle}"'
              : '已删除「${item.displayTitle}」',
        ),
        action: SnackBarAction(
          label: _s('撤销', 'Undo'),
          onPressed: () => _store.restore(item.id),
        ),
      ),
    );
  }

  Future<void> _deleteSelected() async {
    final Set<String> ids = Set<String>.from(_selected);
    if (ids.isEmpty) return;
    setState(() {
      _pendingDelete.addAll(ids);
      _selected.clear();
      _selecting = false;
    });
    await _store.moveManyToTrash(ids);
    if (!mounted) return;
    setState(() {
      _pendingDelete.removeAll(ids);
    });
    AppToast.show(
      context,
      SnackBar(
        content: Text(
          _en
              ? 'Deleted ${ids.length} items, recoverable for '
                    '${MemoStore.trashKeepDays} days'
              : '已删除 ${ids.length} 条，${MemoStore.trashKeepDays} 天内可恢复',
        ),
        action: SnackBarAction(
          label: _s('撤销', 'Undo'),
          onPressed: () => _store.restoreMany(ids),
        ),
      ),
    );
  }

  Future<void> _markSelectedDone() async {
    final Set<String> ids = Set<String>.from(_selected);
    if (ids.isEmpty) return;
    await _store.setDoneMany(ids, true);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _selecting = false;
    });
  }

  /// 一行记录：平时点进去看详情、可左滑删除；多选态点卡片即勾选，左侧出圆圈
  Widget _memoRow(MemoItem item, {bool lifted = false}) {
    final bool selected = _selected.contains(item.id);
    Widget card = MemoCard(
      // 从记录页定位进来时，给目标行挂锚点，滚到中间后再用它落位
      key: widget.focusId == item.id ? _focusKey : null,
      item: item,
      dragging: lifted,
      leading: _selecting
          ? MemoSelectDot(
              selected: selected,
              color: Color(item.kind.colorValue),
            )
          : null,
      showCheck: !_selecting,
      onTap: _selecting
          ? () => _toggleSelect(item.id)
          : () => _openDetail(item),
      onToggle: _selecting || item.kind != MemoKind.todo
          ? null
          : () => _store.toggleDone(item.id),
    );
    if (selected) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          color: Color(item.kind.colorValue).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
        ),
        child: card,
      );
    }
    // 定位高亮：卡片本身是不透明的白底，垫在下面的色看不到，所以叠一层
    // 半透明覆盖 + 描边压在卡片上面，1.5 秒后撤掉。覆盖层不吃手势，
    // 也只铺底色不改尺寸，亮灭两态不会把列表高度顶得跳一下。
    if (_highlightId == item.id) {
      final AppPalette palette = paletteOf(context);
      final bool dark = Theme.of(context).brightness == Brightness.dark;
      card = Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          card,
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.brandBlue.withValues(alpha: dark ? 0.14 : 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: palette.brandBlue.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (_selecting) {
      return Padding(padding: const EdgeInsets.only(bottom: 8), child: card);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MemoSwipeRow(
        rowKey: item.id,
        onDelete: () => _deleteOne(item),
        child: card,
      ),
    );
  }

  // ---------- 待办清单视图 ----------

  void _onTodoReorder(int from, int to) {
    final List<MemoItem> undone = _store.todos
        .where((MemoItem e) => !e.done)
        .toList();
    if (from < 0 || from >= undone.length) return;
    final MemoItem moved = undone.removeAt(from);
    undone.insert(to.clamp(0, undone.length), moved);
    final List<String> order = <String>[
      ...undone.map((MemoItem e) => e.id),
      ..._store.todos.where((MemoItem e) => e.done).map((MemoItem e) => e.id),
    ];
    _store.reorderTodos(order);
  }

  Future<void> _clearDone() async {
    final int count = _store.todos.where((MemoItem e) => e.done).length;
    if (count == 0) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          _en
              ? 'Clear $count completed to-dos?'
              : '清空 $count 条已完成待办？',
        ),
        content: Text(
          _s('清空后这些待办会直接消失，不进回收站。', 'They disappear at once and do not go to trash.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_s('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_s('清空', 'Clear')),
          ),
        ],
      ),
    );
    if (ok == true) await _store.clearDoneTodos();
  }

  Widget _todoList(AppPalette palette) {
    final List<MemoItem> items = _selectableScope;
    if (items.isEmpty) {
      return MemoEmpty(
        text: _s('还没有待办', 'No to-dos yet'),
        icon: Icons.checklist_rounded,
      );
    }
    final List<MemoItem> undone = items.where((MemoItem e) => !e.done).toList();
    final List<MemoItem> done = items.where((MemoItem e) => e.done).toList();
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (undone.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 2),
            child: Text(
              _selecting
                  ? _s('点一条即勾选', 'Tap a row to select')
                  : _en
                  ? 'Long press to drag · ${undone.length} open'
                  : '长按拖动调整顺序 · ${undone.length} 条未完成',
              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
            ),
          ),
          SpringReorderList<MemoItem>(
            items: undone,
            idOf: (MemoItem e) => e.id,
            rowExtent: 76,
            enabled: !_selecting,
            onReorder: _onTodoReorder,
            rowBuilder: (BuildContext context, MemoItem e, bool lifted) =>
                _memoRow(e, lifted: lifted),
          ),
        ],
        if (done.isNotEmpty) ...<Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(2, undone.isEmpty ? 4 : 14, 2, 6),
            child: Row(
              children: <Widget>[
                Text(
                  _en ? 'Completed ${done.length}' : '已完成 ${done.length} 条',
                  style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                ),
                const Spacer(),
                // 多选态已经有批量条，这份单独入口先收起来，免得两个批量动作打架
                if (!_selecting)
                  TextButton(
                    key: const ValueKey<String>('memo_clear_done'),
                    onPressed: _clearDone,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: palette.textSecondary,
                    ),
                    child: Text(_s('清空已完成', 'Clear completed')),
                  ),
              ],
            ),
          ),
          for (final MemoItem e in done) _memoRow(e),
        ],
      ],
    );
  }

  // ---------- 时间轴视图 ----------

  Widget _timeline(AppPalette palette) {
    final List<MemoDayGroup> groups = MemoEngine.group(_filtered, _sort);
    if (groups.isEmpty) {
      return MemoEmpty(
        text: _range.isAll && _type == null
            ? _s('还没有记录', 'Nothing here yet')
            : _en
            ? 'No ${_kindNoun(_type)} in this range'
            : '这个范围里没有${_type == null ? '记录' : _type!.label}',
        icon: Icons.event_note_rounded,
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: groups.length,
      itemBuilder: (BuildContext context, int index) {
        final MemoDayGroup group = groups[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(2, index == 0 ? 0 : 10, 2, 6),
              child: Row(
                children: <Widget>[
                  Text(
                    MemoEngine.dayHeadline(group.date),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${MemoEngine.dateText(group.date)} ${MemoEngine.weekdayLabel(group.date)}',
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                  const Spacer(),
                  Text(
                    _en
                        ? '${group.items.length}'
                        : '${group.items.length} 条',
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
            for (final MemoItem e in group.items) _memoRow(e),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return PopScope(
      // 多选态按系统返回只退出选择，不要直接退出便签页
      canPop: !_selecting,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop && _selecting) _exitSelecting();
      },
      child: Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _store,
            builder: (BuildContext context, Widget? _) {
              final MemoStats stats = MemoEngine.stats(_store.allItems, _range);
              final bool showStats =
                  _range.kind == MemoRangeKind.month ||
                  _range.kind == MemoRangeKind.year;
              final Color? dot = _type == null
                  ? null
                  : Color(_type!.colorValue);
              return Column(
                children: <Widget>[
                  MemoTopBar(
                    title: _selecting
                        ? (_en
                              ? '${_selected.length} selected'
                              : '已选 ${_selected.length} 条')
                        : _s('便签', 'Notes'),
                    subtitle: _selecting
                        ? (_en
                              ? 'Trash keeps them ${MemoStore.trashKeepDays} days'
                              : '删除后 ${MemoStore.trashKeepDays} 天内可在回收站找回')
                        : (_en
                              ? '${_store.activeCount} items'
                              : '${_store.activeCount} 条'),
                    onBack: _selecting ? _exitSelecting : null,
                    actions: _selecting
                        ? <Widget>[
                            TextButton(
                              key: const ValueKey<String>('memo_select_all'),
                              onPressed: _selectAll,
                              style: TextButton.styleFrom(
                                foregroundColor: palette.textSecondary,
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Text(
                                _allSelected
                                    ? _s('取消全选', 'Deselect all')
                                    : _s('全选', 'Select all'),
                              ),
                            ),
                            TextButton(
                              key: const ValueKey<String>('memo_select_exit'),
                              onPressed: _exitSelecting,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Text(_s('完成', 'Done')),
                            ),
                          ]
                        : <Widget>[
                            MemoIconAction(
                              icon: Icons.calendar_month_rounded,
                              tooltip: _s('日历', 'Calendar'),
                              onTap: _openCalendar,
                            ),
                            MemoIconAction(
                              icon: Icons.restore_from_trash_outlined,
                              tooltip: _s('回收站', 'Trash'),
                              onTap: _openTrash,
                            ),
                            MemoIconAction(
                              icon: Icons.ios_share_rounded,
                              tooltip: _s('导出', 'Export'),
                              onTap: _openExportSheet,
                            ),
                            TextButton(
                              key: const ValueKey<String>('memo_select_enter'),
                              onPressed: _selectableScope.isEmpty
                                  ? null
                                  : _enterSelecting,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Text(_s('选择', 'Select')),
                            ),
                          ],
                  ),
                  Opacity(
                    opacity: _selecting ? 0.45 : 1,
                    child: IgnorePointer(
                      ignoring: _selecting,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Row(
                          children: <Widget>[
                            MemoPill(
                              key: const ValueKey<String>('memo_type_pill'),
                              label: _type?.label ?? _s('全部', 'All'),
                              dotColor: dot,
                              onTap: _openTypeSheet,
                            ),
                            const SizedBox(width: 8),
                            MemoPill(
                              key: const ValueKey<String>('memo_range_pill'),
                              label: _range.label,
                              icon: Icons.event_outlined,
                              onTap: _openRangeSheet,
                            ),
                            const SizedBox(width: 8),
                            MemoPill(
                              key: const ValueKey<String>('memo_sort_pill'),
                              label: _sort.label,
                              icon: Icons.sort_rounded,
                              onTap: _openSortSheet,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (showStats)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.cardStroke),
                        ),
                        child: Text(
                          '${_range.label} · ${stats.line}',
                          key: const ValueKey<String>('memo_stats'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: _todoMode ? _todoList(palette) : _timeline(palette),
                  ),
                  _selecting ? _selectionBar(palette) : _bottomActions(palette),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// 多选态底部的批量操作条：主要动词（删除）占大块，退出走顶栏的「完成」
  Widget _selectionBar(AppPalette palette) {
    final int count = _selected.length;
    // danger 在深色主题里偏亮，直接铺满会压不住白字，往下压一点
    final Color dangerFill = Color.lerp(palette.danger, Colors.black, 0.22)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: <Widget>[
          if (_todoMode) ...<Widget>[
            Expanded(
              child: OutlinedButton(
                key: const ValueKey<String>('memo_select_mark_done'),
                onPressed: count == 0 ? null : _markSelectedDone,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  side: BorderSide(color: palette.cardStroke),
                  foregroundColor: Color(MemoKind.todo.colorValue),
                ),
                child: Text(_s('标为完成', 'Mark done')),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: _todoMode ? 2 : 1,
            child: FilledButton.icon(
              key: const ValueKey<String>('memo_select_delete'),
              onPressed: count == 0 ? null : _deleteSelected,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                backgroundColor: dangerFill,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(
                count == 0
                    ? _s('删除', 'Delete')
                    : (_en ? 'Delete $count' : '删除 $count 条'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomActions(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ActionButton(
              key: const ValueKey<String>('memo_new_quick'),
              icon: Icons.edit_note_rounded,
              label: MemoKind.quick.label,
              color: Color(MemoKind.quick.colorValue),
              onTap: _newQuick,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ActionButton(
              key: const ValueKey<String>('memo_new_todo'),
              icon: Icons.checklist_rounded,
              label: MemoKind.todo.label,
              color: Color(MemoKind.todo.colorValue),
              onTap: _newTodo,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ActionButton(
              key: const ValueKey<String>('memo_new_diary'),
              icon: Icons.book_outlined,
              label: MemoKind.diary.label,
              color: Color(MemoKind.diary.colorValue),
              onTap: _newDiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.cardStroke),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
