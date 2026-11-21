import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_language.dart';
import '../mistake/services/mistake_native.dart';
import '../services/transfer_service.dart';
import 'backup_crypto.dart';
import 'backup_modules.dart';
import 'backup_snapshot.dart';
import 'backup_store.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 备份处理中可观测的阶段。
///
/// [stage] 是跨 isolate 传回的稳定字符串，页面负责翻成中文；[done] / [total]
/// 只在能给出明确进度时出现（目前是恢复图片的张数）。
class BackupProgress {
  const BackupProgress(this.stage, {this.done, this.total});

  final String stage;
  final int? done;
  final int? total;
}

typedef BackupProgressListener = void Function(BackupProgress progress);

/// 备份的编排层：收集 → 压缩 → 加密 → 落盘 → 系统分享；
/// 以及反向的 读文件 → 解密 → 解压校验 → 写回。
///
/// 写回可以只选一部分范围：先按选中范围把图片落进当前目录，再只替换这些
/// 范围的 prefs 键。中途任何一步失败，选中的键会按恢复前抓到的原值回滚，
/// 未选中的键从头到尾不碰；已经写进去的图片只是多出来的文件，不会被引用。
class BackupService {
  BackupService._();

  static Future<BackupDraft> captureDraft({DateTime? now}) async {
    final Map<String, Object?> inputs = await _captureInputs(now: now);
    return buildBackupDraftFromValues(
      noteImagesDir: inputs['noteImagesDir'] as String,
      mistakeImagesDir: inputs['mistakeImagesDir'] as String,
      values: Map<String, Object?>.from(inputs['prefs'] as Map),
      now: DateTime.parse(inputs['createdAt'] as String),
    );
  }

