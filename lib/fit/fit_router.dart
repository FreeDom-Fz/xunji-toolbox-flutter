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
}
