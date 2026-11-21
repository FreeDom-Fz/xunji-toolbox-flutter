import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../i18n/app_language.dart';
import '../models/vault_models.dart';
import 'vault_crypto.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 低于这个迭代次数时派生开销很小，留在当前 isolate；正常入口 100000 次走后台。
const int _isolateThreshold = 5000;

/// 密码保险箱：一把主密码，逐条 AES-GCM。
///
/// 盘上只放 salt、迭代次数、校验块和密文；解锁密钥只存在内存里，
/// 退后台、手动上锁、离开页面都会清掉。主密码不落盘，也没有找回入口。
class VaultStore extends ChangeNotifier {
  VaultStore._();

  static final VaultStore instance = VaultStore._();

  static const String storageKey = 'vault_data_v1';
  static const int minPasswordLength = 8;

  static int _seq = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  bool _unlocked = false;
  bool get unlocked => _unlocked;

  String _salt = '';
  String _verifier = '';
  int _iterations = VaultCrypto.defaultIterations;
  List<VaultRecord> _records = <VaultRecord>[];
  List<VaultEntry> _entries = <VaultEntry>[];
  Uint8List? _key;
  int _corruptCount = 0;

  bool get initialized => _salt.isNotEmpty && _verifier.isNotEmpty;

  int get count => _records.length;

  int get corruptCount => _corruptCount;

