import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';

/// 错题本数据仓：单键 JSON，题目 + 设置 + 重做日志
///
/// - 上限 2000 题：超了按创建时间淘汰最旧的（页面上会先提示，store 只兜底）；
/// - 图片不在这里读写，只存文件名；没图也能用（纯文字题干/答案）；
/// - 备份是 JSON，图片随 zip 一起导出（由 MistakeNative 负责打包）。
class MistakeStore extends ChangeNotifier {
  MistakeStore._();

  static final MistakeStore instance = MistakeStore._();

  static const String storageKey = 'mistake_book_v1';
  static const int maxItems = 2000;
  static const int maxReviewLog = 2000;

  /// id 自增序号：同一微秒连续录入两道题时时间戳会撞
  static int _seq = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  List<MistakeItem> _items = <MistakeItem>[];
  List<ReviewLog> _logs = <ReviewLog>[];
  bool _reminderOn = true;

  bool get reminderOn => _reminderOn;

  /// 全部题目，按创建时间倒序（列表默认口径）
  List<MistakeItem> get items {
    final List<MistakeItem> list = List<MistakeItem>.from(_items);
    list.sort((MistakeItem a, MistakeItem b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<MistakeItem> get allItems => List<MistakeItem>.from(_items);

  List<ReviewLog> get logs => List<ReviewLog>.from(_logs);

  int get total => _items.length;

  int get masteredCount => _items.where((MistakeItem e) => e.mastered).length;

  int get activeCount => _items.where((MistakeItem e) => !e.mastered).length;

  /// 到期（含已过期没补做的）的题，先到期先做
  List<MistakeItem> due({DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final List<MistakeItem> list = _items.where((MistakeItem e) => e.dueAt(at)).toList();
    list.sort((MistakeItem a, MistakeItem b) {
      final DateTime? na = a.nextReviewAt;
      final DateTime? nb = b.nextReviewAt;
      if (na == null || nb == null) return 0;
      return na.compareTo(nb);
    });
    return list;
  }

  int dueCount({DateTime? now}) => due(now: now).length;

  /// 题库里出现过的科目（去重、按拼音/字典序）
  List<String> get subjects {
    final Set<String> set = <String>{};
    for (final MistakeItem e in _items) {
      final String s = e.subject.trim();
      if (s.isNotEmpty) set.add(s);
    }
    final List<String> list = set.toList()..sort();
    return list;
  }

  Map<String, int> subjectCounts() {
    final Map<String, int> map = <String, int>{};
    for (final MistakeItem e in _items) {
      final String s = e.subject.trim().isEmpty ? '未分科目' : e.subject.trim();
      map[s] = (map[s] ?? 0) + 1;
    }
    return map;
  }

  Map<MistakeCause, int> causeCounts() {
    final Map<MistakeCause, int> map = <MistakeCause, int>{};
    for (final MistakeItem e in _items) {
      map[e.cause] = (map[e.cause] ?? 0) + 1;
    }
    return map;
  }

  /// 反复错的题：按还错次数倒序，只取有错过的
  List<MistakeItem> topWrong({int limit = 10}) {
    final List<MistakeItem> list = _items.where((MistakeItem e) => e.wrongCount > 0).toList();
    list.sort((MistakeItem a, MistakeItem b) {
      final int byCount = b.wrongCount.compareTo(a.wrongCount);
      if (byCount != 0) return byCount;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    if (list.length > limit) return list.sublist(0, limit);
    return list;
  }

  /// 本周的重做情况：总次数、会了的次数
  ({int reviewed, int known}) weekReview({DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final DateTime start = MistakeEngine.weekStart(at);
    int reviewed = 0;
    int known = 0;
    for (final ReviewLog e in _logs) {
      if (e.at.isBefore(start)) continue;
      reviewed++;
      if (e.known) known++;
    }
    return (reviewed: reviewed, known: known);
  }

  MistakeItem? itemById(String id) {
    for (final MistakeItem e in _items) {
      if (e.id == id) return e;
    }
    return null;
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _items = <MistakeItem>[];
    _logs = <ReviewLog>[];
    _reminderOn = true;
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          final Object? list = decoded['items'];
          if (list is List) {
            _items = list.map(MistakeItem.fromJson).whereType<MistakeItem>().toList();
          }
          final Object? l = decoded['reviewLog'];
          if (l is List) {
            _logs = l.map(ReviewLog.fromJson).whereType<ReviewLog>().toList();
          }
          final Object? reminder = decoded['reminderOn'];
          if (reminder is bool) _reminderOn = reminder;
        }
      } catch (error) {
        debugPrint('错题本数据解析失败，按空数据处理：$error');
        _items = <MistakeItem>[];
        _logs = <ReviewLog>[];
      }
    }
    _trim(save: false);
    _loaded = true;
    notifyListeners();
  }

  /// 新建一道题：第一次复习排在三天后
  Future<MistakeItem> add({
    required String title,
    required String subject,
    required String chapter,
    required List<String> tags,
    required MistakeCause cause,
    required String question,
    required String promptImage,
    required String answerImage,
    required String answerText,
    required String note,
    DateTime? createdAt,
  }) async {
    final DateTime now = createdAt ?? DateTime.now();
    final String id = 'm${now.microsecondsSinceEpoch}${_seq++ % 1000}';
    final MistakeItem item = MistakeItem(
      id: id,
      title: title.trim(),
      subject: subject.trim(),
      chapter: chapter.trim(),
      tags: tags,
      cause: cause,
      question: question,
      promptImage: promptImage,
      answerImage: answerImage,
      answerText: answerText,
      note: note,
      createdAt: now,
      updatedAt: now,
      stage: ReviewStage.first,
      nextReviewAt: MistakeEngine.firstDue(now),
    );
    _items.add(item);
    _trim(save: false);
    await _save();
    return item;
  }

  /// 原地更新（保留 id / 创建时间 / 复习阶段）
  Future<void> update(MistakeItem item) async {
    final int index = _items.indexWhere((MistakeItem e) => e.id == item.id);
    final MistakeItem saved = item.copyWith(updatedAt: DateTime.now());
    if (index >= 0) {
      _items[index] = saved;
    } else {
      _items.add(saved);
    }
    await _save();
  }

  /// 重做一次：会了/还错都记一条日志，并重排下一次
  Future<MistakeItem?> review(String id, {required bool known, DateTime? now}) async {
    final DateTime at = now ?? DateTime.now();
    final int index = _items.indexWhere((MistakeItem e) => e.id == id);
    if (index < 0) return null;
    final MistakeItem next = MistakeEngine.afterReview(_items[index], known: known, now: at);
    _items[index] = next;
    _logs.add(ReviewLog(itemId: id, at: at, known: known));
    if (_logs.length > maxReviewLog) {
      _logs = _logs.sublist(_logs.length - maxReviewLog);
    }
    await _save();
    return next;
  }

  Future<MistakeItem?> reArm(String id, {DateTime? now}) async {
    final int index = _items.indexWhere((MistakeItem e) => e.id == id);
    if (index < 0) return null;
    final MistakeItem next = MistakeEngine.reArm(_items[index], now: now ?? DateTime.now());
    _items[index] = next;
    await _save();
    return next;
  }

  Future<void> delete(String id) async {
    _items.removeWhere((MistakeItem e) => e.id == id);
    await _save();
  }

  Future<void> setReminderOn(bool on) async {
    _reminderOn = on;
    await _save();
  }

  String backupJson() => jsonEncode(<String, Object?>{
    'v': 1,
    'savedAt': DateTime.now().toIso8601String(),
    'reminderOn': _reminderOn,
    'items': _items.map((MistakeItem e) => e.toJson()).toList(),
    'reviewLog': _logs.map((ReviewLog e) => e.toJson()).toList(),
  });

  /// 恢复：整体替换；不接受空 JSON / 非本模块结构
  Future<int> restoreFromJson(String raw) async {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Not a JSON object');
    final Object? list = decoded['items'];
    if (list is! List) throw const FormatException('The backup has no items field');
    final List<MistakeItem> next = list.map(MistakeItem.fromJson).whereType<MistakeItem>().toList();
    _items = next;
    final Object? l = decoded['reviewLog'];
    _logs = l is List ? l.map(ReviewLog.fromJson).whereType<ReviewLog>().toList() : <ReviewLog>[];
    final Object? reminder = decoded['reminderOn'];
    if (reminder is bool) _reminderOn = reminder;
    _trim(save: false);
    await _save();
    return _items.length;
  }

  /// 清空：设置保留
  Future<void> clear() async {
    _items = <MistakeItem>[];
    _logs = <ReviewLog>[];
    await _save();
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey,
      jsonEncode(<String, Object?>{
        'v': 1,
        'savedAt': DateTime.now().toIso8601String(),
        'reminderOn': _reminderOn,
        'items': _items.map((MistakeItem e) => e.toJson()).toList(),
        'reviewLog': _logs.map((ReviewLog e) => e.toJson()).toList(),
      }),
    );
    notifyListeners();
  }

  void _trim({bool save = true}) {
    if (_items.length <= maxItems) {
      if (save) unawaited(_save());
      return;
    }
    final List<MistakeItem> sorted = List<MistakeItem>.from(_items)
      ..sort((MistakeItem a, MistakeItem b) => a.createdAt.compareTo(b.createdAt));
    final int remove = _items.length - maxItems;
    final Set<String> dropIds = sorted.take(remove).map((MistakeItem e) => e.id).toSet();
    _items.removeWhere((MistakeItem e) => dropIds.contains(e.id));
    if (save) unawaited(_save());
  }
}
