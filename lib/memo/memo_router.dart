import 'dart:async';

import 'package:flutter/material.dart';

import 'data/memo_store.dart';
import 'pages/memo_detail_page.dart';
import 'pages/memo_diary_page.dart';
import 'pages/memo_page.dart';
import 'pages/memo_quick_page.dart';
import 'services/memo_reminder.dart';

/// 便签模块入口：先加载（首次进来才解密），再同步一次待办闹钟，然后进列表
///
/// 与倒计时同一套节奏：同步不阻塞导航，进页面即见内容；每次进来对一次闹钟，
/// 免得上一次改完截止时间后系统里排的还是旧的。
class MemoRouter {
  MemoRouter._();

  static Future<void> open(BuildContext context, {String focusId = ''}) async {
    final MemoStore store = MemoStore.instance;
    if (!store.loaded) await store.load();
    unawaited(MemoReminder.sync(store, force: true));
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/memo'),
        builder: (_) => MemoPage(focusId: focusId),
      ),
    );
  }

  /// 全局搜索直达某一条记录
  static Future<void> openDetail(BuildContext context, String id) async {
    final MemoStore store = MemoStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => MemoDetailPage(id: id)));
  }

  /// 记录页时间线里的日记：先进便签首页，再把日记详情压上去，
  /// 这样返回一次落回便签首页，而不是直接弹回记录页
  static Future<void> openDiaryFromList(BuildContext context, String id) async {
    final MemoStore store = MemoStore.instance;
    if (!store.loaded) await store.load();
    unawaited(MemoReminder.sync(store, force: true));
    if (!context.mounted) return;
    final NavigatorState nav = Navigator.of(context);
    nav.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/memo'),
        builder: (_) => const MemoPage(),
      ),
    );
    nav.push(MaterialPageRoute<void>(builder: (_) => MemoDetailPage(id: id)));
  }

  /// 直达速记页（以后接桌面小组件 / 悬浮窗时用）
  static Future<void> openQuick(BuildContext context) async {
    final MemoStore store = MemoStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoQuickPage()));
  }

  /// 直达日记页（同上）
  static Future<void> openDiary(BuildContext context) async {
    final MemoStore store = MemoStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoDiaryPage()));
  }
}