  /// 解锁后的条目，按更新时间新→旧。
  List<VaultEntry> get entries {
    final List<VaultEntry> list = List<VaultEntry>.from(_entries);
    list.sort((VaultEntry a, VaultEntry b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  VaultEntry? entryById(String id) {
    for (final VaultEntry entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    _resetState();
    final String? raw = prefs.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _readJson(raw);
      } catch (error) {
        debugPrint('保险箱数据解析失败：$error');
        _resetState();
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// 首次设置主密码；成功后直接进入已解锁状态。
  /// [iterations] 仅供测试压低耗时，正常入口用默认值。
  Future<void> createVault(String password, {int iterations = VaultCrypto.defaultIterations}) async {
    if (password.length < minPasswordLength) {
      throw VaultException(_s('主密码至少 $minPasswordLength 位', 'Master password needs at least $minPasswordLength characters'));
    }
    if (initialized) {
      throw VaultException(_s('保险箱已经创建过了', 'The vault has already been set up'));
    }
    if (iterations < 1000 || iterations > 1000000) {
      throw VaultException(_s('迭代次数不合理', 'Unsupported iteration count'));
    }
    final String salt = VaultCrypto.newSalt();
    final Uint8List key = await _deriveKeyInBackground(password, salt, iterations);
    _iterations = iterations;
    _salt = salt;
    _verifier = VaultCrypto.makeVerifier(key);
    _key = key;
    _records = <VaultRecord>[];
    _entries = <VaultEntry>[];
    _unlocked = true;
    _corruptCount = 0;
    await _persist();
    notifyListeners();
  }

  /// 主密码不对抛 [VaultWrongPasswordException]；记录全坏抛 [VaultException]。
  Future<void> unlock(String password) async {
    if (!initialized) throw VaultException(_s('还没有设置主密码', 'No master password has been set yet'));
    final Map<String, Object?> request = <String, Object?>{
      'password': password,
      'salt': _salt,
      'iterations': _iterations,
      'verifier': _verifier,
      'records': <Map<String, Object?>>[
        for (final VaultRecord record in _records)
          <String, Object?>{
            'id': record.id,
            'title': record.title,
            'tags': record.tags,
            'updatedAt': record.updatedAt.millisecondsSinceEpoch,
            'payload': record.payload,
          },
      ],
    };
    final Map<String, Object?> result = await _unlockInBackground(request, _iterations);
    if (result['wrong'] == true) {
      throw const VaultWrongPasswordException();
    }
    final Uint8List key = result['key'] as Uint8List;
    final List<Object?> rows = result['entries'] as List<Object?>;
    final List<VaultEntry> decrypted = <VaultEntry>[
      for (final Object? raw in rows)
        VaultEntry(
          id: (raw as List<Object?>)[0] as String,
          title: raw[1] as String,
          username: raw[2] as String,
          password: raw[3] as String,
          notes: raw[4] as String,
          tags: (raw[5] as List<Object?>).cast<String>(),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(raw[6] as int),
        ),
    ];
    if (_records.isNotEmpty && decrypted.isEmpty) {
      throw VaultException(_s('保险箱里的记录都解不开，可能被改坏了', 'None of the records could be decrypted; they may have been corrupted'));
    }
    _key = key;
    _entries = decrypted;
    _corruptCount = result['corrupt'] as int? ?? 0;
    _unlocked = true;
    notifyListeners();
  }

  void lock({bool notify = true}) {
    if (!_unlocked && _key == null) return;
    _key = null;
    _entries = <VaultEntry>[];
    _corruptCount = 0;
    _unlocked = false;
    if (notify) notifyListeners();
  }

  Future<String> addEntry({
    required String title,
    String username = '',
    String password = '',
    String notes = '',
    List<String> tags = const <String>[],
  }) async {
    _requireKey();
    final DateTime now = DateTime.now();
    final String id = 'v${now.microsecondsSinceEpoch}${_seq++ % 1000}';
    final VaultEntry entry = VaultEntry(
      id: id,
      title: title,
      username: username,
      password: password,
      notes: notes,
      tags: _cleanTags(tags),
      updatedAt: now,
    );
    _records.insert(0, _toRecord(entry));
    _entries.add(entry);
    await _persist();
    notifyListeners();
    return id;
  }

  Future<void> updateEntry(VaultEntry entry) async {
    _requireKey();
    final VaultEntry updated = entry.copyWith(updatedAt: DateTime.now(), tags: _cleanTags(entry.tags));
    final int index = _records.indexWhere((VaultRecord e) => e.id == updated.id);
    if (index < 0) throw VaultException(_s('这条记录已经不在了', 'This entry no longer exists'));
    _records[index] = _toRecord(updated);
    final int entryIndex = _entries.indexWhere((VaultEntry e) => e.id == updated.id);
    if (entryIndex >= 0) {
      _entries[entryIndex] = updated;
    } else {
      _entries.add(updated);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> deleteEntry(String id) async {
    _requireKey();
    _records.removeWhere((VaultRecord e) => e.id == id);
    _entries.removeWhere((VaultEntry e) => e.id == id);
    await _persist();
    notifyListeners();
  }

  List<VaultEntry> search(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return entries;
    return <VaultEntry>[
      for (final VaultEntry entry in entries)
        if (entry.title.toLowerCase().contains(q) ||
            entry.username.toLowerCase().contains(q) ||
            entry.tags.any((String tag) => tag.toLowerCase().contains(q)))
          entry,
    ];
  }

  /// 备份里只带 salt / 迭代次数 / 校验块 / 密文，不带主密码。
  String backupJson() {
    return jsonEncode(<String, Object?>{
      'version': VaultCrypto.version,
      'salt': _salt,
      'iterations': _iterations,
      'verifier': _verifier,
      'items': <Map<String, Object?>>[
        for (final VaultRecord record in _records)
          <String, Object?>{
            'id': record.id,
            'title': record.title,
            'tags': record.tags,
            'updatedAt': record.updatedAt.millisecondsSinceEpoch,
            'payload': record.payload,
          },
      ],
    });
  }

  /// 从备份恢复；恢复后一律回到未解锁，继续用原来那条主密码。
  Future<void> restoreFromJson(String raw) async {
    _readJson(raw);
    try {
      await _persist();
    } catch (_) {
      _resetState();
      rethrow;
    }
    _loaded = true;
    notifyListeners();
  }

  void _requireKey() {
    if (!_unlocked || _key == null) {
      throw VaultException(_s('保险箱已上锁，先解锁', 'The vault is locked; unlock it first'));
    }
  }

  VaultRecord _toRecord(VaultEntry entry) {
    final Uint8List key = _key!;
    final String payload = VaultCrypto.encryptText(
      jsonEncode(<String, String>{'u': entry.username, 'p': entry.password, 'n': entry.notes}),
      key,
    );
    return VaultRecord(
      id: entry.id,
      title: entry.title,
      tags: _cleanTags(entry.tags),
      updatedAt: entry.updatedAt,
      payload: payload,
    );
  }

  List<String> _cleanTags(List<String> tags) {
    final List<String> result = <String>[];
    for (final String raw in tags) {
      final String tag = raw.trim();
      if (tag.isEmpty || result.contains(tag)) continue;
      result.add(tag);
    }
    return result;
  }

  Future<void> _persist() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, backupJson());
  }

  void _readJson(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) throw FormatException(_en ? 'Vault data is not an object' : '保险箱不是对象');
    final String salt = (decoded['salt'] as String?) ?? '';
    final String verifier = (decoded['verifier'] as String?) ?? '';
    final int iterations = (decoded['iterations'] as num?)?.toInt() ?? VaultCrypto.defaultIterations;
    if (salt.isEmpty || verifier.isEmpty) {
      throw FormatException(_en ? 'Vault is missing its master password data' : '保险箱缺主密码信息');
    }
    if (iterations < 1000 || iterations > 1000000) {
      throw FormatException(_en ? 'Unsupported iteration count' : '迭代次数不合理');
    }
    final List<VaultRecord> records = <VaultRecord>[];
    final Object? items = decoded['items'];
    if (items is List) {
      for (final Object? item in items) {
        if (item is! Map) continue;
        final String id = (item['id'] as String?) ?? '';
        final String title = (item['title'] as String?) ?? '';
        final String payload = (item['payload'] as String?) ?? '';
        if (id.isEmpty || payload.isEmpty) continue;
        records.add(
          VaultRecord(
            id: id,
            title: title,
            tags: <String>[
              for (final Object? tag in (item['tags'] as List? ?? const <Object?>[]))
                if (tag is String) tag,
            ],
            updatedAt: DateTime.fromMillisecondsSinceEpoch((item['updatedAt'] as num?)?.toInt() ?? 0),
            payload: payload,
          ),
        );
      }
    }
    _salt = salt;
    _verifier = verifier;
    _iterations = iterations;
    _records = records;
    _entries = <VaultEntry>[];
    _key = null;
    _unlocked = false;
    _corruptCount = 0;
  }

  void _resetState() {
    _salt = '';
    _verifier = '';
    _iterations = VaultCrypto.defaultIterations;
    _records = <VaultRecord>[];
    _entries = <VaultEntry>[];
    _key = null;
    _unlocked = false;
    _corruptCount = 0;
  }
}

Future<Uint8List> _deriveKeyInBackground(String password, String salt, int iterations) async {
  if (iterations <= _isolateThreshold) {
    return VaultCrypto.deriveKey(password, salt, iterations: iterations);
  }
  return Isolate.run(() => VaultCrypto.deriveKey(password, salt, iterations: iterations));
}

Future<Map<String, Object?>> _unlockInBackground(Map<String, Object?> request, int iterations) async {
  if (iterations <= _isolateThreshold) {
    return _unlockTask(request);
  }
  return Isolate.run(() => _unlockTask(request));
}

/// 在后台 isolate 里派生密钥并逐条解密，避免 PBKDF2 占住 UI 线程。
Map<String, Object?> _unlockTask(Map<String, Object?> request) {
  final String password = request['password'] as String;
  final String salt = request['salt'] as String;
  final int iterations = request['iterations'] as int;
  final String verifier = request['verifier'] as String;
  final Uint8List key = VaultCrypto.deriveKey(password, salt, iterations: iterations);
  if (!VaultCrypto.matchesVerifier(verifier, key)) {
    return <String, Object?>{'wrong': true};
  }
  final List<Object?> rows = <Object?>[];
  int corrupt = 0;
  for (final Object? raw in request['records'] as List<Object?>) {
    final Map<Object?, Object?> record = raw as Map<Object?, Object?>;
    try {
      final Object? decoded = jsonDecode(VaultCrypto.decryptText(record['payload'] as String, key));
      if (decoded is! Map) throw const FormatException('条目不是对象');
      rows.add(<Object?>[
        record['id'] as String,
        record['title'] as String,
        (decoded['u'] as String?) ?? '',
        (decoded['p'] as String?) ?? '',
        (decoded['n'] as String?) ?? '',
        record['tags'] as List<Object?>,
        record['updatedAt'] as int,
      ]);
    } catch (_) {
      corrupt++;
    }
  }
  return <String, Object?>{'wrong': false, 'key': key, 'entries': rows, 'corrupt': corrupt};
}

class VaultException implements Exception {
  const VaultException(this.message);

  final String message;

  @override
  String toString() => message;
}

class VaultWrongPasswordException extends VaultException {
  const VaultWrongPasswordException() : super('主密码不对');

  @override
  String toString() => _en ? 'Wrong master password' : message;
}
