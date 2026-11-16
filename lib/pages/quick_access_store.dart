import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'module_catalog.dart';

/// 首页快捷栏配置：哪些模块在外面、顺序、最多 6 个，以及哪些是固定项。
///
/// 只存 key 列表，不复制模块数据；实际入口仍由 [moduleByKey] 解析。
/// 固定项的含义是「留在快捷栏且不能被移除」，但仍可以拖动排序。
class QuickAccessStore extends ChangeNotifier {
  QuickAccessStore._();

  static final QuickAccessStore instance = QuickAccessStore._();

  static const String _keysPref = 'home_quick_keys_v1';
  static const String _pinnedPref = 'home_quick_pinned_v1';
  static const int maxKeys = 6;

  static const List<String> defaultKeys = <String>[
    'cognition',
    'ledger',
    'checkin',
    'focus',
    'memo',
  ];

  List<String> _keys = List<String>.of(defaultKeys);
  Set<String> _pinned = <String>{};
  bool _loaded = false;

  List<String> get keys => List<String>.unmodifiable(_keys);
  Set<String> get pinned => Set<String>.unmodifiable(_pinned);
  bool get loaded => _loaded;

  bool contains(String key) => _keys.contains(key);
  bool isPinned(String key) => _pinned.contains(key);
  bool get isFull => _keys.length >= maxKeys;

  Future<void> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? stored = prefs.getStringList(_keysPref);
    final List<String> clean = _clean(stored ?? defaultKeys);
    if (stored == null) {
      _keys = List<String>.of(defaultKeys);
    } else if (stored.isEmpty) {
      // 用户主动清空快捷栏时保留空状态，只留末尾的「更多」。
      _keys = <String>[];
    } else {
      _keys = clean.isEmpty ? List<String>.of(defaultKeys) : clean;
    }
    _pinned = (prefs.getStringList(_pinnedPref) ?? <String>[])
        .where(_keys.contains)
        .toSet();
    _loaded = true;
    notifyListeners();
  }

  Future<void> toggle(String key) async {
    if (moduleByKey(key) == null) return;
    if (_keys.contains(key)) {
      if (_pinned.contains(key)) return;
      _keys.remove(key);
    } else {
      if (_keys.length >= maxKeys) return;
      _keys.add(key);
    }
    notifyListeners();
    await _save();
  }

  Future<void> add(String key) async {
    if (_keys.contains(key) ||
        _keys.length >= maxKeys ||
        moduleByKey(key) == null) {
      return;
    }
    _keys.add(key);
    notifyListeners();
    await _save();
  }

  Future<void> remove(String key) async {
    if (!_keys.contains(key) || _pinned.contains(key)) return;
    _keys.remove(key);
    notifyListeners();
    await _save();
  }

  Future<void> togglePin(String key) async {
    if (!_keys.contains(key)) return;
    if (_pinned.contains(key)) {
      _pinned.remove(key);
    } else {
      _pinned.add(key);
    }
    notifyListeners();
    await _save();
  }

  /// ReorderableListView 的 old/new index 口径：新位置大于旧位置时要先减一。
  Future<void> reorder(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _keys.length) return;
    int target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, _keys.length - 1);
    if (target == oldIndex) return;
    final String key = _keys.removeAt(oldIndex);
    _keys.insert(target, key);
    notifyListeners();
    await _save();
  }

  /// `onReorderItem` 的 newIndex 已经是移除后的最终位置，不再减一。
  Future<void> reorderAdjusted(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _keys.length) return;
    final int target = newIndex.clamp(0, _keys.length - 1);
    if (target == oldIndex) return;
    final String key = _keys.removeAt(oldIndex);
    _keys.insert(target, key);
    notifyListeners();
    await _save();
  }

  Future<void> reset() async {
    _keys = List<String>.of(defaultKeys);
    _pinned = <String>{};
    notifyListeners();
    await _save();
  }

  List<String> _clean(List<String> raw) {
    final List<String> out = <String>[];
    for (final String key in raw) {
      if (moduleByKey(key) == null || out.contains(key)) continue;
      out.add(key);
      if (out.length >= maxKeys) break;
    }
    return out;
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keysPref, _keys);
    await prefs.setStringList(_pinnedPref, _pinned.toList());
  }
}
