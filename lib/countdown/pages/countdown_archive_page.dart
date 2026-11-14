import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/countdown_store.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import '../services/countdown_reminder.dart';
import '../widgets/countdown_widgets.dart';

/// 归档页：过期不重复的倒计时会自己进来，这里可以恢复或删掉
class CountdownArchivePage extends StatefulWidget {
  const CountdownArchivePage({super.key});

  @override
  State<CountdownArchivePage> createState() => _CountdownArchivePageState();
}

class _CountdownArchivePageState extends State<CountdownArchivePage> {
  final CountdownStore _store = CountdownStore.instance;

  @override
  void initState() {
    super.initState();
    if (!_store.loaded) unawaited(_store.load());
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const CountdownTopBar(title: '归档', subtitle: '过期不重复的倒计时会自动进来'),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) {
                  final List<CountdownEvent> list = _store.archivedEvents;
                  if (list.isEmpty) {
                    return const CountdownEmpty(text: '归档是空的。\n过期且不重复的倒计时会自动移到这里。');
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                    itemCount: list.length,
                    itemBuilder: (BuildContext context, int index) {
                      final CountdownEvent e = list[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CountdownCard(
                          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      e.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: <Widget>[
                                        CountdownCategoryDot(color: _store.categoryOf(e.categoryId).color),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            '${_store.categoryOf(e.categoryId).name} · '
                                            '${CountdownEngine.dateTextOf(e.target)} · ${e.repeat.label}',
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
                              TextButton(
                                key: ValueKey<String>('cd_restore_${e.id}'),
                                onPressed: () async {
                                  await _store.setArchived(e.id, false);
                                  await CountdownReminder.sync(_store);
                                },
                                child: const Text('恢复', style: TextStyle(fontSize: 12.5)),
                              ),
                              IconButton(
                                key: ValueKey<String>('cd_archive_delete_${e.id}'),
                                onPressed: () => _confirmDelete(e),
                                tooltip: '删除',
                                icon: Icon(Icons.delete_outline, size: 18, color: palette.textTertiary),
                                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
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
        title: const Text('彻底删除？'),
        content: Text('「${e.title}」删掉后找不回来。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('删除', style: TextStyle(color: paletteOf(context).danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.remove(e.id);
    await CountdownReminder.sync(_store);
  }
}
