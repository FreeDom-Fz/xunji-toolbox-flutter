import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_language.dart';
import '../memo/data/memo_crypto.dart';
import 'backup_exception.dart';
import 'backup_format.dart';
import 'backup_modules.dart';
import 'backup_version.dart';

export 'backup_exception.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 全量备份覆盖的持久化键。
///
/// 只收「用户自己攒出来的数据」和跟着数据走的外观设置；通知排期、搜索历史、
/// 正在跑的番茄钟这类运行态不进备份，恢复后由各模块自己重建。
const List<String> kBackupPrefKeys = <String>[
  'mistake_book_v1',
  'ledger_data_v1',
  'ledger_data_v1_raw',
  'work_data_v1',
  'focus_data_v1',
  'fit_data_v1',
  'checkin_data_v1',
  'memo_enc_v1',
  'memo_key_v1',
  'trees',
  'default_tree_id',
  'countdown_data_v1',
  'tax_records_v1',
  'tax_favorite_calcs_v1',
  'tax_ledgers_v1',
  'tax_disclaimer_ok_v1',
  'vault_data_v1',
  'theme_mode',
  'theme_seed',
];

/// 解压后的总字节上限，挡 zip 炸弹。正常人的全部模块远到不了 256MB。
const int kMaxRestoreBytes = 256 * 1024 * 1024;
const int kMaxRestoreFiles = 5000;
const int kMaxManifestBytes = 8 * 1024 * 1024;

