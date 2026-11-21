import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../i18n/app_language.dart';
import '../engine/checkin_engine.dart';
import '../models/checkin_models.dart';

/// 备份口令/格式类的异常文案，随界面语言切换。
FormatException _fmt(String zh, String en) =>
    FormatException(LanguageStore.instance.isEnglish ? en : zh);

/// 打卡项的唯一存储入口。
///
/// 单键 JSON（`checkin_data_v1`），整体读、整体写。数据量是“打卡项数 + 天数”，
/// 一个人几十年也就几万条，整体读写的成本远低于维护增量索引。
class CheckInStore extends ChangeNotifier {
  CheckInStore._();

  static final CheckInStore instance = CheckInStore._();
  static const String storageKey = 'checkin_data_v1';

  final List<CheckInHabit> _habits = <CheckInHabit>[];
  bool _loaded = false;
  int _seq = 0;

  List<CheckInHabit> get habits => List<CheckInHabit>.unmodifiable(_habits);

  bool get loaded => _loaded;

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _habits
      ..clear()
      ..addAll(_decode(prefs.getString(storageKey), strict: false));
    _loaded = true;
    notifyListeners();
  }

  CheckInHabit? habitById(String id) {
    for (final CheckInHabit habit in _habits) {
      if (habit.id == id) return habit;
    }
    return null;
  }

  Future<CheckInHabit?> addHabit({required String name, required String icon}) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty || _habits.length >= CheckInEngine.maxHabits) return null;
    final String id = _newId();
    final CheckInHabit habit = CheckInHabit(
      id: id,
      name: trimmed,
      icon: icon,
      createdAt: DateTime.now(),
      days: const <String>{},
    );
    _habits.add(habit);
    await _save();
    notifyListeners();
    return habit;
  }

  Future<bool> updateHabit(String id, {required String name, required String icon}) async {
    final int index = _indexOf(id);
    if (index < 0) return false;
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    _habits[index] = _habits[index].copyWith(name: trimmed, icon: icon);
    await _save();
    notifyListeners();
    return true;
  }

  Future<bool> deleteHabit(String id) async {
    final int index = _indexOf(id);
    if (index < 0) return false;
    _habits.removeAt(index);
    await _save();
    notifyListeners();
    return true;
  }

  /// 切换某天的打卡状态，返回切换后的状态；打卡项不存在时返回 null。
  /// [now] 只给测试固定“今天”，页面不传。
  Future<bool?> toggleDay(String id, DateTime day, {DateTime? now}) async {
    final int index = _indexOf(id);
    if (index < 0) return null;
    final DateTime normalized = checkInDayOnly(day);
    final DateTime today = checkInDayOnly(now ?? DateTime.now());
    if (normalized.isAfter(today)) return _habits[index].checkedOn(normalized);

    final Set<String> days = <String>{..._habits[index].days};
    final String key = checkInDayKey(normalized);
    final bool checked = !days.remove(key);
    if (checked) days.add(key);
    _habits[index] = _habits[index].copyWith(days: _trimDays(days));
    await _save();
    notifyListeners();
    return checked;
  }

  String backupJson() {
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'v': 1,
      'habits': <Map<String, Object?>>[for (final CheckInHabit habit in _habits) habit.toJson()],
    });
  }

  Future<void> restoreFromJson(String raw) async {
    if (raw.trim().isEmpty) throw _fmt('备份里没有打卡数据', 'This backup has no check-in data');
    final List<CheckInHabit> parsed = _decode(raw, strict: true);
    _habits
      ..clear()
      ..addAll(parsed);
    await _save();
    notifyListeners();
  }

  String get summary => LanguageStore.instance.isEnglish
      ? '${_habits.length} ${_habits.length == 1 ? 'check-in item' : 'check-in items'}'
      : '${_habits.length} 个打卡项';

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, backupJson());
  }

  int _indexOf(String id) {
    for (int i = 0; i < _habits.length; i++) {
      if (_habits[i].id == id) return i;
    }
    return -1;
  }

  String _newId() {
    final int stamp = DateTime.now().microsecondsSinceEpoch;
    while (true) {
      final String id = 'h_${stamp}_${_seq++}';
      if (habitById(id) == null) return id;
    }
  }

  Set<String> _trimDays(Set<String> days) {
    if (days.length <= CheckInEngine.maxDaysPerHabit) return days;
    final List<String> sorted = days.toList()..sort();
    return <String>{...sorted.sublist(sorted.length - CheckInEngine.maxDaysPerHabit)};
  }

  List<CheckInHabit> _decode(String? raw, {required bool strict}) {
    if (raw == null || raw.trim().isEmpty) return <CheckInHabit>[];
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      if (strict) throw _fmt('打卡数据读不出来', 'Cannot read the check-in data');
      return <CheckInHabit>[];
    }
    if (decoded is! Map) {
      if (strict) throw _fmt('打卡数据不是一个对象', 'The check-in data is not an object');
      return <CheckInHabit>[];
    }
    final Object? rawHabits = decoded['habits'];
    if (rawHabits is! List) {
      if (strict) throw _fmt('打卡数据里没有 habits', 'The check-in data has no habits list');
      return <CheckInHabit>[];
    }
    final List<CheckInHabit> result = <CheckInHabit>[];
    final Set<String> ids = <String>{};
    for (final Object? item in rawHabits) {
      final CheckInHabit? habit = CheckInHabit.fromJson(item);
      if (habit == null || !ids.add(habit.id)) continue;
      result.add(habit);
      if (result.length >= CheckInEngine.maxHabits) break;
    }
    return result;
  }
}
