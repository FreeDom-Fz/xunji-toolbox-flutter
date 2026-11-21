import 'dart:async';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/simple_sheet.dart';
import '../../widgets/spring_reorder_list.dart';
import '../data/countdown_export.dart';
import '../data/countdown_lunar.dart';
import '../data/countdown_store.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import '../services/countdown_native.dart';
import '../services/countdown_reminder.dart';
import '../widgets/countdown_widgets.dart';
import 'countdown_archive_page.dart';
import 'countdown_detail_page.dart';
import 'countdown_edit_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 列表页：分类筛选 + 三种排序 + 点卡片进详情
///
/// 排序口径：
/// - 最近：按「离下一次发生还有几天」升序，已过（正计时）的按已过天数升序排在后面；
/// - 分类：先按分类顺序，再按最近；
/// - 手动：编辑页保存后按 sortIndex，列表里长按拖拽即可改。
class CountdownPage extends StatefulWidget {
  const CountdownPage({super.key});

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

enum CountdownSort { recent, category, manual }

class _CountdownPageState extends State<CountdownPage> {
  final CountdownStore _store = CountdownStore.instance;
  String _filter = 'all';
  CountdownSort _sort = CountdownSort.recent;

  @override
  void initState() {
    super.initState();
    if (!_store.loaded) {
      unawaited(_store.load().then((_) => CountdownReminder.sync(_store)));
    }
    unawaited(_ensureNotifPermission());
  }

  /// 首次进列表页时申请通知权限；13 以下或已授权时不会弹窗
  Future<void> _ensureNotifPermission() async {
    if (await CountdownNative.hasNotificationPermission()) return;
    await CountdownNative.requestNotificationPermission();
  }

  List<CountdownEvent> _visible() {
    final DateTime now = DateTime.now();
    List<CountdownEvent> list = _store.activeEvents;
    if (_filter != 'all') {
      list = list.where((CountdownEvent e) => e.categoryId == _filter).toList();
    }
    if (_sort != CountdownSort.manual) {
      final Map<String, int> catOrder = <String, int>{
        for (int i = 0; i < _store.categories.length; i++) _store.categories[i].id: i,
      };
      list.sort((CountdownEvent a, CountdownEvent b) {
        if (_sort == CountdownSort.category) {
          final int ca = catOrder[a.categoryId] ?? 99;
          final int cb = catOrder[b.categoryId] ?? 99;
          if (ca != cb) return ca.compareTo(cb);
        }
        final int da = _sortKey(a, now);
        final int db = _sortKey(b, now);
        if (da != db) return da.compareTo(db);
        return a.sortIndex.compareTo(b.sortIndex);
      });
    }
    return list;
  }