/// 备份包里的一个文件
class BackupArchiveImage {
  BackupArchiveImage({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// 导出前的内存草稿：manifest + 图片字节，压缩后交给 [BackupCrypto]
class BackupDraft {
  BackupDraft({
    required this.createdAt,
    required this.prefs,
    required this.noteImages,
    required this.mistakeImages,
    required this.counts,
    required this.missingNoteImages,
  });

  final DateTime createdAt;
  final Map<String, dynamic> prefs;
  final List<BackupArchiveImage> noteImages;
  final List<BackupArchiveImage> mistakeImages;
  final Map<String, int> counts;
  final int missingNoteImages;

  int get imageCount => noteImages.length + mistakeImages.length;

  Map<String, dynamic> buildManifest() {
    return <String, dynamic>{
      'schema': kBackupSchema,
      'version': kBackupVersion,
      'app': '寻烬工具箱',
      'createdAt': createdAt.toIso8601String(),
      'prefs': prefs,
      'notes': <Map<String, dynamic>>[
        for (final BackupArchiveImage image in noteImages) <String, dynamic>{'name': image.name},
      ],
      'mistakes': <Map<String, dynamic>>[
        for (final BackupArchiveImage image in mistakeImages) <String, dynamic>{'name': image.name},
      ],
      'moduleCounts': _moduleCountsFromLabels(counts),
      'missingNoteImages': missingNoteImages,
    };
  }

  /// 压缩成 zip 字节；图片放在 `notes/` 与 `mistakes/` 两个目录里
  Uint8List toZipBytes() {
    final List<int> manifest = utf8.encode(jsonEncode(buildManifest()));
    final Archive archive = Archive();
    archive.addFile(ArchiveFile('manifest.json', manifest.length, manifest));
    for (final BackupArchiveImage image in noteImages) {
      // 大图通常是 JPEG / PNG，本身已压缩，再 deflate 只会白烧 CPU；小图仍压，避免无谓膨胀。
      final ArchiveFile entry = ArchiveFile('notes/${image.name}', image.bytes.length, image.bytes)
        ..compress = image.bytes.length < 4096;
      archive.addFile(entry);
    }
    for (final BackupArchiveImage image in mistakeImages) {
      final ArchiveFile entry = ArchiveFile('mistakes/${image.name}', image.bytes.length, image.bytes)
        ..compress = image.bytes.length < 4096;
      archive.addFile(entry);
    }
    final List<int>? encoded = ZipEncoder().encode(archive);
    if (encoded == null || encoded.isEmpty) {
      throw BackupException(_s('备份压缩失败', 'The backup could not be packed'));
    }
    return Uint8List.fromList(encoded);
  }
}

/// 解密并解压后的备份，恢复前先在内存里完整校验
class BackupSnapshot {
  BackupSnapshot({
    required this.createdAt,
    required this.prefs,
    required this.noteImages,
    required this.mistakeImages,
    required this.counts,
    required this.missingNoteImages,
    required this.compressedBytes,
    this.moduleCounts = const <String, int>{},
    this.sourceVersion = kBackupVersion,
    this.formatVersion = kBackupVersion,
  });

  final DateTime createdAt;
  final Map<String, dynamic> prefs;
  final List<BackupArchiveImage> noteImages;
  final List<BackupArchiveImage> mistakeImages;

  /// 按模块显示名计数的旧接口；界面仍按这个键取数。
  final Map<String, int> counts;

  /// 按模块 id 计数，v2 清单的规范字段。
  final Map<String, int> moduleCounts;

  /// 这份备份写出来时的 manifest 版本。
  final int sourceVersion;

  /// 当前读入后统一到的 manifest 版本。
  final int formatVersion;
  final int missingNoteImages;
  final int compressedBytes;

  int get imageCount => noteImages.length + mistakeImages.length;

  bool get migrated => sourceVersion < formatVersion;

  String get versionLabel => migrated ? 'v$sourceVersion → v$formatVersion' : 'v$formatVersion';

  static BackupSnapshot fromZipBytes(Uint8List bytes) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw BackupException(_s('备份内容解不开，文件可能损坏', 'The backup contents cannot be unpacked; the file may be damaged'));
    }
    if (archive.files.length > kMaxRestoreFiles) {
      throw BackupException(_s('备份里的文件太多，已停止恢复', 'The backup holds too many files; the restore was stopped'));
    }

    int total = 0;
    for (final ArchiveFile file in archive.files) {
      if (!file.isFile) continue;
      total += file.size;
      if (total > kMaxRestoreBytes) {
        throw BackupException(_s('备份解压后超过 256MB，已停止恢复', 'The unpacked backup is over 256 MB; the restore was stopped'));
      }
    }

    ArchiveFile? manifestFile;
    for (final ArchiveFile file in archive.files) {
      if (file.isFile && file.name == 'manifest.json') {
        manifestFile = file;
        break;
      }
    }
    if (manifestFile == null) {
      throw BackupException(_s('备份里没有 manifest.json', 'The backup has no manifest.json'));
    }
    if (manifestFile.size > kMaxManifestBytes) {
      throw BackupException(_s('备份头大得不像这个 App 的数据', 'The backup header is far too large for data from this app'));
    }

    Map<String, dynamic> manifest;
    try {
      final Object? decoded = jsonDecode(utf8.decode(manifestFile.content as List<int>));
      if (decoded is! Map<String, dynamic>) {
        throw FormatException(_s('manifest 不是对象', 'The manifest is not an object'));
      }
      manifest = decoded;
    } catch (_) {
      throw BackupException(_s('备份头读不出来', 'The backup header cannot be read'));
    }
    if (manifest['schema'] != kBackupSchema) {
      throw BackupException(_s('这不是寻烬的全量备份', 'This is not an Xunji full backup'));
    }
    final NormalizedBackupManifest normalized = BackupManifestMigrator.normalize(manifest);
    manifest = normalized.data;

    final Map<String, dynamic> prefs = _readPrefs(manifest['prefs']);
    final List<BackupArchiveImage> notes = _readImages(archive, manifest['notes'], 'notes');
    final List<BackupArchiveImage> mistakes = _readImages(archive, manifest['mistakes'], 'mistakes');
    final DateTime createdAt =
        DateTime.tryParse(manifest['createdAt']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
    final int missing = (manifest['missingNoteImages'] as num?)?.toInt() ?? 0;
    final Map<String, int> moduleCounts = normalized.moduleCounts;
    final Map<String, int> counts = moduleCounts.isEmpty
        ? _countsFromPrefs(prefs)
        : _labelCountsFromModuleCounts(moduleCounts);

    return BackupSnapshot(
      createdAt: createdAt,
      prefs: prefs,
      noteImages: notes,
      mistakeImages: mistakes,
      counts: counts,
      moduleCounts: moduleCounts,
      sourceVersion: normalized.sourceVersion,
      formatVersion: normalized.formatVersion,
      missingNoteImages: missing,
      compressedBytes: bytes.length,
    );
  }

  static List<BackupArchiveImage> _readImages(Archive archive, Object? rawList, String folder) {
    if (rawList == null) return <BackupArchiveImage>[];
    if (rawList is! List) throw BackupException(_s('备份里的图片清单格式不对', 'The image list inside the backup has the wrong format'));
    final Map<String, ArchiveFile> byName = <String, ArchiveFile>{
      for (final ArchiveFile file in archive.files)
        if (file.isFile) file.name: file,
    };
    final List<BackupArchiveImage> result = <BackupArchiveImage>[];
    for (final Object? raw in rawList) {
      if (raw is! Map) continue;
      final String name = (raw['name'] as String?) ?? '';
      if (!_isSafeBaseName(name)) {
        throw BackupException(_s('备份里的图片名不安全：$name', 'Unsafe image file name inside the backup: $name'));
      }
      final ArchiveFile? file = byName['$folder/$name'];
      if (file == null || !file.isFile) continue;
      final Object? content = file.content;
      if (content is! List<int>) continue;
      result.add(BackupArchiveImage(name: name, bytes: Uint8List.fromList(content)));
    }
    return result;
  }

  static bool _isSafeBaseName(String name) {
    if (name.isEmpty || name.length > 160) return false;
    if (name.contains('/') || name.contains('\\') || name == '.' || name == '..') return false;
    return true;
  }
}

/// 从当前手机里收集一份草稿。
///
/// [noteImagesDir] / [mistakeImagesDir] 由调用方从原生拿；测试里可以传临时目录。
Future<BackupDraft> buildBackupDraft({
  required String noteImagesDir,
  required String mistakeImagesDir,
  SharedPreferences? preferences,
  DateTime? now,
}) async {
  final SharedPreferences prefs = preferences ?? await SharedPreferences.getInstance();
  final Map<String, Object?> values = <String, Object?>{};
  for (final String key in kBackupPrefKeys) {
    final Object? value = prefs.get(key);
    if (value != null) values[key] = value;
  }
  return buildBackupDraftFromValues(
    noteImagesDir: noteImagesDir,
    mistakeImagesDir: mistakeImagesDir,
    values: values,
    now: now,
  );
}

/// 从已经取出的 prefs 原始值构建草稿。
///
/// 这个入口不碰 [SharedPreferences]，只依赖可跨 isolate 传递的 Map，
/// 导出与恢复前快照因此可以把图片读取、JSON 计数、zip 与加密放到后台。
Future<BackupDraft> buildBackupDraftFromValues({
  required String noteImagesDir,
  required String mistakeImagesDir,
  required Map<String, Object?> values,
  DateTime? now,
}) async {
  final Map<String, dynamic> captured = <String, dynamic>{};
  for (final String key in kBackupPrefKeys) {
    final Object? value = values[key];
    if (value == null) continue;
    captured[key] = _encodePref(value);
  }

  final List<BackupArchiveImage> notes = await _readImageDir(noteImagesDir);
  final List<BackupArchiveImage> mistakes = await _readImageDir(mistakeImagesDir);
  final int missing = _countMissingTreeImages(captured['trees'], notes);
  final Map<String, int> counts = _countsFromPrefs(captured);

  return BackupDraft(
    createdAt: now ?? DateTime.now(),
    prefs: captured,
    noteImages: notes,
    mistakeImages: mistakes,
    counts: counts,
    missingNoteImages: missing,
  );
}

Future<List<BackupArchiveImage>> _readImageDir(String dirPath) async {
  final List<BackupArchiveImage> result = <BackupArchiveImage>[];
  if (dirPath.isEmpty) return result;
  final Directory dir = Directory(dirPath);
  if (!await dir.exists()) return result;
  final List<File> files = await dir.list().where((FileSystemEntity e) => e is File).cast<File>().toList();
  for (final File file in files) {
    final String name = file.path.split(Platform.pathSeparator).last;
    if (!BackupSnapshot._isSafeBaseName(name)) continue;
    try {
      result.add(BackupArchiveImage(name: name, bytes: await file.readAsBytes()));
    } catch (_) {
      // 单张图读不出来不拖垮整包；界面上会显示图片数比实际少
    }
  }
  result.sort((BackupArchiveImage a, BackupArchiveImage b) => a.name.compareTo(b.name));
  return result;
}

Map<String, dynamic> _encodePref(Object value) {
  if (value is String) return <String, dynamic>{'t': 's', 'v': value};
  if (value is bool) return <String, dynamic>{'t': 'b', 'v': value};
  if (value is int) return <String, dynamic>{'t': 'i', 'v': value};
  if (value is double) return <String, dynamic>{'t': 'd', 'v': value};
  if (value is List) {
    return <String, dynamic>{
      't': 'sl',
      'v': <String>[
        for (final Object? e in value)
          if (e is String) e,
      ],
    };
  }
  return <String, dynamic>{'t': 's', 'v': value.toString()};
}

Map<String, dynamic> _readPrefs(Object? raw) {
  if (raw is! Map) throw BackupException(_s('备份里没有可恢复的数据', 'The backup holds no data to restore'));
  final Map<String, dynamic> result = <String, dynamic>{};
  for (final String key in kBackupPrefKeys) {
    final Object? item = raw[key];
    if (item is! Map) continue;
    final String type = (item['t'] as String?) ?? '';
    final Object? value = item['v'];
    if (type == 's' && value is String) {
      result[key] = <String, dynamic>{'t': type, 'v': value};
    } else if (type == 'b' && value is bool) {
      result[key] = <String, dynamic>{'t': type, 'v': value};
    } else if (type == 'i' && value is num) {
      result[key] = <String, dynamic>{'t': type, 'v': value.toInt()};
    } else if (type == 'd' && value is num) {
      result[key] = <String, dynamic>{'t': type, 'v': value.toDouble()};
    } else if (type == 'sl' && value is List) {
      result[key] = <String, dynamic>{
        't': type,
        'v': <String>[
          for (final Object? e in value)
            if (e is String) e,
        ],
      };
    }
  }
  if (result.isEmpty) throw BackupException(_s('备份里没有可恢复的数据', 'The backup holds no data to restore'));
  return result;
}

/// 把旧的中文标签计数换成 v2 的模块 id 计数。
Map<String, int> _moduleCountsFromLabels(Map<String, int> counts) {
  return <String, int>{
    for (final BackupModule module in kBackupModules)
      if (module.countKey != null) module.id: counts[module.countKey] ?? 0,
  };
}

/// 把 v2 的模块 id 计数换回界面使用的中文标签计数；缺失的模块按 0 显示。
Map<String, int> _labelCountsFromModuleCounts(Map<String, int> moduleCounts) {
  return <String, int>{
    for (final BackupModule module in kBackupModules)
      if (module.countKey != null) module.countKey!: moduleCounts[module.id] ?? 0,
  };
}

/// 模块计数。只用于恢复前预览，不参与任何业务计算。
Map<String, int> _countsFromPrefs(Map<String, dynamic> prefs) {
  final Map<String, int> counts = <String, int>{
    '错题本': _listLength(_prefValue(prefs, 'mistake_book_v1'), 'items'),
    '账本': _listLength(_prefValue(prefs, 'ledger_data_v1'), 'entries'),
    '工时': _listLength(_prefValue(prefs, 'work_data_v1'), 'shifts'),
    '专注': _listLength(_prefValue(prefs, 'focus_data_v1'), 'sessions'),
    '体重训练':
        _listLength(_prefValue(prefs, 'fit_data_v1'), 'weights') +
        _listLength(_prefValue(prefs, 'fit_data_v1'), 'workouts'),
    '打卡': _listLength(_prefValue(prefs, 'checkin_data_v1'), 'habits'),
    '便签': _memoCount(_prefValue(prefs, 'memo_enc_v1'), _prefValue(prefs, 'memo_key_v1')),
    '认知树': _treeNodeCount(_prefValue(prefs, 'trees')),
    '倒计时': _listLength(_prefValue(prefs, 'countdown_data_v1'), 'events'),
    '计算器': _jsonListLength(_prefValue(prefs, 'tax_records_v1')),
    '密码保险箱': _vaultCount(_prefValue(prefs, 'vault_data_v1')),
  };
  return counts;
}

dynamic _prefValue(Map<String, dynamic> prefs, String key) {
  final Object? item = prefs[key];
  if (item is Map) return item['v'];
  return null;
}

int _listLength(dynamic raw, String field) {
  if (raw is! String || raw.isEmpty) return 0;
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map) {
      final Object? list = decoded[field];
      if (list is List) return list.length;
    }
  } catch (_) {}
  return 0;
}

