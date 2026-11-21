import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';

/// 倒计时数据仓：单键 JSON 落 shared_preferences，与记账同一套思路
///
/// - 只有一份数据，不分账本；上限 2000 条，超出按「最近创建」淘汰最旧的；
/// - 分类是全局主数据，默认 5 类，可改名换色，不删除（避免已有事件丢分类）；
/// - 「过期自动归档」只针对 **倒计时模式 + 不重复** 的条目：纪念日（正计时）
///   本来就是过去日期，不能按过期归档，否则刚建就被收走。
class CountdownStore extends ChangeNotifier {
  CountdownStore._();

  static final CountdownStore instance = CountdownStore._();

  static const String storageKey = 'countdown_data_v1';

  static const int maxEvents = 2000;

  bool _loaded = false;
  bool get loaded => _loaded;

  List<CountdownCategory> _categories = <CountdownCategory>[];
  List<CountdownEvent> _events = <CountdownEvent>[];

  List<CountdownCategory> get categories => List<CountdownCategory>.unmodifiable(_categories);

  /// 全部事件（含归档），按 sortIndex 升序
  List<CountdownEvent> get allEvents {
    final List<CountdownEvent> list = List<CountdownEvent>.from(_events);
    list.sort((CountdownEvent a, CountdownEvent b) => a.sortIndex.compareTo(b.sortIndex));
    return list;
  }

  /// 主列表（未归档）
  List<CountdownEvent> get activeEvents => allEvents.where((CountdownEvent e) => !e.archived).toList();

  List<CountdownEvent> get archivedEvents => allEvents.where((CountdownEvent e) => e.archived).toList();

  CountdownCategory categoryOf(String id) {
    for (final CountdownCategory c in _categories) {
      if (c.id == id) return c;
    }
    for (final CountdownCategory c in _categories) {
      if (c.id == 'life') return c;
    }
    return _categories.isEmpty
        ? const CountdownCategory(id: 'life', name: '生活', colorValue: 0xFF37B26C)
        : _categories.first;
  }

  CountdownEvent? eventById(String id) {
    for (final CountdownEvent e in _events) {
      if (e.id == id) return e;
    }
    return null;
  }

  static List<CountdownCategory> defaultCategories() => const <CountdownCategory>[
    CountdownCategory(id: 'birthday', name: '生日', colorValue: 0xFFE8618C),
    CountdownCategory(id: 'festival', name: '节日', colorValue: 0xFFE0A33E),
    CountdownCategory(id: 'work', name: '工作', colorValue: 0xFF4A7DFF),
    CountdownCategory(id: 'life', name: '生活', colorValue: 0xFF37B26C),
    CountdownCategory(id: 'study', name: '学习', colorValue: 0xFF8B5CF6),
  ];

