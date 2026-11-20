import 'dart:convert';

import '../../i18n/app_language.dart';
import '../data/memo_store.dart';
import '../models/memo_models.dart';
import 'memo_native.dart';

/// 待办到期提醒：把「未完成 + 有截止时间 + 时间还没到」的待办排成闹钟
///
/// 与倒计时同一套做法：整表替换、稳定 id 去重、过期的不排。同步时会先比对
/// 签名，内容没变就不重新下发，避免边打字边重排闹钟。
class MemoReminder {
  MemoReminder._();

  static String? _lastSignature;

  /// 闹钟 id：由记录 id 稳定派生（取 31 位正整数，够散且不会溢出）
  static int stableId(String id) {
    int hash = 0;
    for (final int unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static List<Map<String, Object?>> buildAlarms(
    MemoStore store, {
    DateTime? now,
  }) {
    final DateTime at = now ?? DateTime.now();
    final List<Map<String, Object?>> alarms = <Map<String, Object?>>[];
    for (final MemoItem e in store.activeItems) {
      if (e.kind != MemoKind.todo || e.done) continue;
      final DateTime? due = e.dueAt;
      if (due == null || due.isBefore(at)) continue;
      alarms.add(<String, Object?>{
        'id': stableId(e.id),
        'memoId': e.id,
        'title': LanguageStore.instance.isEnglish
            ? 'To-do reminder'
            : '待办提醒',
        'body': e.displayTitle,
        'at': due.millisecondsSinceEpoch,
      });
    }
    return alarms;
  }

  /// 下发闹钟；[force] 为真时忽略签名缓存
  static Future<void> sync(
    MemoStore store, {
    DateTime? now,
    bool force = false,
  }) async {
    final List<Map<String, Object?>> alarms = buildAlarms(store, now: now);
    final String signature = jsonEncode(alarms);
    if (!force && signature == _lastSignature) return;
    _lastSignature = signature;
    await MemoNativeBridge.syncAlarms(alarms);
  }

  /// 统计还有多少条待办挂着未来的提醒
  static int pendingCount(MemoStore store, {DateTime? now}) =>
      buildAlarms(store, now: now).length;

  /// 测试用：清掉签名缓存
  static void resetCache() => _lastSignature = null;
}
