import 'package:flutter/material.dart';

import 'data/ledger_store.dart';
import 'models/ledger_models.dart';
import 'pages/ledger_edit_page.dart';
import 'pages/ledger_lock_page.dart';
import 'pages/ledger_page.dart';

/// 记账入口：统一在这里判断「是否需要先解锁」，避免每个入口各写一遍
class LedgerRouter {
  /// 主页卡片 / 快捷方式共用
  static Future<void> open(BuildContext context, {EntryType? type}) async {
    final LedgerStore store = LedgerStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    if (store.lockEnabled) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LedgerLockPage(initialType: type)));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => type == null ? const LedgerPage() : LedgerEditPage(initialType: type)),
    );
  }

  /// 全局搜索直达某一笔账
  static Future<void> openEntry(BuildContext context, String entryId) async {
    final LedgerStore store = LedgerStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    if (store.lockEnabled) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => LedgerLockPage(initialEntryId: entryId)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LedgerPage(initialEntryId: entryId)));
  }

  /// 记录页时间线：进账单页并定位到某一笔，滚到中间亮一下
  static Future<void> openFocus(BuildContext context, String entryId) async {
    final LedgerStore store = LedgerStore.instance;
    if (!store.loaded) await store.load();
    if (!context.mounted) return;
    if (store.lockEnabled) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => LedgerLockPage(focusEntryId: entryId)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LedgerPage(focusEntryId: entryId)));
  }

  /// 桌面快捷方式：month=看本月账单，expense/income=直接记一笔
  ///
  /// 快捷方式从桌面进来时，用户意图是「直接到目标页」，所以先把栈退回首页再压目标页，
  /// 避免在记账页里连按快捷方式叠出一串重复页面。
  static void openFromShortcut(NavigatorState? navigator, String shortcut) {
    if (navigator == null) return;
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
    final EntryType type = shortcut == 'income' ? EntryType.income : EntryType.expense;
    final LedgerStore store = LedgerStore.instance;
    if (shortcut == 'month') {
      if (store.lockEnabled) {
        navigator.push(MaterialPageRoute<void>(builder: (_) => const LedgerLockPage()));
      } else {
        navigator.push(MaterialPageRoute<void>(builder: (_) => const LedgerPage()));
      }
      return;
    }
    if (store.lockEnabled) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => LedgerLockPage(initialType: type)));
    } else {
      navigator.push(MaterialPageRoute<void>(builder: (_) => LedgerEditPage(initialType: type, fromShortcut: true)));
    }
  }
}