  Future<void> load() async {
    if (_loaded) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    _categories = defaultCategories();
    _events = <CountdownEvent>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          final Object? cats = decoded['categories'];
          if (cats is List && cats.isNotEmpty) {
            final List<CountdownCategory> parsed = cats
                .map(CountdownCategory.fromJson)
                .whereType<CountdownCategory>()
                .toList();
            if (parsed.isNotEmpty) _categories = parsed;
          }
          final Object? items = decoded['events'];
          if (items is List) {
            _events = items.map(CountdownEvent.fromJson).whereType<CountdownEvent>().toList();
          }
        }
      } catch (error) {
        debugPrint('Failed to parse countdown data, treating as empty: $error');
        _events = <CountdownEvent>[];
      }
    }
    _autoArchive();
    _loaded = true;
    notifyListeners();
  }

  /// 过期且不重复的倒计时 → 归档
  ///
  /// 只收「建的时候日期还没到、后来自然过期」的条目；建的时候就选了个过去日期
  /// 的条目（数据上属于模式与日期打架）不归档，否则用户从归档里恢复一次就又被收走。
  void _autoArchive() {
    final DateTime now = DateTime.now();
    final DateTime today = CountdownEngine.dateOnly(now);
    bool changed = false;
    for (int i = 0; i < _events.length; i++) {
      final CountdownEvent e = _events[i];
      if (e.archived) continue;
      if (e.repeating) continue;
      if (e.mode != CountdownMode.countdown) continue;
      if (!CountdownEngine.dateOnly(e.target).isBefore(today)) continue;
      final DateTime? created = e.createdAt;
      if (created != null && created.isAfter(e.target)) continue;
      _events[i] = e.copyWith(archived: true);
      changed = true;
    }
    if (changed) unawaited(_save());
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = jsonEncode(<String, Object?>{
      'categories': _categories.map((CountdownCategory c) => c.toJson()).toList(),
      'events': _events.map((CountdownEvent e) => e.toJson()).toList(),
    });
    await prefs.setString(storageKey, raw);
  }

  /// 新建或更新；新建时排在最前
  Future<void> upsert(CountdownEvent event) async {
    final int index = _events.indexWhere((CountdownEvent e) => e.id == event.id);
    final int minOrder = _events.isEmpty
        ? 0
        : _events.map((CountdownEvent e) => e.sortIndex).reduce((int a, int b) => a < b ? a : b);
    final CountdownEvent saved = event.copyWith(sortIndex: index >= 0 ? _events[index].sortIndex : minOrder - 1);
    if (index >= 0) {
      _events[index] = saved;
    } else {
      _events.add(saved);
      _trim();
    }
    await _save();
    notifyListeners();
  }

  Future<void> remove(String id) async {
    _events.removeWhere((CountdownEvent e) => e.id == id);
    await _save();
    notifyListeners();
  }

  Future<void> setArchived(String id, bool archived) async {
    final int index = _events.indexWhere((CountdownEvent e) => e.id == id);
    if (index < 0) return;
    _events[index] = _events[index].copyWith(archived: archived);
    await _save();
    notifyListeners();
  }

  /// 手动排序：按传入 id 顺序重排 sortIndex
  Future<void> reorder(List<String> ids) async {
    for (int i = 0; i < ids.length; i++) {
      final int index = _events.indexWhere((CountdownEvent e) => e.id == ids[i]);
      if (index >= 0) _events[index] = _events[index].copyWith(sortIndex: i);
    }
    await _save();
    notifyListeners();
  }

  Future<void> renameCategory(String id, String name, {int? colorValue}) async {
    final int index = _categories.indexWhere((CountdownCategory c) => c.id == id);
    if (index < 0) return;
    _categories[index] = _categories[index].copyWith(name: name, colorValue: colorValue);
    await _save();
    notifyListeners();
  }

  void _trim() {
    if (_events.length <= maxEvents) return;
    final List<CountdownEvent> sorted = List<CountdownEvent>.from(_events)
      ..sort((CountdownEvent a, CountdownEvent b) {
        final DateTime at = a.createdAt ?? DateTime(1970);
        final DateTime bt = b.createdAt ?? DateTime(1970);
        return at.compareTo(bt);
      });
    final Set<String> drop = sorted.take(_events.length - maxEvents).map((CountdownEvent e) => e.id).toSet();
    _events.removeWhere((CountdownEvent e) => drop.contains(e.id));
  }

  /// 导出用的完整 JSON（与落盘格式一致）
  String buildBackupJson() => const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'version': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'categories': _categories.map((CountdownCategory c) => c.toJson()).toList(),
    'events': _events.map((CountdownEvent e) => e.toJson()).toList(),
  });

  /// 是否已经有数据（首页/小组件用）
  bool get hasAny => _events.isNotEmpty;

  /// 全量恢复后重新读盘
  Future<void> reload() async {
    resetForTest();
    await load();
  }

  /// 测试用：把单例退回未加载状态，避免用例之间互相污染
  @visibleForTesting
  void resetForTest() {
    _loaded = false;
    _events = <CountdownEvent>[];
    _categories = <CountdownCategory>[];
  }
}
