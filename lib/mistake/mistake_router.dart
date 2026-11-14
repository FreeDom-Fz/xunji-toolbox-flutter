import 'package:flutter/material.dart';

import 'pages/mistake_book_page.dart';
import 'pages/mistake_review_page.dart';

/// 错题本入口：首页卡片、搜索详情的「打开错题本」、复习通知深链都走这里
class MistakeBookRouter {
  MistakeBookRouter._();

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/mistake'),
        builder: (_) => const MistakeBookPage(),
      ),
    );
  }

  /// 通知点开：直接落到「今天要重做」，不先进错题本首页
  static Future<void> openReview(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/mistake/review'),
        builder: (_) => const MistakeReviewPage(),
      ),
    );
  }

  /// 冷启动 / 运行中从原生转发过来时没有现成 context，用全局导航键
  static Future<void> openReviewFromRoot(GlobalKey<NavigatorState> key) async {
    final NavigatorState? nav = key.currentState;
    if (nav == null) return;
    await nav.push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/mistake/review'),
        builder: (_) => const MistakeReviewPage(),
      ),
    );
  }
}
