import 'dart:convert';

import '../../i18n/app_language.dart';
import '../data/mistake_store.dart';
import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';
import 'mistake_native.dart';

/// 复习提醒：把「没掌握 + 下次重做在未来」的题排成原生闹钟
///
/// 和便签/倒计时同一套思路：整表替换、稳定 id、先比签名再下发。
/// 到点通知点开直达「今天要重做」页；已经过期的题不再排闹钟（页面里仍然在队列里）。
class MistakeReminder {
  MistakeReminder._();

  static String? _lastSignature;

  static int stableId(String id) {
    int hash = 0;
    for (final int unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static List<Map<String, Object?>> buildAlarms(MistakeStore store, {DateTime? now}) {
    if (!store.reminderOn) return const <Map<String, Object?>>[];
    final DateTime at = now ?? DateTime.now();
    final List<Map<String, Object?>> alarms = <Map<String, Object?>>[];
    for (final MistakeItem e in store.allItems) {
      if (e.mastered) continue;
      final DateTime? next = e.nextReviewAt;
      if (next == null || next.isBefore(at)) continue;
      alarms.add(<String, Object?>{
        'id': stableId(e.id),
        'mistakeId': e.id,
        'title': LanguageStore.instance.isEnglish ? 'Mistakes to redo' : '错题该重做了',
        'body': _bodyOf(e),
        'at': next.millisecondsSinceEpoch,
      });
    }
    return alarms;
  }

  static String _bodyOf(MistakeItem item) {
    final String subject = item.subject.trim();
    final String head = subject.isEmpty ? item.title : '${MistakeEngine.subjectLabel(subject)} · ${item.title}';
    return '$head · ${MistakeEngine.dayText(item.nextReviewAt ?? DateTime.now(), DateTime.now())}';
  }

  static Future<void> sync(MistakeStore store, {DateTime? now, bool force = false}) async {
    final List<Map<String, Object?>> alarms = buildAlarms(store, now: now);
    final String signature = jsonEncode(alarms);
    if (!force && signature == _lastSignature) return;
    _lastSignature = signature;
    await MistakeNative.syncAlarms(alarms);
  }

  static int pendingCount(MistakeStore store, {DateTime? now}) => buildAlarms(store, now: now).length;

  static void resetCache() => _lastSignature = null;
}
