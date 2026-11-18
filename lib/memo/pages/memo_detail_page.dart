import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';
import 'memo_compose_sheet.dart';
import 'memo_diary_page.dart';
import 'memo_quick_page.dart';

/// 记录详情：完整时间戳只在这里给看，不给改
///
/// 三类记录共用这一页，只有待办多出「完成 / 截止」两条信息；
/// 编辑入口按类型走各自的编辑页或面板，详情页自身不直接改内容。
class MemoDetailPage extends StatefulWidget {
  const MemoDetailPage({super.key, required this.id});

  final String id;

  @override
  State<MemoDetailPage> createState() => _MemoDetailPageState();
}

class _MemoDetailPageState extends State<MemoDetailPage> {
  MemoItem? get _item => MemoStore.instance.itemById(widget.id);

  Future<void> _edit(MemoItem item) async {
    switch (item.kind) {
      case MemoKind.quick:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => MemoQuickPage(initial: item)),
        );
      case MemoKind.diary:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => MemoDiaryPage(initial: item)),
        );
      case MemoKind.todo:
        final MemoTodoDraft? draft = await showMemoTodoSheet(
          context,
          initial: MemoTodoDraft(text: item.text, dueAt: item.dueAt),
        );
        if (draft == null) return;
        await MemoStore.instance.upsert(
          item.copyWith(
            text: draft.text,
            dueAt: draft.dueAt,
            clearDueAt: draft.dueAt == null,
          ),
        );
    }
  }

  Future<void> _toggleDue(MemoItem item) async {
    if (item.dueAt != null) {
      await MemoStore.instance.upsert(item.copyWith(clearDueAt: true));
      return;
    }
    final DateTime? at = await pickMemoDateTime(context);
    if (at == null) return;
    await MemoStore.instance.upsert(item.copyWith(dueAt: at));
  }

  Future<void> _delete(MemoItem item) async {
    final AppPalette palette = paletteOf(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('删除这条记录？'),
        content: const Text('删除后会进回收站，30 天内可以恢复。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: palette.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await MemoStore.instance.moveToTrash(item.id);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ListenableBuilder(
      listenable: MemoStore.instance,
      builder: (BuildContext context, Widget? _) {
        final MemoItem? item = _item;
        if (item == null) {
          return Scaffold(
            backgroundColor: palette.surface,
            body: SafeArea(
              child: Column(
                children: <Widget>[
                  const MemoTopBar(title: '记录'),
                  Expanded(
                    child: MemoEmpty(
                      text: '这条记录已经不在了',
                      icon: Icons.inbox_rounded,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final Color kindColor = Color(item.kind.colorValue);
        return Scaffold(
          backgroundColor: palette.surface,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                MemoTopBar(
                  title: item.kind.label,
                  subtitle:
                      '${MemoEngine.dateText(item.createdAt)} ${MemoEngine.weekdayLabel(item.createdAt)}',
                  actions: <Widget>[
                    MemoIconAction(
                      icon: Icons.edit_outlined,
                      tooltip: '编辑',
                      onTap: () => _edit(item),
                    ),
                    MemoIconAction(
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除',
                      onTap: () => _delete(item),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainer,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.cardStroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                MemoKindDot(color: kindColor, size: 8),
                                const SizedBox(width: 8),
                                Text(
                                  item.kind.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.textTertiary,
                                  ),
                                ),
                                if (item.kind == MemoKind.todo) ...<Widget>[
                                  const SizedBox(width: 8),
                                  _StatusChip(done: item.done),
                                ],
                              ],
                            ),
                            if (item.kind == MemoKind.diary &&
                                item.title.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  item.title.trim(),
                                  style: TextStyle(
                                    fontSize: 26,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: SelectableText(
                                item.body.isEmpty ? '（空）' : item.body,
                                style: TextStyle(
                                  fontSize: 16,
                                  height: 1.65,
                                  color: item.done
                                      ? palette.textTertiary
                                      : palette.textPrimary,
                                  decoration: item.done
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: palette.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        decoration: BoxDecoration(
                          color: palette.surfaceContainer,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.cardStroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '时间记录',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _MetaRow(
                              label: '创建时间',
                              value: MemoEngine.stampText(item.createdAt),
                            ),
                            _MetaRow(
                              label: '最后修改',
                              value: MemoEngine.stampText(item.updatedAt),
                            ),
                            if (item.kind == MemoKind.todo) ...<Widget>[
                              _MetaRow(
                                label: '完成时间',
                                value: item.doneAt == null
                                    ? '未完成'
                                    : MemoEngine.stampText(item.doneAt!),
                              ),
                              _MetaRow(
                                label: '截止时间',
                                value: item.dueAt == null
                                    ? '未设置'
                                    : MemoEngine.stampText(item.dueAt!),
                                trailing: InkWell(
                                  onTap: () => _toggleDue(item),
                                  child: Text(
                                    item.dueAt == null ? '设置' : '清除',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.brandBlue,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              '时间戳由系统自动记录，不能手动修改',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: palette.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (item.kind == MemoKind.todo) ...<Widget>[
                        SizedBox(
                          height: 44,
                          child: FilledButton.tonal(
                            key: const ValueKey<String>('memo_detail_toggle'),
                            onPressed: () =>
                                MemoStore.instance.toggleDone(item.id),
                            child: Text(item.done ? '标记为未完成' : '标记为完成'),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      SizedBox(
                        height: 44,
                        child: FilledButton(
                          key: const ValueKey<String>('memo_detail_edit'),
                          onPressed: () => _edit(item),
                          child: const Text('编辑内容'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Color tone = done
        ? palette.textTertiary
        : Color(MemoKind.todo.colorValue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        done ? '已完成' : '未完成',
        style: TextStyle(fontSize: 10, color: tone),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
