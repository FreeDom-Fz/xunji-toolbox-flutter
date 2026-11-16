import 'package:flutter/material.dart';

import 'pages/checkin_detail_page.dart';
import 'pages/checkin_page.dart';

/// 打卡模块的页面入口，首页和搜索都从这里进，避免两处各写一遍路由。
class CheckInRouter {
  CheckInRouter._();

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/checkin'),
        builder: (_) => const CheckInPage(),
      ),
    );
  }

  static Future<void> openDetail(BuildContext context, String habitId) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/checkin/detail'),
        builder: (_) => CheckInDetailPage(habitId: habitId),
      ),
    );
  }
}
