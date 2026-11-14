import 'package:flutter/material.dart';

import 'data/focus_store.dart';
import 'pages/focus_page.dart';

/// 学习专注入口
class FocusRouter {
  FocusRouter._();

  static Future<void> open(BuildContext context) async {
    final FocusStore store = FocusStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/focus'),
        builder: (_) => const FocusPage(),
      ),
    );
  }

  /// 全局搜索直达某一条专注记录
  static Future<void> openEntry(BuildContext context, String sessionId) async {
    final FocusStore store = FocusStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/focus'),
        builder: (_) => FocusPage(initialSessionId: sessionId),
      ),
    );
  }

  /// 点通知进应用时用：手上只有根导航键，没有 BuildContext
  static Future<void> openFromRoot(GlobalKey<NavigatorState> navigatorKey) async {
    final FocusStore store = FocusStore.instance;
    if (!store.loaded) await store.load();
    final NavigatorState? navigator = navigatorKey.currentState;
    if (navigator == null) return;
    await navigator.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/focus'),
        builder: (_) => const FocusPage(),
      ),
    );
  }
}