  int _sortKey(CountdownEvent e, DateTime now) {
    final CountdownMode mode = CountdownEngine.effectiveMode(e, now);
    final int days = CountdownEngine.signedDays(e, now);
    return mode == CountdownMode.countdown ? 0x1000000 + days : 0x2000000 + days;
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            CountdownTopBar(
              title: _s('倒计时与纪念日', 'Countdowns'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('cd_open_archive'),
                  onPressed: _openArchive,
                  tooltip: _s('归档', 'Archive'),
                  icon: Icon(Icons.inventory_2_outlined, size: 20, color: palette.textSecondary),
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  padding: EdgeInsets.zero,
                ),
                PopupMenuButton<String>(
                  key: const ValueKey<String>('cd_export_menu'),
                  tooltip: _s('导出', 'Export'),
                  onSelected: _export,
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'csv', child: Text(_s('导出 CSV（表格）', 'Export CSV (table)'))),
                    PopupMenuItem<String>(value: 'json', child: Text(_s('导出 JSON 备份', 'Export JSON backup'))),
                  ],
                  icon: Icon(Icons.ios_share_rounded, size: 20, color: palette.textSecondary),
                ),
                IconButton(
                  key: const ValueKey<String>('cd_add'),
                  onPressed: () => _openEdit(),
                  tooltip: _s('新建', 'New'),
                  icon: Icon(Icons.add_rounded, size: 24, color: palette.brandBlueDark),
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) {
                  final List<CountdownEvent> list = _visible();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                    children: <Widget>[
                      _controlRow(palette),
                      const SizedBox(height: 12),
                      if (list.isEmpty)
                        CountdownEmpty(
                          text: _store.activeEvents.isEmpty
                              ? _s('还没有条目', 'No entries yet')
                              : _s('这个分类下没有条目', 'Nothing in this category'),
                          action: FilledButton(
                            key: const ValueKey<String>('cd_empty_add'),
                            onPressed: () => _openEdit(),
                            child: Text(_s('新建一条', 'Add one')),
                          ),
                        )
                      else if (_sort == CountdownSort.manual)
                        _manualList(list)
                      else
                        ...list.map(
                          (CountdownEvent e) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(e)),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 一行两个下拉：左边选分类，右边选排序；真正可选的值在底部面板里
  Widget _controlRow(AppPalette palette) {
    final CountdownCategory? current = _filter == 'all'
        ? null
        : _store.categories.where((CountdownCategory c) => c.id == _filter).firstOrNull;
    return Row(
      children: <Widget>[
        CountdownSelectPill(
          key: const ValueKey<String>('cd_filter_open'),
          label: current == null ? _s('全部', 'All') : categoryNameLabel(current.name),
          dotColor: current?.color,
          onTap: _openFilterSheet,
        ),
        const SizedBox(width: 8),
        CountdownSelectPill(
          key: const ValueKey<String>('cd_sort_open'),
          label: _sortLabel(_sort),
          onTap: _openSortSheet,
        ),
        const Spacer(),
        if (_sort == CountdownSort.manual)
          Text(
            _s('长按拖动排序', 'Long-press to drag'),
            key: const ValueKey<String>('cd_manual_hint'),
            style: TextStyle(fontSize: 11, color: palette.textTertiary),
          ),
      ],
    );
  }

  String _sortLabel(CountdownSort sort) {
    switch (sort) {
      case CountdownSort.recent:
        return _s('最近', 'Most recent');
      case CountdownSort.category:
        return _s('按分类', 'By category');
      case CountdownSort.manual:
        return _s('手动', 'Manual');
    }
  }

  Future<void> _openFilterSheet() async {
    final String? picked = await showAppSheet<String>(
      context,
      title: _s('按分类筛选', 'Filter by category'),
      children: <Widget>[
        _sheetChoice(
          key: const ValueKey<String>('cd_filter_all'),
          label: _s('全部', 'All'),
          checked: _filter == 'all',
          color: paletteOf(context).brandBlue,
          value: 'all',
        ),
        for (final CountdownCategory c in _store.categories)
          _sheetChoice(
            key: ValueKey<String>('cd_filter_${c.id}'),
            label: categoryNameLabel(c.name),
            checked: _filter == c.id,
            color: c.color,
            value: c.id,
          ),
      ],
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  Future<void> _openSortSheet() async {
    final String? picked = await showAppSheet<String>(
      context,
      title: _s('排序方式', 'Sort by'),
      children: <Widget>[
        _sheetChoice(
          key: const ValueKey<String>('cd_sort_recent'),
          label: _s('最近', 'Most recent'),
          subtitle: _s('离下一次发生最近的排前面，已过的排后面', 'Closest upcoming first, past entries after'),
          checked: _sort == CountdownSort.recent,
          value: 'recent',
        ),
        _sheetChoice(
          key: const ValueKey<String>('cd_sort_category'),
          label: _s('按分类', 'By category'),
          subtitle: _s('先按分类顺序，同分类内再按最近', 'Category order first, then closest in each category'),
          checked: _sort == CountdownSort.category,
          value: 'category',
        ),
        _sheetChoice(
          key: const ValueKey<String>('cd_sort_manual'),
          label: _s('手动', 'Manual'),
          subtitle: _s('按你拖出来的顺序；长按卡片即可拖动', 'Order you set by dragging; long-press a card to drag it'),
          checked: _sort == CountdownSort.manual,
          value: 'manual',
        ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = CountdownSort.values.firstWhere((CountdownSort s) => s.name == picked));
  }

  Widget _sheetChoice({
    required Key key,
    required String label,
    required String value,
    required bool checked,
    Color? color,
    String? subtitle,
  }) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      key: key,
      onTap: () => Navigator.of(context).pop(value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
        child: Row(
          children: <Widget>[
            if (color != null) ...<Widget>[CountdownCategoryDot(color: color, size: 8), const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: checked ? FontWeight.w700 : FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(subtitle, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                    ),
                ],
              ),
            ),
            if (checked) Icon(Icons.check, size: 18, color: palette.brandBlue),
          ],
        ),
      ),
    );
  }

  /// 手动排序：长按卡片拖动，松手落位（与认知树文件夹同一种手感）
  Widget _manualList(List<CountdownEvent> list) {
    return SpringReorderList<CountdownEvent>(
      key: const ValueKey<String>('cd_manual_list'),
      items: list,
      idOf: (CountdownEvent e) => e.id,
      rowExtent: 84,
      onReorder: (int oldIndex, int newIndex) {
        final List<String> ids = list.map((CountdownEvent e) => e.id).toList();
        final String moved = ids.removeAt(oldIndex);
        ids.insert(newIndex, moved);
        unawaited(_store.reorder(ids));
      },
      onLongPressIdle: _showActions,
      rowBuilder: (BuildContext context, CountdownEvent e, bool lifted) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(height: 74, child: _card(e, dragMode: true)),
      ),
    );
  }

  /// [dragMode] 为真时卡片不再自己接管长按：长按交给外层的拖拽列表
  /// （长按即起拖，没拖动就抬手由列表回弹操作菜单），否则内层长按会先赢，
  /// 卡片永远拖不起来。
  Widget _card(CountdownEvent e, {bool dragMode = false}) {
    final DateTime now = DateTime.now();
    final CountdownCategory cat = _store.categoryOf(e.categoryId);
    final CountdownMode mode = CountdownEngine.effectiveMode(e, now);
    final int days = CountdownEngine.signedDays(e, now);
    final String headline = CountdownEngine.headline(e, now);
    final String lunar = LunarHelper.label(e.target);
    final AppPalette palette = paletteOf(context);
    return GestureDetector(
      onLongPress: dragMode ? null : () => _showActions(e),
      child: InkWell(
        key: ValueKey<String>('cd_card_${e.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openDetail(e),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.cardStroke),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              titleLabel(e.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (e.repeating)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: cat.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(e.repeat.label, style: TextStyle(fontSize: 10, color: cat.color)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: <Widget>[
                          CountdownCategoryDot(color: cat.color),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              <String>[
                                categoryNameLabel(cat.name),
                                CountdownEngine.dateTextOf(e.target),
                                CountdownEngine.weekdayLabel(e.target),
                                if (lunar.isNotEmpty) lunar,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      days.abs().toString(),
                      style: TextStyle(
                        fontSize: 26,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: mode == CountdownMode.countdown ? palette.brandBlueDark : palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(headline, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEdit() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CountdownEditPage()));
  }

  Future<void> _openDetail(CountdownEvent e) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CountdownDetailPage(eventId: e.id)));
  }

  Future<void> _openArchive() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CountdownArchivePage()));
  }

