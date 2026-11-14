import 'package:flutter/material.dart';

import 'data/work_store.dart';
import 'pages/work_page.dart';

/// 工时与工资入口：先保证数据已加载，再进页面
class WorkRouter {
  WorkRouter._();

  static Future<void> open(BuildContext context) async {
    final WorkStore store = WorkStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/work'),
        builder: (_) => const WorkPage(),
      ),
    );
  }

  /// 全局搜索直达某一个班次
  static Future<void> openEntry(BuildContext context, String shiftId) async {
    final WorkStore store = WorkStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/work'),
        builder: (_) => WorkPage(initialShiftId: shiftId),
      ),
    );
  }
}
