import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 回收站：删除的记录留 30 天，可恢复也可彻底删除
///
/// 顶栏「选择」进多选态，之后能批量恢复、批量彻底删除。彻底删除不可逆，
/// 批量这一下会先确认一次；恢复不留痕迹，和列表里的删除一样不二次确认。
class MemoTrashPage extends StatefulWidget {
  const MemoTrashPage({super.key});

  @override
  State<MemoTrashPage> createState() => _MemoTrashPageState();
}

class _MemoTrashPageState extends State<MemoTrashPage> {
  final Set<String> _selected = <String>{};
  bool _selecting = false;

  List<MemoItem> get _items => MemoStore.instance.trashedItems;

  bool get _allSelected =>
      _items.isNotEmpty && _selected.length >= _items.length;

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
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(_items.map((MemoItem e) => e.id));
      }
    });
  }

  Future<void> _emptyAll() async {
    final AppPalette palette = paletteOf(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(_s('清空回收站？', 'Empty the trash?')),
        content: Text(
          _s('清空后这些记录无法再恢复。', 'These records cannot be recovered afterwards.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
            child: Text(_s('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: palette.danger),
            child: Text(_s('清空', 'Empty')),
          ),
        ],
      ),
    );
    if (ok == true) await MemoStore.instance.emptyTrash();
  }

  Future<void> _restoreSelected() async {
    final Set<String> ids = Set<String>.from(_selected);
    if (ids.isEmpty) return;
    await MemoStore.instance.restoreMany(ids);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _selecting = false;
    });
    _toast(_en ? 'Restored ${ids.length}' : '已恢复 ${ids.length} 条');
  }

  Future<void> _purgeSelected() async {
    final Set<String> ids = Set<String>.from(_selected);
    if (ids.isEmpty) return;
    final AppPalette palette = paletteOf(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          _en
              ? 'Delete ${ids.length} items for good?'
              : '彻底删除 ${ids.length} 条？',
        ),
        content: Text(
          _s('彻底删除之后无法恢复。', 'Once deleted, they cannot be recovered.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
            child: Text(_s('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: palette.danger),
            child: Text(_s('彻底删除', 'Delete for good')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await MemoStore.instance.purgeMany(ids);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _selecting = false;
    });
    _toast(_en ? 'Deleted ${ids.length} for good' : '已彻底删除 ${ids.length} 条');
  }

  void _toast(String text) {
    AppToast.show(context,
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          content: Text(text),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop && _selecting) _exitSelecting();
      },
      child: Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: MemoStore.instance,
            builder: (BuildContext context, Widget? _) {
              final List<MemoItem> items = _items;
              return Column(
                children: <Widget>[
                  MemoTopBar(
                    title: _selecting
                        ? (_en
                              ? '${_selected.length} selected'
                              : '已选 ${_selected.length} 条')
                        : _s('回收站', 'Trash'),
                    subtitle: _selecting
                        ? _s('恢复后回到便签里', 'Restored items go back to Notes')
                        : (_en
                              ? 'Restorable for ${MemoStore.trashKeepDays} days'
                              : '保留 ${MemoStore.trashKeepDays} 天，可随时恢复'),
                    onBack: _selecting ? _exitSelecting : null,
                    actions: _selecting
                        ? <Widget>[
                            TextButton(
                              key: const ValueKey<String>('trash_select_all'),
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
                              key: const ValueKey<String>('trash_select_exit'),
                              onPressed: _exitSelecting,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: Text(_s('完成', 'Done')),
                            ),
                          ]
                        : <Widget>[
                            if (items.isNotEmpty)
                              MemoIconAction(
                                icon: Icons.delete_sweep_outlined,
                                tooltip: _s('清空回收站', 'Empty trash'),
                                onTap: _emptyAll,
                              ),
                            if (items.isNotEmpty)
                              TextButton(
                                key: const ValueKey<String>(
                                  'trash_select_enter',
                                ),
                                onPressed: _enterSelecting,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(_s('选择', 'Select')),
                              ),
                          ],
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? MemoEmpty(
                            text: _s('回收站是空的', 'Trash is empty'),
                            icon: Icons.restore_from_trash_rounded,
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) =>
                                _row(items[index], palette),
                          ),
                  ),
                  if (_selecting) _selectionBar(palette),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(MemoItem item, AppPalette palette) {
    final int left = MemoEngine.trashDaysLeft(item.deletedAt ?? item.updatedAt);
    final bool selected = _selected.contains(item.id);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _selecting ? () => _toggleSelect(item.id) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: selected
              ? palette.brandBlue.withValues(alpha: 0.08)
              : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.cardStroke),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_selecting) ...<Widget>[
              MemoSelectDot(
                selected: selected,
                color: Color(item.kind.colorValue),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: MemoKindDot(color: Color(item.kind.colorValue)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.displayTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _en
                          ? '${item.kind.label} · ${left}d left to restore'
                          : '${item.kind.label} · 剩余 $left 天可恢复',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
                  if (!_selecting)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        TextButton(
                          onPressed: () => MemoStore.instance.restore(item.id),
                          child: Text(_s('恢复', 'Restore')),
                        ),
                        TextButton(
                          onPressed: () => MemoStore.instance.purge(item.id),
                          style: TextButton.styleFrom(
                            foregroundColor: palette.danger,
                          ),
                          child: Text(_s('彻底删除', 'Delete for good')),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectionBar(AppPalette palette) {
    final int count = _selected.length;
    final Color dangerFill = Color.lerp(palette.danger, Colors.black, 0.22)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton(
              key: const ValueKey<String>('trash_select_restore'),
              onPressed: count == 0 ? null : _restoreSelected,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 46),
                side: BorderSide(color: palette.cardStroke),
                foregroundColor: palette.textPrimary,
              ),
              child: Text(
                count == 0
                    ? _s('恢复', 'Restore')
                    : (_en ? 'Restore $count' : '恢复 $count 条'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey<String>('trash_select_purge'),
              onPressed: count == 0 ? null : _purgeSelected,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                backgroundColor: dangerFill,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: Text(
                count == 0
                    ? _s('彻底删除', 'Delete for good')
                    : (_en ? 'Delete $count for good' : '彻底删除 $count 条'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