  /// 取出导出所需的目录与 prefs 原始值，不在这里做图片读取、压缩或加密。
  static Future<Map<String, Object?>> _captureInputs({DateTime? now}) async {
    final String? notesDir = await TransferService.noteImagesDir();
    final String? mistakeDir = await MistakeNative.imagesDir();
    if (notesDir == null || notesDir.isEmpty) {
      throw BackupException(_s('拿不到便签图片目录，暂时不能导出', 'The note image folder is unavailable, so the export cannot run yet'));
    }
    if (mistakeDir == null || mistakeDir.isEmpty) {
      throw BackupException(_s('拿不到错题图片目录，暂时不能导出', 'The mistake image folder is unavailable, so the export cannot run yet'));
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final Map<String, Object?> values = <String, Object?>{};
    for (final String key in kBackupPrefKeys) {
      final Object? value = prefs.get(key);
      if (value != null) values[key] = value;
    }
    return <String, Object?>{
      'noteImagesDir': notesDir,
      'mistakeImagesDir': mistakeDir,
      'prefs': values,
      'createdAt': (now ?? DateTime.now()).toIso8601String(),
    };
  }

  /// 生成加密备份并放到缓存目录；返回文件路径与体积。分享由页面决定。
  ///
  /// 图片读取、JSON 计数、zip、PBKDF2 与 AES-GCM 全部在后台 isolate 执行，
  /// UI isolate 只负责最后写文件与更新页面，避免大备份把界面冻住。
  static Future<BackupExportResult> export({
    required String password,
    DateTime? now,
    BackupProgressListener? onProgress,
  }) async {
    final Map<String, Object?> inputs = await _captureInputs(now: now);
    onProgress?.call(const BackupProgress('reading'));
    final Map<String, Object?> packed = await _runPacking(inputs, password, onProgress);
    _throwIfPackedError(packed);

    final Uint8List encrypted = packed['bytes'] as Uint8List;
    final DateTime createdAt = DateTime.parse(packed['createdAt'] as String);
    final String? cache = await TransferService.cacheDir();
    if (cache == null || cache.isEmpty) {
      throw BackupException(_s('拿不到缓存目录，备份没地方落', 'The cache folder is unavailable, so there is nowhere to write the backup'));
    }
    final Directory dir = Directory('$cache${Platform.pathSeparator}exports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final File file = File('${dir.path}${Platform.pathSeparator}${backupFileName(createdAt)}');
    onProgress?.call(const BackupProgress('writing'));
    await file.writeAsBytes(encrypted, flush: true);

    // 缓存文件只负责本次保存 / 分享；再留一份在本机备份目录，系统清缓存时不会丢。
    // 留档失败不阻断本次导出，页面会明确提示「本机留档没成功」。
    StoredBackup? stored;
    onProgress?.call(const BackupProgress('storing'));
    try {
      stored = await BackupStore.save(encrypted, createdAt: createdAt, auto: false);
    } catch (_) {}
    onProgress?.call(const BackupProgress('done'));

    return BackupExportResult(
      path: file.path,
      bytes: encrypted.length,
      imageCount: (packed['imageCount'] as num?)?.toInt() ?? 0,
      counts: _readIntMap(packed['counts']),
      createdAt: createdAt,
      stored: stored,
    );
  }

  /// 覆盖恢复前，把当前全部模块与图片打成一份自动快照，用本次恢复口令加密。
  /// 快照写成功后才允许继续恢复；失败会抛错，让页面中止覆盖。
  ///
  /// 这里不立即清理旧快照：如果用户正在从某份本机快照恢复，先清理可能把那个
  /// 源文件删掉。页面会在恢复完成、源文件已读进内存后再统一 prune。
  static Future<StoredBackup> snapshotBeforeRestore({
    required String password,
    DateTime? now,
    BackupProgressListener? onProgress,
  }) async {
    final Map<String, Object?> inputs = await _captureInputs(now: now);
    onProgress?.call(const BackupProgress('reading'));
    final Map<String, Object?> packed = await _runPacking(inputs, password, onProgress);
    _throwIfPackedError(packed);
    final Uint8List encrypted = packed['bytes'] as Uint8List;
    final DateTime createdAt = DateTime.parse(packed['createdAt'] as String);
    onProgress?.call(const BackupProgress('storing'));
    final StoredBackup saved = await BackupStore.save(encrypted, createdAt: createdAt, auto: true, pruneNow: false);
    onProgress?.call(const BackupProgress('done'));
    return saved;
  }

  /// 读一个 .xbk 并解密解压；任何一步失败都不碰现有数据。
  /// 解密、解压与 manifest 迁移都在后台 isolate 执行。
  static Future<BackupSnapshot> open({
    required String path,
    required String password,
    BackupProgressListener? onProgress,
  }) async {
    final File file = File(path);
    if (!await file.exists()) {
      throw BackupException(_s('文件不见了，可能被移走了', 'The file is gone; it may have been moved'));
    }
    final Uint8List bytes = await file.readAsBytes();
    final Map<String, Object?> decoded = await _runWithProgress(_makeOpenJob(bytes, password), onProgress);
    _throwIfPackedError(decoded);
    onProgress?.call(const BackupProgress('done'));
    return _snapshotFromPacked(decoded);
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
    BackupProgressListener? onProgress,
  }) async {
    final Set<String> selected = moduleIds == null ? Set<String>.of(kAllBackupModuleIds) : Set<String>.of(moduleIds);
    if (selected.isEmpty) {
      throw BackupException(_s('至少勾选一个要恢复的模块', 'Tick at least one module to restore'));
    }
    for (final String id in selected) {
      if (backupModuleById(id) == null) {
        throw BackupException(_s('恢复范围里有不认识的模块：$id', 'Unknown module in the restore scope: $id'));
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
        throw BackupException(_s('拿不到便签图片目录，恢复中止', 'The note image folder is unavailable; the restore was stopped'));
      }
    }
    if (restoreMistakes) {
      mistakesDir = mistakeImagesDir ?? await MistakeNative.imagesDir();
      if (mistakesDir == null || mistakesDir.isEmpty) {
        throw BackupException(_s('拿不到错题图片目录，恢复中止', 'The mistake image folder is unavailable; the restore was stopped'));
      }
    }

    final Map<String, Object?> rollback = <String, Object?>{for (final String key in keys) key: prefs.get(key)};

    final int totalImages =
        (restoreNotes ? snapshot.noteImages.length : 0) + (restoreMistakes ? snapshot.mistakeImages.length : 0);
    int writtenImages = 0;
    onProgress?.call(BackupProgress('restoringImages', done: 0, total: totalImages));

    try {
      if (restoreNotes) {
        final Directory notes = Directory(notesDir!);
        if (!await notes.exists()) await notes.create(recursive: true);
        for (final BackupArchiveImage image in snapshot.noteImages) {
          await File('${notes.path}${Platform.pathSeparator}${image.name}').writeAsBytes(image.bytes);
          writtenImages++;
          if (writtenImages % 25 == 0 || writtenImages == totalImages) {
            onProgress?.call(BackupProgress('restoringImages', done: writtenImages, total: totalImages));
          }
        }
      }
      if (restoreMistakes) {
        final Directory mistakes = Directory(mistakesDir!);
        if (!await mistakes.exists()) await mistakes.create(recursive: true);
        for (final BackupArchiveImage image in snapshot.mistakeImages) {
          await File('${mistakes.path}${Platform.pathSeparator}${image.name}').writeAsBytes(image.bytes);
          writtenImages++;
          if (writtenImages % 25 == 0 || writtenImages == totalImages) {
            onProgress?.call(BackupProgress('restoringImages', done: writtenImages, total: totalImages));
          }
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

      onProgress?.call(const BackupProgress('restoringSettings'));
      await applyPrefs(prefs, restored, keys: keys);
      onProgress?.call(const BackupProgress('done'));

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

Future<Map<String, Object?>> _runPacking(
  Map<String, Object?> inputs,
  String password,
  BackupProgressListener? onProgress,
) {
  return _runWithProgress(_makePackJob(inputs, password), onProgress);
}

Future<Map<String, Object?>> Function(SendPort?) _makePackJob(Map<String, Object?> inputs, String password) {
  final bool english = _en;
  return (SendPort? progress) => _packBackupInIsolate(inputs, password, progress, english);
}

Future<Map<String, Object?>> Function(SendPort?) _makeOpenJob(Uint8List bytes, String password) {
  final bool english = _en;
  return (SendPort? progress) async => _openBackupInIsolate(bytes, password, progress, english);
}

/// 在后台 isolate 执行 [job]，并把它通过 [SendPort] 发回的阶段消息转成回调。
/// 没有监听者时不建端口，维持原有 `Isolate.run` 的最小开销。
Future<T> _runWithProgress<T>(Future<T> Function(SendPort? progress) job, BackupProgressListener? onProgress) async {
  if (onProgress == null) {
    return _spawnInIsolate(job, null);
  }
  final ReceivePort port = ReceivePort();
  final StreamSubscription<dynamic> subscription = port.listen((Object? message) {
    if (message is! Map) return;
    final Object? stage = message['stage'];
    if (stage is! String) return;
    final Object? done = message['done'];
    final Object? total = message['total'];
    onProgress(BackupProgress(stage, done: done is int ? done : null, total: total is int ? total : null));
  });
  try {
    final SendPort sendPort = port.sendPort;
    final T result = await _spawnInIsolate(job, sendPort);
    // 让端口里已经排队的阶段消息先跑完，再关闭监听。
    await Future<void>.delayed(Duration.zero);
    return result;
  } finally {
    await subscription.cancel();
    port.close();
  }
}

/// 后台 isolate 没有 SharedPreferences，语言得由调用方显式带过来，
/// 否则异常文案会回落中文。
void _syncIsolateLanguage(bool english) {
  LanguageStore.instance.language.value = english
      ? AppLanguage.en
      : AppLanguage.zh;
}

/// 闭包只能在这个函数里创建：它的上下文只有 [job] 和 [progress]，
/// 不会把调用方的页面状态、Timer 或回调链一起捕获进 isolate 消息。
Future<T> _spawnInIsolate<T>(Future<T> Function(SendPort? progress) job, SendPort? progress) {
  return Isolate.run(() => job(progress));
}

void _sendProgress(SendPort? progress, String stage, {int? done, int? total}) {
  progress?.send(<String, Object?>{'stage': stage, 'done': done, 'total': total});
}

Future<Map<String, Object?>> _packBackupInIsolate(
  Map<String, Object?> inputs,
  String password,
  SendPort? progress,
  bool english,
) async {
  _syncIsolateLanguage(english);
  try {
    final String notesDir = inputs['noteImagesDir'] as String;
    final String mistakeDir = inputs['mistakeImagesDir'] as String;
    final DateTime createdAt = DateTime.parse(inputs['createdAt'] as String);
    final Map<String, Object?> values = Map<String, Object?>.from(inputs['prefs'] as Map);
    _sendProgress(progress, 'reading');
    final BackupDraft draft = await buildBackupDraftFromValues(
      noteImagesDir: notesDir,
      mistakeImagesDir: mistakeDir,
      values: values,
      now: createdAt,
    );
    _sendProgress(progress, 'packing');
    final Uint8List zip = draft.toZipBytes();
    _sendProgress(progress, 'encrypting');
    final Uint8List encrypted = BackupCrypto.encrypt(zip, password: password);
    return <String, Object?>{
      'ok': true,
      'bytes': encrypted,
      'counts': draft.counts,
      'imageCount': draft.imageCount,
      'createdAt': draft.createdAt.toIso8601String(),
    };
  } catch (error) {
    return _packedError(error);
  }
}

Map<String, Object?> _openBackupInIsolate(
  Uint8List bytes,
  String password,
  SendPort? progress,
  bool english,
) {
  _syncIsolateLanguage(english);
  try {
    _sendProgress(progress, 'decrypting');
    final Uint8List plain = BackupCrypto.decrypt(bytes, password: password);
    _sendProgress(progress, 'unpacking');
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(plain);
    return <String, Object?>{
      'ok': true,
      'createdAt': snapshot.createdAt.toIso8601String(),
      'prefs': snapshot.prefs,
      'counts': snapshot.counts,
      'moduleCounts': snapshot.moduleCounts,
      'sourceVersion': snapshot.sourceVersion,
      'formatVersion': snapshot.formatVersion,
      'missingNoteImages': snapshot.missingNoteImages,
      'compressedBytes': snapshot.compressedBytes,
      'noteImages': <Map<String, Object?>>[
        for (final BackupArchiveImage image in snapshot.noteImages)
          <String, Object?>{'name': image.name, 'bytes': image.bytes},
      ],
      'mistakeImages': <Map<String, Object?>>[
        for (final BackupArchiveImage image in snapshot.mistakeImages)
          <String, Object?>{'name': image.name, 'bytes': image.bytes},
      ],
    };
  } catch (error) {
    return _packedError(error);
  }
}

Map<String, Object?> _packedError(Object error) {
  return <String, Object?>{
    'ok': false,
    'kind': error is BackupCryptoException ? 'crypto' : 'backup',
    'code': error is BackupCryptoException ? error.code.index : null,
    'message': error.toString(),
  };
}

void _throwIfPackedError(Map<String, Object?> data) {
  if (data['ok'] != false) return;
  final String message = (data['message'] as String?) ?? _s('备份处理失败', 'The backup could not be processed');
  if (data['kind'] == 'crypto') {
    final Object? rawCode = data['code'];
    final BackupCryptoError code = rawCode is int && rawCode >= 0 && rawCode < BackupCryptoError.values.length
        ? BackupCryptoError.values[rawCode]
        : BackupCryptoError.wrongPasswordOrCorrupt;
    throw BackupCryptoException(code, message);
  }
  throw BackupException(message);
}

BackupSnapshot _snapshotFromPacked(Map<String, Object?> data) {
  return BackupSnapshot(
    createdAt: DateTime.parse(data['createdAt'] as String),
    prefs: Map<String, dynamic>.from(data['prefs'] as Map),
    noteImages: _readPackedImages(data['noteImages']),
    mistakeImages: _readPackedImages(data['mistakeImages']),
    counts: _readIntMap(data['counts']),
    moduleCounts: _readIntMap(data['moduleCounts']),
    sourceVersion: (data['sourceVersion'] as num).toInt(),
    formatVersion: (data['formatVersion'] as num).toInt(),
    missingNoteImages: (data['missingNoteImages'] as num).toInt(),
    compressedBytes: (data['compressedBytes'] as num).toInt(),
  );
}

List<BackupArchiveImage> _readPackedImages(Object? raw) {
  final List<BackupArchiveImage> result = <BackupArchiveImage>[];
  if (raw is! List) return result;
  for (final Object? item in raw) {
    if (item is! Map) continue;
    final Object? name = item['name'];
    final Object? bytes = item['bytes'];
    if (name is String && bytes is Uint8List) {
      result.add(BackupArchiveImage(name: name, bytes: bytes));
    }
  }
  return result;
}

Map<String, int> _readIntMap(Object? raw) {
  final Map<String, int> result = <String, int>{};
  if (raw is! Map) return result;
  for (final MapEntry<Object?, Object?> entry in raw.entries) {
    final Object? key = entry.key;
    final Object? value = entry.value;
    if (key is String && value is num) result[key] = value.toInt();
  }
  return result;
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
