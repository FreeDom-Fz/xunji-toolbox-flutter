import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_models.dart';

/// 正在跑的这一轮的落盘位置：单独一个键，不进 `focus_data_v1`
///
/// 理由：备份/恢复针对的是「已完成记录 + 设置」，进行中的一轮属于临时现场，
/// 恢复别人的备份不该把你手上正在跑的计时顶掉；反过来清空记录也不该丢掉计时。
class FocusRunStore {
  FocusRunStore._();

  static final FocusRunStore instance = FocusRunStore._();

  static const String storageKey = 'focus_run_v1';

  FocusRun? _current;
  FocusRun? get current => _current;

  bool _loaded = false;
  bool get loaded => _loaded;

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _current = null;
    if (raw != null && raw.isNotEmpty) {
      try {
        _current = FocusRun.fromJson(jsonDecode(raw));
      } catch (_) {
        _current = null;
      }
    }
    _loaded = true;
  }

  Future<void> save(FocusRun run) async {
    _current = run;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(run.toJson()));
  }

  Future<void> clear() async {
    _current = null;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