  Future<void> _showActions(CountdownEvent e) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(_s('编辑', 'Edit')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CountdownEditPage(event: e)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(_s('移到归档', 'Move to archive')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(_store.setArchived(e.id, true).then((_) => CountdownReminder.sync(_store)));
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: paletteOf(context).danger),
              title: Text(_s('删除', 'Delete'), style: TextStyle(color: paletteOf(context).danger)),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _confirmDelete(e);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(CountdownEvent e) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(_s('删除这条？', 'Delete this entry?')),
        content: Text(
          _en
              ? '“${titleLabel(e.title)}” will disappear from the list, and its reminder and widget entry will be cleared.'
              : '「${e.title}」会从列表里消失，提醒与小组件同步清掉。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_s('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_s('删除', 'Delete'), style: TextStyle(color: paletteOf(context).danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.remove(e.id);
    await CountdownReminder.sync(_store);
  }

  Future<void> _export(String kind) async {
    final String? path = kind == 'csv'
        ? await CountdownExport.shareCsv(_store)
        : await CountdownExport.shareBackup(_store);
    if (!mounted) return;
    AppToast.show(context,
      SnackBar(
        content: Text(
          path == null
              ? _s('导出没成功，稍后再试', 'Export failed, try again later')
              : _s('已生成文件，选择保存位置或分享', 'File created. Choose where to save it or share it'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