int _jsonListLength(dynamic raw) {
  if (raw is! String || raw.isEmpty) return 0;
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is List) return decoded.length;
  } catch (_) {}
  return 0;
}

int _vaultCount(dynamic raw) {
  if (raw is! String || raw.isEmpty) return 0;
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map) {
      final Object? items = decoded['items'];
      if (items is List) return items.length;
    }
  } catch (_) {}
  return 0;
}

int _memoCount(dynamic payload, dynamic key) {
  if (payload is! String || key is! String || payload.isEmpty || key.isEmpty) return 0;
  try {
    final Object? decoded = jsonDecode(MemoCrypto.decrypt(payload, key));
    if (decoded is Map) {
      final Object? items = decoded['items'];
      if (items is List) return items.length;
    }
  } catch (_) {}
  return 0;
}

int _treeNodeCount(dynamic raw) {
  if (raw is! String || raw.isEmpty) return 0;
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) return 0;
    var total = 0;
    for (final Object? tree in decoded) {
      if (tree is Map) total += _countNodeList(tree['nodes']);
    }
    return total;
  } catch (_) {
    return 0;
  }
}

int _countNodeList(Object? nodes) {
  if (nodes is! List) return 0;
  var total = 0;
  for (final Object? node in nodes) {
    if (node is Map) {
      total += 1 + _countNodeList(node['children']);
    }
  }
  return total;
}

