import 'dart:convert';

import '../../i18n/app_language.dart';
import 'countdown_native.dart';
import '../data/countdown_store.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 提醒的排期与同步：页面只管调 [sync]，具体该在哪一刻响在这里算
///
/// 口径：
/// - 每个事件在同一时刻只挂**一个**闹钟，取所有候选提醒里最近的一个：
///   「提前 N 天」和「当天提醒」都在当天的 [CountdownEvent.remindHour]:[remindMinute] 响；
/// - 算不出未来时刻就不排，不会因为提醒配错而丢条目；
/// - 重复事件只排下一次，响过之后 App 下次打开会重排后面那一次
///   （原生闹钟不做无限重复，避免 App 卸载后残留）。
class CountdownReminder {
  CountdownReminder._();

  static int _stableId(String id) {
    int hash = 0;
    for (final int code in id.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    // 0 留给「无提醒」用
    return hash == 0 ? 1 : hash;
  }

  /// 一条事件接下来会发生的 1~3 次（不重复的只有一次）
  static List<DateTime> upcomingOccurrences(CountdownEvent e, DateTime now) {
    final List<DateTime> out = <DateTime>[];
    DateTime cursor = now;
    for (int i = 0; i < 3; i++) {
      final DateTime occ = CountdownEngine.occurrenceOnOrAfter(e, cursor);
      out.add(occ);
      if (!e.repeating) break;
      // 跳到这次发生之后，再算下一次
      cursor = DateTime(occ.year, occ.month, occ.day).add(const Duration(days: 1));
    }
    return out;
  }

  /// 一条事件所有未来的提醒时刻（升序、去重）
  static List<DateTime> upcomingTimes(CountdownEvent e, DateTime now) {
    if (!e.hasAnyReminder) return const <DateTime>[];
    final List<DateTime> out = <DateTime>[];
    for (final DateTime occurrence in upcomingOccurrences(e, now)) {
      final DateTime day = DateTime(occurrence.year, occurrence.month, occurrence.day);
      final DateTime base = DateTime(day.year, day.month, day.day, e.remindHour, e.remindMinute);
      if (e.remindOnDay && base.isAfter(now)) out.add(base);
      if (e.remindBeforeDays >= 0) {
        final DateTime at = base.subtract(Duration(days: e.remindBeforeDays));
        if (at.isAfter(now)) out.add(at);
      }
    }
    out.sort();
    final List<DateTime> unique = <DateTime>[];
    for (final DateTime t in out) {
      if (unique.isEmpty || unique.last != t) unique.add(t);
    }
    return unique;
  }

  static DateTime? nextTime(CountdownEvent e, DateTime now) {
    final List<DateTime> times = upcomingTimes(e, now);
    return times.isEmpty ? null : times.first;
  }

  /// 给原生的一份完整闹钟清单
  static List<Map<String, Object?>> buildAlarms(CountdownStore store, DateTime now) {
    final List<Map<String, Object?>> alarms = <Map<String, Object?>>[];
    for (final CountdownEvent e in store.activeEvents) {
      final DateTime? at = nextTime(e, now);
      if (at == null) continue;
      alarms.add(<String, Object?>{
        'id': _stableId(e.id),
        'eventId': e.id,
        'title': titleLabel(e.title),
        'body': _body(e, now),
        'at': at.millisecondsSinceEpoch,
      });
    }
    return alarms;
  }

  static String _body(CountdownEvent e, DateTime now) {
    final CountdownMode mode = CountdownEngine.effectiveMode(e, now);
    final int days = CountdownEngine.signedDays(e, now);
    final String when = CountdownEngine.dateTextOf(CountdownEngine.occurrenceOnOrAfter(e, now));
    if (days == 0) return _en ? '$when · Today' : '$when · 就是今天';
    if (days < 0) {
      final int n = -days;
      return _en ? '$when · $n ${n == 1 ? 'day' : 'days'} past' : '$when · 已过去 $n 天';
    }
    if (mode == CountdownMode.countdown) {
      return _en ? '$when · $days ${days == 1 ? 'day' : 'days'} left' : '$when · 还有 $days 天';
    }
    return _en ? '$when · $days ${days == 1 ? 'day' : 'days'} elapsed' : '$when · 已经 $days 天';
  }

  /// 重建全部闹钟 + 推送小组件快照；任何一步失败都不抛给调用方
  static Future<void> sync(CountdownStore store, {DateTime? now}) async {
    final DateTime at = now ?? DateTime.now();
    await CountdownNativeBridge.syncAlarms(buildAlarms(store, at));
    await pushWidgets(store, now: at);
  }

  /// 小组件快照：按「最近要发生」排序取前 5 条
  static Future<void> pushWidgets(CountdownStore store, {DateTime? now}) async {
    final DateTime at = now ?? DateTime.now();
    final List<CountdownEvent> items = List<CountdownEvent>.from(store.activeEvents)
      ..sort(
        (CountdownEvent a, CountdownEvent b) =>
            CountdownEngine.bigNumber(a, at).compareTo(CountdownEngine.bigNumber(b, at)),
      );
    final List<Map<String, Object?>> top = items.take(5).map((CountdownEvent e) {
      final int n = CountdownEngine.bigNumber(e, at);
      return <String, Object?>{
        'title': titleLabel(e.title),
        'days': n,
        'headline': CountdownEngine.headline(e, at),
        'date': CountdownEngine.dateTextOf(CountdownEngine.occurrenceOnOrAfter(e, at)),
        'color': store.categoryOf(e.categoryId).colorValue,
        'mode': CountdownEngine.effectiveMode(e, at).name,
      };
    }).toList();
    final String json = jsonEncode(<String, Object?>{
      'updatedAt': at.toIso8601String(),
      'items': top,
      'total': store.activeEvents.length,
    });
    await CountdownNativeBridge.updateWidgets(json);
  }
}

/// 把原生调用收在一处，测试里可以整体替换掉
class CountdownNativeBridge {
  CountdownNativeBridge._();

  static Future<void> Function(List<Map<String, Object?>> alarms) syncAlarms = _defaultSync;
  static Future<void> Function(String json) updateWidgets = _defaultWidgets;

  static Future<void> _defaultSync(List<Map<String, Object?>> alarms) => CountdownNative.syncAlarms(alarms);

  static Future<void> _defaultWidgets(String json) => CountdownNative.updateWidgets(json);
}
