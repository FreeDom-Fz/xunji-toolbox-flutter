import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../mistake/services/mistake_native.dart';
import '../services/transfer_service.dart';
import 'backup_crypto.dart';
import 'backup_modules.dart';
import 'backup_snapshot.dart';
import 'backup_store.dart';

/// 备份的编排层：收集 → 压缩 → 加密 → 落盘 → 系统分享；
/// 以及反向的 读文件 → 解密 → 解压校验 → 写回。
///
/// 写回可以只选一部分范围：先按选中范围把图片落进当前目录，再只替换这些
/// 范围的 prefs 键。中途任何一步失败，选中的键会按恢复前抓到的原值回滚，
/// 未选中的键从头到尾不碰；已经写进去的图片只是多出来的文件，不会被引用。
class BackupService {
  BackupService._();

  static Future<BackupDraft> captureDraft({DateTime? now}) async {
    final String? notesDir = await TransferService.noteImagesDir();
    final String? mistakeDir = await MistakeNative.imagesDir();
    if (notesDir == null || notesDir.isEmpty) {
      throw BackupException('拿不到便签图片目录，暂时不能导出');
    }
    if (mistakeDir == null || mistakeDir.isEmpty) {
      throw BackupException('拿不到错题图片目录，暂时不能导出');
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return buildBackupDraft(noteImagesDir: notesDir, mistakeImagesDir: mistakeDir, preferences: prefs, now: now);
  }

  /// 生成加密备份并放到缓存目录；返回文件路径与体积。分享由页面决定。
  static Future<BackupExportResult> export({required String password, DateTime? now}) async {
    final BackupDraft draft = await captureDraft(now: now);
    final Uint8List zip = draft.toZipBytes();
    final Uint8List encrypted = BackupCrypto.encrypt(zip, password: password);
    final String? cache = await TransferService.cacheDir();
    if (cache == null || cache.isEmpty) {
      throw BackupException('拿不到缓存目录，备份没地方落');
    }
    final Directory dir = Directory('$cache${Platform.pathSeparator}exports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final File file = File('${dir.path}${Platform.pathSeparator}${backupFileName(now ?? draft.createdAt)}');
    await file.writeAsBytes(encrypted, flush: true);

    // 缓存文件只负责本次保存 / 分享；再留一份在本机备份目录，系统清缓存时不会丢。
    // 留档失败不阻断本次导出，页面会明确提示「本机留档没成功」。
    StoredBackup? stored;
    try {
      stored = await BackupStore.save(encrypted, createdAt: draft.createdAt, auto: false);
    } catch (_) {}

    return BackupExportResult(
      path: file.path,
      bytes: encrypted.length,
      imageCount: draft.imageCount,
      counts: draft.counts,
      createdAt: draft.createdAt,
      stored: stored,
    );
  }

  /// 覆盖恢复前，把当前九模块与图片打成一份自动快照，用本次恢复口令加密。
  /// 快照写成功后才允许继续恢复；失败会抛错，让页面中止覆盖。
  ///
  /// 这里不立即清理旧快照：如果用户正在从某份本机快照恢复，先清理可能把那个
  /// 源文件删掉。页面会在恢复完成、源文件已读进内存后再统一 prune。
  static Future<StoredBackup> snapshotBeforeRestore({required String password, DateTime? now}) async {
    final BackupDraft draft = await captureDraft(now: now);
    final Uint8List encrypted = BackupCrypto.encrypt(draft.toZipBytes(), password: password);
    return BackupStore.save(encrypted, createdAt: draft.createdAt, auto: true, pruneNow: false);
  }

  /// 读一个 .xbk 并解密解压；任何一步失败都不碰现有数据
  static Future<BackupSnapshot> open({required String path, required String password}) async {
    final File file = File(path);
    if (!await file.exists()) {
      throw BackupException('文件不见了，可能被移走了');
    }
    final Uint8List bytes = await file.readAsBytes();
    final Uint8List plain = BackupCrypto.decrypt(bytes, password: password);
    return BackupSnapshot.fromZipBytes(plain);
  }

  /// 把解密后的快照写回本机。
  ///
  /// [moduleIds] 为 null 时恢复全部范围（保持旧的全量恢复语义）；传入集合时
  /// 只写集合内模块的 prefs 键与图片。选中模块在备份里没有对应键时，会清空
  /// 本机这一块——这是「恢复这份备份里的该模块」的正常结果，不代表失败。
  static Future<BackupRestoreResult> restore(
    BackupSnapshot snapshot, {
    Set<String>? moduleIds,
    String? noteImagesDir,
    String? mistakeImagesDir,
    SharedPreferences? preferences,
  }) async {
    final Set<String> selected = moduleIds == null ? Set<String>.of(kAllBackupModuleIds) : Set<String>.of(moduleIds);
    if (selected.isEmpty) {
      throw BackupException('至少勾选一个要恢复的模块');
    }
    for (final String id in selected) {
      if (backupModuleById(id) == null) {
        throw BackupException('恢复范围里有不认识的模块：$id');
      }
    }

    final bool restoreNotes = kBackupModules.any(
      (BackupModule module) => selected.contains(module.id) && module.copyNoteImages,
    );
    final bool restoreMistakes = kBackupModules.any(
      (BackupModule module) => selected.contains(module.id) && module.copyMistakeImages,
    );
    final Set<String> keys = backupPrefKeysFor(selected);

    final SharedPreferences prefs = preferences ?? await SharedPreferences.getInstance();
    await prefs.reload();

    String? notesDir;
    String? mistakesDir;
    if (restoreNotes) {
      notesDir = noteImagesDir ?? await TransferService.noteImagesDir();
      if (notesDir == null || notesDir.isEmpty) {
        throw BackupException('拿不到便签图片目录，恢复中止');
      }
    }
    if (restoreMistakes) {
      mistakesDir = mistakeImagesDir ?? await MistakeNative.imagesDir();
      if (mistakesDir == null || mistakesDir.isEmpty) {
        throw BackupException('拿不到错题图片目录，恢复中止');
      }
    }

    final Map<String, Object?> rollback = <String, Object?>{for (final String key in keys) key: prefs.get(key)};

    try {
      if (restoreNotes) {
        final Directory notes = Directory(notesDir!);
        if (!await notes.exists()) await notes.create(recursive: true);
        for (final BackupArchiveImage image in snapshot.noteImages) {
          await File('${notes.path}${Platform.pathSeparator}${image.name}').writeAsBytes(image.bytes, flush: true);
        }
      }
      if (restoreMistakes) {
        final Directory mistakes = Directory(mistakesDir!);
        if (!await mistakes.exists()) await mistakes.create(recursive: true);
        for (final BackupArchiveImage image in snapshot.mistakeImages) {
          await File('${mistakes.path}${Platform.pathSeparator}${image.name}').writeAsBytes(image.bytes, flush: true);
        }
      }

      final Map<String, dynamic> restored = Map<String, dynamic>.from(snapshot.prefs);
      if (restoreNotes) {
        final Object? trees = restored['trees'];
        if (trees is Map && trees['v'] is String) {
          final String rewritten = _rewriteTreePaths(trees['v'] as String, notesDir!);
          restored['trees'] = <String, dynamic>{'t': 's', 'v': rewritten};
        }
      }

      await applyPrefs(prefs, restored, keys: keys);

      final Map<String, int> counts = <String, int>{
        for (final BackupModule module in kBackupModules)
          if (selected.contains(module.id) && module.countKey != null)
            module.countKey!: snapshot.moduleCounts[module.id] ?? snapshot.counts[module.countKey] ?? 0,
      };
      final int imageCount =
          (restoreNotes ? snapshot.noteImages.length : 0) + (restoreMistakes ? snapshot.mistakeImages.length : 0);

      return BackupRestoreResult(
        counts: counts,
        imageCount: imageCount,
        createdAt: snapshot.createdAt,
        modules: Set<String>.unmodifiable(selected),
      );
    } catch (error) {
      await applyPrefs(prefs, _encodeRollback(rollback), keys: keys);
      rethrow;
    }
  }

  /// 恢复完成后让各模块的单例重新读盘。页面调用，不放进服务层，
  /// 免得服务层被 store 的导入顺序绑死。
  ///
  /// [keys] 为 null 时处理全部备份键；选择性恢复只传入选中的键，未选中的键
  /// 连读都不读，避免把备份里缺失的键误删到本机。
  static Future<void> applyPrefs(SharedPreferences prefs, Map<String, dynamic> data, {Set<String>? keys}) async {
    for (final String key in keys ?? kBackupPrefKeys) {
      final Object? item = data[key];
      if (item is! Map) {
        await prefs.remove(key);
        continue;
      }
      final String type = (item['t'] as String?) ?? '';
      final Object? value = item['v'];
      if (type == 's' && value is String) {
        await prefs.setString(key, value);
      } else if (type == 'b' && value is bool) {
        await prefs.setBool(key, value);
      } else if (type == 'i' && value is int) {
        await prefs.setInt(key, value);
      } else if (type == 'd' && value is double) {
        await prefs.setDouble(key, value);
      } else if (type == 'sl' && value is List) {
        await prefs.setStringList(key, <String>[
          for (final Object? e in value)
            if (e is String) e,
        ]);
      }
    }
  }

  static Map<String, dynamic> _encodeRollback(Map<String, Object?> values) {
    final Map<String, dynamic> data = <String, dynamic>{};
    for (final MapEntry<String, Object?> entry in values.entries) {
      final Object? value = entry.value;
      if (value is String) {
        data[entry.key] = <String, dynamic>{'t': 's', 'v': value};
      } else if (value is bool) {
        data[entry.key] = <String, dynamic>{'t': 'b', 'v': value};
      } else if (value is int) {
        data[entry.key] = <String, dynamic>{'t': 'i', 'v': value};
      } else if (value is double) {
        data[entry.key] = <String, dynamic>{'t': 'd', 'v': value};
      } else if (value is List) {
        data[entry.key] = <String, dynamic>{
          't': 'sl',
          'v': <String>[
            for (final Object? e in value)
              if (e is String) e,
          ],
        };
      }
    }
    return data;
  }

  /// 便签正文里的图片存的是绝对路径，换机后目录前缀会变。
  /// 备份里的图片按文件名一一对应，恢复到当前 `note_images/` 后把 `p` 改过来。
  static String _rewriteTreePaths(String raw, String notesDir) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return raw;
      for (final Object? tree in decoded) {
        if (tree is Map) _rewriteNodeList(tree['nodes'], notesDir);
      }
      return jsonEncode(decoded);
    } catch (_) {
      return raw;
    }
  }

