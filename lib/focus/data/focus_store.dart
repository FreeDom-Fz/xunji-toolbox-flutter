import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_models.dart';

/// 专注记录仓：单键 JSON，记录 + 设置；上限 5000 条
class FocusStore extends ChangeNotifier {
  FocusStore._();

  static final FocusStore instance = FocusStore._();

  static const String storageKey = 'focus_data_v1';
  static const int maxSessions = 5000;

  /// id 去重用的自增序号：同一微秒连续插入两条时，光靠时间戳会撞号
  static int _seq = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  List<FocusSession> _sessions = <FocusSession>[];
  FocusSettings _settings = const FocusSettings();

  FocusSettings get settings => _settings;

  /// 全部记录，按开始时间倒序（最近的在前）
  List<FocusSession> get sessions {
    final List<FocusSession> list = List<FocusSession>.from(_sessions);
    list.sort((FocusSession a, FocusSession b) => b.startedAt.compareTo(a.startedAt));
    return list;
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _sessions = <FocusSession>[];
    _settings = const FocusSettings();
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          final Object? items = decoded['sessions'];
          if (items is List) {
            _sessions = items.map(FocusSession.fromJson).whereType<FocusSession>().toList();
          }
          _settings = FocusSettings.fromJson(decoded['settings']);
        }
      } catch (error) {
        debugPrint('专注数据解析失败，按空数据处理：$error');
        _sessions = <FocusSession>[];
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<String> addSession({
    required DateTime startedAt,
    required int minutes,
    FocusSubject subject = FocusSubject.other,
    String note = '',
  }) async {
    final String id = 'f${DateTime.now().microsecondsSinceEpoch}${_seq++ % 1000}';
    _sessions.add(FocusSession(id: id, startedAt: startedAt, minutes: minutes, subject: subject, note: note));
    _trim();
    await _save();
    return id;
  }

  Future<void> deleteSession(String id) async {
    _sessions.removeWhere((FocusSession s) => s.id == id);
    await _save();
  }

  Future<void> updateSettings(FocusSettings settings) async {
    _settings = settings;
    await _save();
  }

  String backupJson() => jsonEncode(<String, Object?>{
    'v': 1,
    'sessions': _sessions.map((FocusSession s) => s.toJson()).toList(),
    'settings': _settings.toJson(),
  });

  Future<void> restoreFromJson(String raw) async {
    final Object? decoded = jsonDecode(raw);
    _sessions = <FocusSession>[];
    _settings = const FocusSettings();
    if (decoded is Map) {
      final Object? items = decoded['sessions'];
      if (items is List) {
        _sessions = items.map(FocusSession.fromJson).whereType<FocusSession>().toList();
      }
      _settings = FocusSettings.fromJson(decoded['settings']);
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
    if (_sessions.length <= maxSessions) return;
    _sessions.sort((FocusSession a, FocusSession b) => a.startedAt.compareTo(b.startedAt));
    _sessions = _sessions.sublist(_sessions.length - maxSessions);
  }
}
