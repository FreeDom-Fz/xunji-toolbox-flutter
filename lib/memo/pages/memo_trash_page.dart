import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';

/// 回收站：删除的记录留 30 天，可恢复也可彻底删除
class MemoTrashPage extends StatelessWidget {
  const MemoTrashPage({super.key});

  Future<void> _emptyAll(BuildContext context) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('清空回收站？'),
        content: const Text('清空后这些记录无法再恢复。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) await MemoStore.instance.emptyTrash();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: MemoStore.instance,
          builder: (BuildContext context, Widget? _) {
            final List<MemoItem> items = MemoStore.instance.trashedItems;
            return Column(
              children: <Widget>[
                MemoTopBar(
                  title: '回收站',
                  subtitle: '保留 ${MemoStore.trashKeepDays} 天，可随时恢复',
                  actions: <Widget>[
                    if (items.isNotEmpty)
                      MemoIconAction(
                        icon: Icons.delete_sweep_outlined,
                        tooltip: '清空回收站',
                        onTap: () => _emptyAll(context),
                      ),
                  ],
                ),
                Expanded(
                  child: items.isEmpty
                      ? const MemoEmpty(
                          text: '回收站是空的',
                          icon: Icons.restore_from_trash_rounded,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            final MemoItem item = items[index];
                            final int left = MemoEngine.trashDaysLeft(
                              item.deletedAt ?? item.updatedAt,
                            );
                            return Container(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                10,
                                12,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceContainer,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: palette.cardStroke),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Padding(
                                        padding: const EdgeInsets.only(top: 7),
                                        child: MemoKindDot(
                                          color: Color(item.kind.colorValue),
                                        ),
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
                                      '${item.kind.label} · 剩余 $left 天可恢复',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: palette.textTertiary,
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: <Widget>[
                                      TextButton(
                                        onPressed: () =>
                                            MemoStore.instance.restore(item.id),
                                        child: const Text('恢复'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            MemoStore.instance.purge(item.id),
                                        style: TextButton.styleFrom(
                                          foregroundColor: palette.danger,
                                        ),
                                        child: const Text('彻底删除'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
