import 'package:flutter/material.dart';

import 'data/fit_store.dart';
import 'pages/fit_page.dart';

/// 体重与训练入口
class FitRouter {
  FitRouter._();

  static Future<void> open(BuildContext context) async {
    final FitStore store = FitStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/fit'),
        builder: (_) => const FitPage(),
      ),
    );
  }

  /// 全局搜索直达一条称重 / 训练记录
  static Future<void> openEntry(BuildContext context, {required String id, required bool weight}) async {
    final FitStore store = FitStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/fit'),
        builder: (_) => FitPage(initialRecordId: id, initialWeight: weight),
      ),
    );
  }
}
