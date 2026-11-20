import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../i18n/app_language.dart';
import '../models/memo_models.dart';
import 'memo_crypto.dart';

/// 便签数据仓：一份加密 JSON 落 SharedPreferences
///
/// - 三类记录同仓：随手记 / 待办 / 日记，一条记录只有一个 [MemoKind]；
/// - 删除是「进回收站」而不是真删：`deletedAt` 记时间，30 天后加载时清掉；
/// - 上限 3000 条，超出按创建时间淘汰最旧的（与倒计时同一套兜底思路）；
/// - 排序口径在 [MemoSort] 里：列表默认按修改时间倒序，也可以切到创建时间。
class MemoStore extends ChangeNotifier {
  MemoStore._();

  static final MemoStore instance = MemoStore._();

  /// 密文包（含 iv 与 data）
  static const String storageKey = 'memo_enc_v1';

  /// AES-256 密钥（base64，32 字节）
  static const String keyStorageKey = 'memo_key_v1';

  static const int maxItems = 3000;
  static const int trashKeepDays = 30;

  bool _loaded = false;
  bool get loaded => _loaded;

  /// 解密失败时置位：数据仍在盘上，等用户下次写入时才覆盖，避免一进来就把
  /// 解不开的旧数据冲掉
  bool _decryptFailed = false;
  bool get decryptFailed => _decryptFailed;

  List<MemoItem> _items = <MemoItem>[];

