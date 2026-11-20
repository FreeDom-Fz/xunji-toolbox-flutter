import '../../i18n/app_language.dart';
import '../data/ledger_fixed.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import 'ledger_native.dart';

/// 固定支出提醒的统一出口：首页统计页和全量恢复后都走这一份，
/// 免得两处各拼一遍闹钟清单、口径慢慢分叉。
class LedgerReminder {
  LedgerReminder._();

  /// 按当前固定支出设置重建三个月的提醒；关掉提醒时清空。
  /// 返回通知权限是否到位（关掉提醒一律算 true）。
  static Future<bool> syncFixed(LedgerStore store, {bool ask = false}) async {
    if (!store.fixedReminder) {
      await LedgerNative.syncFixedAlarms(<Map<String, Object>>[]);
      return true;
    }
    bool granted = await LedgerNative.hasNotificationPermission();
    if (!granted && ask) granted = await LedgerNative.requestNotificationPermission();
    if (!granted) return false;

    final List<FixedExpense> items = LedgerFixed.detect(store, marks: store.fixedMarks, hides: store.fixedHides);
    final int total = items.fold<int>(0, (int acc, FixedExpense f) => acc + f.monthlyCents);
    final bool en = LanguageStore.instance.isEnglish;
    final String detail = items.isEmpty
        ? (en ? 'No fixed costs this month' : '这个月还没有固定支出')
        : (en
            ? 'Fixed costs this month: about ${L.money(total)} (${items.length} items). ${items.take(3).map((FixedExpense f) => '${f.name} ${L.money(f.monthlyCents)}').join(', ')}${items.length > 3 ? ', …' : ''}. Check whether they were charged.'
            : '本月固定支出约 ${L.money(total)}（${items.length} 项）：${items.take(3).map((FixedExpense f) => '${f.name} ${L.money(f.monthlyCents)}').join('、')}${items.length > 3 ? ' 等' : ''}；记得核对是否已扣款');
    final List<DateTime> dates = LedgerFixed.nextReminderDates(day: store.fixedReminderDay, count: 3);
    final List<Map<String, Object>> alarms = <Map<String, Object>>[
      for (final DateTime d in dates)
        <String, Object>{
          'id': 930000 + (d.year % 100) * 10000 + d.month * 100 + d.day,
          'title': en ? 'Fixed cost reminder · day ${store.fixedReminderDay}' : '固定支出提醒 · 每月 ${store.fixedReminderDay} 日',
          'body': detail,
          'at': d.millisecondsSinceEpoch,
        },
    ];
    await LedgerNative.syncFixedAlarms(alarms);
    return true;
  }
}
