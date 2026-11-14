import 'dart:async';

import 'package:flutter/material.dart';

import 'data/countdown_store.dart';
import 'pages/countdown_detail_page.dart';
import 'pages/countdown_edit_page.dart';
import 'pages/countdown_page.dart';
import 'services/countdown_reminder.dart';

/// 倒计时模块入口：先保证数据已加载，再同步一次闹钟与小组件，然后进列表
///
/// 同步放在进页面之前做、但**不阻塞**导航：进页面即见列表，闹钟与小组件在后台
/// 安静地对齐（App 冷启动、每次进来都会对一次，避免改完数据后闹钟还是旧的）。
class CountdownRouter {
  CountdownRouter._();

  static Future<void> open(BuildContext context) async {
    final CountdownStore store = CountdownStore.instance;
    if (!store.loaded) await store.load();
    unawaited(CountdownReminder.sync(store));
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/countdown'),
        builder: (_) => const CountdownPage(),
      ),
    );
  }

  /// 全局搜索直达某一条倒计时 / 纪念日
  static Future<void> openDetail(BuildContext context, String id) async {
    final CountdownStore store = CountdownStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CountdownDetailPage(eventId: id)));
  }

  /// 直接进新建页（备用：以后接快捷方式/磁贴时用）
  static Future<void> openCreate(BuildContext context) async {
    final CountdownStore store = CountdownStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CountdownEditPage()));
  }
}
