import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fit_models.dart';

/// 体重与训练记录仓：单键 JSON，体重 + 训练各一份列表
///
/// 两个列表上限都是 5000 条，按日期淘汰最旧的；备份 JSON 整份带走。
class FitStore extends ChangeNotifier {
  FitStore._();

  static final FitStore instance = FitStore._();

  static const String storageKey = 'fit_data_v1';
  static const int maxRecords = 5000;

  /// id 去重用的自增序号：同一微秒连续插入两条时，光靠时间戳会撞号
  static int _seq = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  List<WeightRecord> _weights = <WeightRecord>[];
  List<WorkoutRecord> _workouts = <WorkoutRecord>[];
  FitSettings _settings = const FitSettings();

  FitSettings get settings => _settings;

  List<WeightRecord> get weights => List<WeightRecord>.from(_weights);

  List<WorkoutRecord> get workouts => List<WorkoutRecord>.from(_workouts);

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _weights = <WeightRecord>[];
    _workouts = <WorkoutRecord>[];
    _settings = const FitSettings();
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          final Object? w = decoded['weights'];
          if (w is List) _weights = w.map(WeightRecord.fromJson).whereType<WeightRecord>().toList();
          final Object? k = decoded['workouts'];
          if (k is List) {
            _workouts = k.map(WorkoutRecord.fromJson).whereType<WorkoutRecord>().toList();
          }
          _settings = FitSettings.fromJson(decoded['settings']);
        }
      } catch (error) {
        debugPrint('体重训练数据解析失败，按空数据处理：$error');
        _weights = <WeightRecord>[];
        _workouts = <WorkoutRecord>[];
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<String> addWeight({required DateTime day, required int tenthKg, String note = ''}) async {
    final String id = 'g${DateTime.now().microsecondsSinceEpoch}${_seq++ % 1000}';
    _weights.add(WeightRecord(id: id, day: DateTime(day.year, day.month, day.day), tenthKg: tenthKg, note: note));
    _trim();
    await _save();
    return id;
  }

  Future<void> deleteWeight(String id) async {
    _weights.removeWhere((WeightRecord w) => w.id == id);
    await _save();
  }

  Future<String> addWorkout({
    required DateTime day,
    required String name,
    int sets = 0,
    int reps = 0,
    int weightTenthKg = 0,
    int minutes = 0,
    String note = '',
  }) async {
    final String id = 't${DateTime.now().microsecondsSinceEpoch}${_seq++ % 1000}';
    _workouts.add(
      WorkoutRecord(
        id: id,
        day: DateTime(day.year, day.month, day.day),
        name: name,
        sets: sets,
        reps: reps,
        weightTenthKg: weightTenthKg,
        minutes: minutes,
        note: note,
      ),
    );
    _trim();
    await _save();
    return id;
  }

  Future<void> deleteWorkout(String id) async {
    _workouts.removeWhere((WorkoutRecord w) => w.id == id);
    await _save();
  }

  Future<void> updateSettings(FitSettings settings) async {
    _settings = settings;
    await _save();
  }

  String backupJson() => jsonEncode(<String, Object?>{
    'v': 1,
    'weights': _weights.map((WeightRecord w) => w.toJson()).toList(),
    'workouts': _workouts.map((WorkoutRecord w) => w.toJson()).toList(),
    'settings': _settings.toJson(),
  });

  Future<void> restoreFromJson(String raw) async {
    final Object? decoded = jsonDecode(raw);
    _weights = <WeightRecord>[];
    _workouts = <WorkoutRecord>[];
    _settings = const FitSettings();
    if (decoded is Map) {
      final Object? w = decoded['weights'];
      if (w is List) _weights = w.map(WeightRecord.fromJson).whereType<WeightRecord>().toList();
      final Object? k = decoded['workouts'];
      if (k is List) _workouts = k.map(WorkoutRecord.fromJson).whereType<WorkoutRecord>().toList();
      _settings = FitSettings.fromJson(decoded['settings']);
    }
    await _save();
  }

  Future<void> _save() async {
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, backupJson());
    notifyListeners();
  }

  void _trim() {
    if (_weights.length > maxRecords) {
      _weights.sort((WeightRecord a, WeightRecord b) => a.day.compareTo(b.day));
      _weights = _weights.sublist(_weights.length - maxRecords);
    }
    if (_workouts.length > maxRecords) {
      _workouts.sort((WorkoutRecord a, WorkoutRecord b) => a.day.compareTo(b.day));
      _workouts = _workouts.sublist(_workouts.length - maxRecords);
    }
  }
}