int _countMissingTreeImages(dynamic raw, List<BackupArchiveImage> images) {
  if (raw is! String || raw.isEmpty) return 0;
  final Set<String> names = images.map((BackupArchiveImage e) => e.name).toSet();
  final Set<String> referenced = <String>{};
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is List) {
      for (final Object? tree in decoded) {
        if (tree is Map) _collectImageNames(tree['nodes'], referenced);
      }
    }
  } catch (_) {
    return 0;
  }
  var missing = 0;
  for (final String path in referenced) {
    final String name = path.split(RegExp(r'[\\/]')).last;
    if (name.isEmpty || !names.contains(name)) missing++;
  }
  return missing;
}

void _collectImageNames(Object? nodes, Set<String> into) {
  if (nodes is! List) return;
  for (final Object? node in nodes) {
    if (node is! Map) continue;
    final Object? content = node['content'];
    if (content is String && content.startsWith('#xunji:doc:2:')) {
      try {
        final Object? doc = jsonDecode(content.substring('#xunji:doc:2:'.length));
        if (doc is Map) {
          final Object? blocks = doc['b'];
          if (blocks is List) {
            for (final Object? block in blocks) {
              if (block is Map && block['t'] == 'i') {
                final String path = (block['p'] as String?) ?? '';
                if (path.isNotEmpty) into.add(path);
              }
            }
          }
        }
      } catch (_) {}
    }
    _collectImageNames(node['children'], into);
  }
}