  /// 全部记录（含回收站），按创建时间升序
  List<MemoItem> get allItems {
    final List<MemoItem> list = List<MemoItem>.from(_items);
    list.sort((MemoItem a, MemoItem b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// 未删除的记录，按修改时间倒序（列表默认口径）
  List<MemoItem> get activeItems {
    final List<MemoItem> list = _items
        .where((MemoItem e) => !e.deleted)
        .toList();
    list.sort((MemoItem a, MemoItem b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<MemoItem> get trashedItems {
    final List<MemoItem> list = _items
        .where((MemoItem e) => e.deleted)
        .toList();
    list.sort(
      (MemoItem a, MemoItem b) =>
          (b.deletedAt ?? b.updatedAt).compareTo(a.deletedAt ?? a.updatedAt),
    );
    return list;
  }

  /// 待办：先按手动顺序，已完成的沉到最后（同状态内仍按手动顺序）
  List<MemoItem> get todos {
    final List<MemoItem> list = _items
        .where((MemoItem e) => !e.deleted && e.kind == MemoKind.todo)
        .toList();
    list.sort((MemoItem a, MemoItem b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      if (a.sortIndex != b.sortIndex) return a.sortIndex.compareTo(b.sortIndex);
      return a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  MemoItem? itemById(String id) {
    for (final MemoItem e in _items) {
      if (e.id == id) return e;
    }
    return null;
  }

  bool get hasAny => _items.any((MemoItem e) => !e.deleted);

  /// 今天是否有记录（桌面小组件/首页用不到也不报错）
  int get activeCount => _items.where((MemoItem e) => !e.deleted).length;

  Future<void> load() async {
    if (_loaded) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? key = prefs.getString(keyStorageKey);
    if (key == null || key.isEmpty) {
      key = MemoCrypto.newKeyBase64();
      await prefs.setString(keyStorageKey, key);
    }
    final String? raw = prefs.getString(storageKey);
    _items = <MemoItem>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final String plain = MemoCrypto.decrypt(raw, key);
        final Object? decoded = jsonDecode(plain);
        if (decoded is Map) {
          final Object? list = decoded['items'];
          if (list is List) {
            _items = list.map(MemoItem.fromJson).whereType<MemoItem>().toList();
          }
        }
      } catch (error) {
        debugPrint('便签数据解密失败，按空数据进入（原始密文保留）：$error');
        _decryptFailed = true;
      }
    }
    _purgeOldTrash(save: false);
    _trim(save: false);
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String key =
        prefs.getString(keyStorageKey) ?? MemoCrypto.newKeyBase64();
    await prefs.setString(keyStorageKey, key);
    final String plain = jsonEncode(<String, Object?>{
      'version': 1,
      'savedAt': DateTime.now().toIso8601String(),
      'items': _items.map((MemoItem e) => e.toJson()).toList(),
    });
    final String payload = MemoCrypto.encrypt(plain, key);
    await prefs.setString(storageKey, payload);
    _decryptFailed = false;
  }

  /// 新建或原地更新；新建待办排在最前（sortIndex 取当前最小值 - 1）
  Future<void> upsert(MemoItem item, {bool touch = true}) async {
    final int index = _items.indexWhere((MemoItem e) => e.id == item.id);
    final int minOrder = _items.isEmpty
        ? 0
        : _items
              .map((MemoItem e) => e.sortIndex)
              .reduce((int a, int b) => a < b ? a : b);
    final MemoItem saved = item.copyWith(
      updatedAt: touch ? DateTime.now() : item.updatedAt,
      sortIndex: index >= 0 || item.kind != MemoKind.todo
          ? item.sortIndex
          : minOrder - 1,
    );
    if (index >= 0) {
      _items[index] = saved;
    } else {
      _items.add(saved);
      _trim();
    }
    await _save();
    notifyListeners();
  }

  /// 勾选 / 取消勾选待办；完成时打上完成时间戳，取消时清掉
  Future<void> toggleDone(String id) async {
    final int index = _items.indexWhere((MemoItem e) => e.id == id);
    if (index < 0) return;
    final MemoItem e = _items[index];
    final bool next = !e.done;
    _items[index] = e.copyWith(
      done: next,
      doneAt: next ? DateTime.now() : null,
      clearDoneAt: !next,
      updatedAt: DateTime.now(),
    );
    await _save();
    notifyListeners();
  }

  /// 批量勾选 / 取消勾选：一次写盘，多选里一次标完不用逐条重写
  Future<void> setDoneMany(Iterable<String> ids, bool done) async {
    final Set<String> targets = ids.toSet();
    if (targets.isEmpty) return;
    final DateTime now = DateTime.now();
    int changed = 0;
    for (int i = 0; i < _items.length; i++) {
      final MemoItem e = _items[i];
      if (e.kind != MemoKind.todo ||
          !targets.contains(e.id) ||
          e.done == done ||
          e.deleted) {
        continue;
      }
      _items[i] = e.copyWith(
        done: done,
        doneAt: done ? now : null,
        clearDoneAt: !done,
        updatedAt: now,
      );
      changed++;
    }
    if (changed == 0) return;
    await _save();
    notifyListeners();
  }

  /// 手动排序：按传入 id 顺序重排 sortIndex（只用于待办）
  Future<void> reorderTodos(List<String> ids) async {
    for (int i = 0; i < ids.length; i++) {
      final int index = _items.indexWhere((MemoItem e) => e.id == ids[i]);
      if (index >= 0) _items[index] = _items[index].copyWith(sortIndex: i);
    }
    await _save();
    notifyListeners();
  }

  /// 一键清空已完成
  Future<void> clearDoneTodos() async {
    _items.removeWhere(
      (MemoItem e) => !e.deleted && e.kind == MemoKind.todo && e.done,
    );
    await _save();
    notifyListeners();
  }

  /// 删除 → 进回收站
  Future<void> moveToTrash(String id) async {
    final int index = _items.indexWhere((MemoItem e) => e.id == id);
    if (index < 0) return;
    _items[index] = _items[index].copyWith(
      deletedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _save();
    notifyListeners();
  }

  /// 批量删除 → 全部进回收站。一次写盘、一次通知，不会出现中途半删的状态。
  Future<void> moveManyToTrash(Iterable<String> ids) async {
    final Set<String> targets = ids.toSet();
    if (targets.isEmpty) return;
    final DateTime now = DateTime.now();
    int changed = 0;
    for (int i = 0; i < _items.length; i++) {
      final MemoItem e = _items[i];
      if (e.deleted || !targets.contains(e.id)) continue;
      _items[i] = e.copyWith(deletedAt: now, updatedAt: now);
      changed++;
    }
    if (changed == 0) return;
    await _save();
    notifyListeners();
  }

  /// 回收站恢复
  Future<void> restore(String id) async {
    final int index = _items.indexWhere((MemoItem e) => e.id == id);
    if (index < 0) return;
    _items[index] = _items[index].copyWith(
      clearDeletedAt: true,
      updatedAt: DateTime.now(),
    );
    await _save();
    notifyListeners();
  }

  /// 回收站里彻底删除
  Future<void> purge(String id) async {
    _items.removeWhere((MemoItem e) => e.id == id);
    await _save();
    notifyListeners();
  }

  /// 回收站批量彻底删除
  Future<void> purgeMany(Iterable<String> ids) async {
    final Set<String> targets = ids.toSet();
    if (targets.isEmpty) return;
    final int before = _items.length;
    _items.removeWhere((MemoItem e) => e.deleted && targets.contains(e.id));
    if (_items.length == before) return;
    await _save();
    notifyListeners();
  }

  /// 回收站批量恢复
  Future<void> restoreMany(Iterable<String> ids) async {
    final Set<String> targets = ids.toSet();
    if (targets.isEmpty) return;
    final DateTime now = DateTime.now();
    int changed = 0;
    for (int i = 0; i < _items.length; i++) {
      final MemoItem e = _items[i];
      if (e.deletedAt == null || !targets.contains(e.id)) continue;
      _items[i] = e.copyWith(clearDeletedAt: true, updatedAt: now);
      changed++;
    }
    if (changed == 0) return;
    await _save();
    notifyListeners();
  }

  Future<void> emptyTrash() async {
    _items.removeWhere((MemoItem e) => e.deleted);
    await _save();
    notifyListeners();
  }

  /// 超过 30 天的回收站记录清掉
  void _purgeOldTrash({bool save = true}) {
    final DateTime limit = DateTime.now().subtract(
      const Duration(days: trashKeepDays),
    );
    final int before = _items.length;
    _items.removeWhere((MemoItem e) {
      final DateTime? at = e.deletedAt;
      return at != null && at.isBefore(limit);
    });
    if (save && _items.length != before) unawaited(_save());
  }

  void _trim({bool save = true}) {
    if (_items.length <= maxItems) return;
    final List<MemoItem> sorted = List<MemoItem>.from(_items)
      ..sort((MemoItem a, MemoItem b) => a.createdAt.compareTo(b.createdAt));
    final Set<String> drop = sorted
        .take(_items.length - maxItems)
        .map((MemoItem e) => e.id)
        .toSet();
    _items.removeWhere((MemoItem e) => drop.contains(e.id));
    if (save) unawaited(_save());
  }

  /// 导出用的完整 JSON（明文，与落盘结构一致）
  String buildBackupJson() =>
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'items': allItems.map((MemoItem e) => e.toJson()).toList(),
      });

  /// 全量恢复后重新读盘：先把内存态清空，再按新 prefs 加载
  Future<void> reload() async {
    _loaded = false;
    _decryptFailed = false;
    _items = <MemoItem>[];
    await load();
  }

  /// 测试用：退回未加载状态，避免用例之间互相污染
  @visibleForTesting
  void resetForTest() {
    _loaded = false;
    _decryptFailed = false;
    _items = <MemoItem>[];
  }
}

/// 列表排序口径
enum MemoSort { updated, created }

extension MemoSortX on MemoSort {
  String get label {
    final bool en = LanguageStore.instance.isEnglish;
    switch (this) {
      case MemoSort.updated:
        return en ? 'Last edited' : '最近修改';
      case MemoSort.created:
        return en ? 'Created' : '创建时间';
    }
  }
}