  static void _rewriteNodeList(Object? nodes, String notesDir) {
    if (nodes is! List) return;
    for (final Object? node in nodes) {
      if (node is! Map) continue;
      final Object? content = node['content'];
      if (content is String && content.startsWith('#xunji:doc:2:')) {
        final String prefix = '#xunji:doc:2:';
        try {
          final Object? doc = jsonDecode(content.substring(prefix.length));
          if (doc is Map) {
            final Object? blocks = doc['b'];
            if (blocks is List) {
              for (final Object? block in blocks) {
                if (block is Map && block['t'] == 'i') {
                  final String oldPath = (block['p'] as String?) ?? '';
                  if (oldPath.isEmpty) continue;
                  final String name = oldPath.split(RegExp(r'[\\/]')).last;
                  if (name.isEmpty) continue;
                  block['p'] = '$notesDir${Platform.pathSeparator}$name';
                }
              }
            }
            node['content'] = prefix + jsonEncode(doc);
          }
        } catch (_) {}
      }
      _rewriteNodeList(node['children'], notesDir);
    }
  }
}

String backupFileName(DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${BackupStore.manualPrefix}-${at.year}${two(at.month)}${two(at.day)}-'
      '${two(at.hour)}${two(at.minute)}${two(at.second)}.xbk';
}

class BackupExportResult {
  BackupExportResult({
    required this.path,
    required this.bytes,
    required this.imageCount,
    required this.counts,
    required this.createdAt,
    this.stored,
  });

  final String path;
  final int bytes;
  final int imageCount;
  final Map<String, int> counts;
  final DateTime createdAt;

  /// 已写进本机备份目录的那一份；留档失败时为 null。
  final StoredBackup? stored;
}

class BackupRestoreResult {
  BackupRestoreResult({required this.counts, required this.imageCount, required this.createdAt, required this.modules});

  final Map<String, int> counts;
  final int imageCount;
  final DateTime createdAt;

  /// 本次实际恢复的模块 id；全量恢复时是全部范围。
  final Set<String> modules;
}
