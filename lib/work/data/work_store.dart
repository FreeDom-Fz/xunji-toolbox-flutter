import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/work_engine.dart';
import '../models/work_models.dart';

/// 工时数据仓：单键 JSON，班次 + 设置
///
/// 与倒计时 / 记账同一套：ChangeNotifier + shared_preferences 单键、
/// 上限 5000 条班次（按日期淘汰最旧的），备份 JSON 可整份导出与恢复。
class WorkStore extends ChangeNotifier {
  WorkStore._();

  static final WorkStore instance = WorkStore._();

  static const String storageKey = 'work_data_v1';
  static const int maxShifts = 5000;

  /// id 去重用的自增序号：同一微秒连续插入两条时，光靠时间戳会撞号
  static int _seq = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  List<WorkShift> _shifts = <WorkShift>[];
  WorkSettings _settings = const WorkSettings();

  WorkSettings get settings => _settings;

  /// 全部班次，按日期升序
  List<WorkShift> get shifts {
    final List<WorkShift> list = List<WorkShift>.from(_shifts);
    list.sort((WorkShift a, WorkShift b) {
      final int d = a.day.compareTo(b.day);
      return d != 0 ? d : (a.startMinute ?? 24 * 60).compareTo(b.startMinute ?? 24 * 60);
    });
    return list;
  }

  List<WorkShift> shiftsOfMonth(DateTime month) => WorkEngine.ofMonth(_shifts, month);

  WorkMonthSummary summaryOf(DateTime month) => WorkEngine.summarize(_shifts, month);

  WorkShift? shiftById(String id) {
    for (final WorkShift s in _shifts) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _shifts = <WorkShift>[];
    _settings = const WorkSettings();
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          _settings = WorkSettings.fromJson(decoded['settings']);
          final Object? items = decoded['shifts'];
          if (items is List) {
            _shifts = _parseShifts(items, _settings);
          }
        }
      } catch (error) {
        debugPrint('工时数据解析失败，按空数据处理：$error');
        _shifts = <WorkShift>[];
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<String> addShift({
    required DateTime day,
    required int normalMinutes,
    int overtimeMinutes = 0,
    int? normalHourlyCents,
    int? overtimeHourlyCents,
    String note = '',
  }) async {
    final String id = 'w${DateTime.now().microsecondsSinceEpoch}${_seq++ % 1000}';
    _shifts.add(
      WorkShift(
        id: id,
        day: DateTime(day.year, day.month, day.day),
        normalMinutes: normalMinutes,
        overtimeMinutes: overtimeMinutes,
        normalHourlyCents: normalHourlyCents ?? _settings.normalHourlyCents,
        overtimeHourlyCents: overtimeHourlyCents ?? _settings.overtimeHourlyCents,
        note: note,
      ),
    );
    _trim();
    await _save();
    return id;
  }

  Future<void> updateShift(WorkShift shift) async {
    for (int i = 0; i < _shifts.length; i++) {
      if (_shifts[i].id == shift.id) {
        _shifts[i] = shift;
        await _save();
        return;
      }
    }
  }

  Future<void> deleteShift(String id) async {
    _shifts.removeWhere((WorkShift s) => s.id == id);
    await _save();
  }

  Future<void> clearMonth(DateTime month) async {
    _shifts.removeWhere((WorkShift s) => WorkEngine.inMonth(s, month));
    await _save();
  }

  Future<void> updateSettings(WorkSettings settings) async {
    _settings = settings;
    await _save();
  }

  /// 导出 JSON（备份菜单 / 复制到剪贴板用）
  String backupJson() => jsonEncode(<String, Object?>{
    'v': 1,
    'shifts': _shifts.map((WorkShift s) => s.toJson()).toList(),
    'settings': _settings.toJson(),
  });

  Future<void> restoreFromJson(String raw) async {
    final Object? decoded = jsonDecode(raw);
    _applyJson(decoded);
    await _save();
  }

  void _applyJson(Object? decoded) {
    _shifts = <WorkShift>[];
    _settings = const WorkSettings();
    if (decoded is Map) {
      _settings = WorkSettings.fromJson(decoded['settings']);
      final Object? items = decoded['shifts'];
      if (items is List) {
        _shifts = _parseShifts(items, _settings);
      }
    }
  }

  List<WorkShift> _parseShifts(List<dynamic> items, WorkSettings settings) {
    return items
        .map(
          (Object? raw) => WorkShift.fromJson(
            raw,
            defaultNormalHourlyCents: settings.normalHourlyCents,
            defaultOvertimeHourlyCents: settings.overtimeHourlyCents,
          ),
        )
        .whereType<WorkShift>()
        .toList();
  }

  Future<void> _save() async {
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, backupJson());
    notifyListeners();
  }

  void _trim() {
    if (_shifts.length <= maxShifts) return;
    _shifts.sort((WorkShift a, WorkShift b) => a.day.compareTo(b.day));
    _shifts = _shifts.sublist(_shifts.length - maxShifts);
  }
}
