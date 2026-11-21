import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../i18n/app_language.dart';
import '../services/transfer_service.dart';
import 'backup_snapshot.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 本机备份留档：只保留最近若干份，避免每次导出都堆在应用私有目录里。
///
/// 手动导出保留 [BackupRetention.manualKeep] 份，恢复前自动快照保留
/// [BackupRetention.autoKeep] 份，两类分开计数；另有总容量上限兜底。
/// 锁定的一份不参与清理，但仍然可以被用户手动删除。
class BackupStore {
  BackupStore._();

  static const int manualKeep = 5;
  static const int autoKeep = 3;
  static const int defaultTotalLimitBytes = 100 * 1024 * 1024;

  static const String manualPrefix = '寻烬全量备份';
  static const String autoPrefix = '恢复前快照';
  static const String _metaName = '.xunji_backup_meta.json';

  /// 把一份已经加密好的 `.xbk` 写进本机留档目录，并按保留策略清旧。
  ///
  /// [pruneNow] 为 false 时只写不清理：恢复本机快照时，新快照不能把正在恢复的
  /// 源文件挤掉；等恢复完成、源文件已经读进内存后再由页面统一清理。
  static Future<StoredBackup> save(
    Uint8List bytes, {
    required DateTime createdAt,
    required bool auto,
    Directory? root,
    bool pruneNow = true,
  }) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null) {
      throw BackupException(_s('拿不到本机备份目录，留档失败', 'The local backup folder is unavailable, so the copy could not be kept'));
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final _BackupMeta meta = await _readMeta(dir);
    final String base = storedBackupName(createdAt, auto: auto);
    final File file = await _uniqueFile(dir, base);
    await file.writeAsBytes(bytes, flush: true);
    try {
      await file.setLastModified(createdAt);
    } catch (_) {
      // 某些文件系统不允许改时间，列表就退回文件系统时间，不影响内容。
    }

    if (pruneNow) {
      try {
        await _pruneDirectory(dir, meta);
      } catch (_) {
        // 清旧失败不影响新备份已经落盘；下次 list 还会再试。
      }
    }
    return _toStored(file, auto, locked: meta.locked.contains(_nameOf(file.path)));
  }

  /// 列出本机备份，按时间从新到旧；默认顺手执行一次保留策略。
  static Future<List<StoredBackup>> list({Directory? root, bool pruneFirst = true}) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null || !await dir.exists()) return const <StoredBackup>[];
    final _BackupMeta meta = await _readMeta(dir);
    if (pruneFirst) {
      try {
        await _pruneDirectory(dir, meta);
      } catch (_) {
        // 某个文件删不掉时仍然把能读的备份列出来。
      }
    }
    return _collect(dir, meta);
  }

  /// 按「手动 / 快照」份数与总容量上限清旧；锁定项跳过。
  static Future<void> prune({Directory? root}) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null || !await dir.exists()) return;
    final _BackupMeta meta = await _readMeta(dir);
    await _pruneDirectory(dir, meta);
  }

  static Future<void> delete(StoredBackup backup) async {
    if (!_isManagedName(backup.name)) {
      throw BackupException(_s('这个文件不是本机备份，不能从备份中心删除', 'This file is not a local backup and cannot be deleted from the backup centre'));
    }
    final File file = File(backup.path);
    final Directory dir = file.parent;
    final _BackupMeta meta = await _readMeta(dir);
    if (await file.exists()) await file.delete();
    meta.locked.remove(backup.name);
    await _writeMeta(dir, meta);
  }

  /// 删除本机备份目录里所有自己命名的 `.xbk`，包括锁定的；返回删除份数。
  static Future<int> clearAll({Directory? root}) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null || !await dir.exists()) return 0;
    int count = 0;
    await for (final FileSystemEntity entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final String name = _nameOf(entity.path);
      if (!_isManagedName(name)) continue;
      try {
        await entity.delete();
        count++;
      } catch (_) {
        // 某个文件删不掉不影响其余文件，返回值只算真正删掉的。
      }
    }
    final _BackupMeta meta = await _readMeta(dir);
    meta.locked.clear();
    await _writeMeta(dir, meta);
    return count;
  }

  static Future<void> setLocked(StoredBackup backup, bool locked) async {
    if (!_isManagedName(backup.name)) {
      throw BackupException(_s('这个文件不是本机备份，不能锁定', 'This file is not a local backup and cannot be locked'));
    }
    final Directory dir = File(backup.path).parent;
    final _BackupMeta meta = await _readMeta(dir);
    if (locked) {
      meta.locked.add(backup.name);
    } else {
      meta.locked.remove(backup.name);
    }
    await _writeMeta(dir, meta);
  }

  /// 读取当前保留策略；没有元数据时用默认值。
  static Future<BackupRetention> readPolicy({Directory? root}) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null || !await dir.exists()) return BackupRetention.defaults;
    return (await _readMeta(dir)).retention;
  }

  /// 写入保留策略并立即按新策略清理一次。
  static Future<void> writePolicy({
    Directory? root,
    required int manualKeep,
    required int autoKeep,
    required int totalLimitBytes,
  }) async {
    final Directory? dir = root ?? await _rootDir();
    if (dir == null) throw BackupException(_s('拿不到本机备份目录，保留设置没保存', 'The local backup folder is unavailable, so the retention settings were not saved'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final _BackupMeta meta = await _readMeta(dir);
    meta.retention = BackupRetention(
      manualKeep: manualKeep.clamp(2, 10).toInt(),
      autoKeep: autoKeep.clamp(1, 6).toInt(),
      totalLimitBytes: totalLimitBytes.clamp(1 * 1024 * 1024, 2048 * 1024 * 1024).toInt(),
    );
    await _writeMeta(dir, meta);
    await _pruneDirectory(dir, meta);
  }

  static Future<Directory?> _rootDir() async {
    final String? path = await TransferService.backupsDir();
    if (path == null || path.isEmpty) return null;
    return Directory(path);
  }

  static Future<void> _pruneDirectory(Directory dir, _BackupMeta meta) async {
    final List<StoredBackup> all = await _collect(dir, meta);
    final List<StoredBackup> manual = all.where((StoredBackup item) => !item.auto).toList();
    final List<StoredBackup> auto = all.where((StoredBackup item) => item.auto).toList();
    await _trimOldest(manual, meta.retention.manualKeep);
    await _trimOldest(auto, meta.retention.autoKeep);

    final List<StoredBackup> rest = await _collect(dir, meta);
    int totalBytes = rest.fold<int>(0, (int sum, StoredBackup item) => sum + item.bytes);
    if (totalBytes <= meta.retention.totalLimitBytes) return;

    // 总容量兜底：从最旧的一份开始删，锁定项跳过；至少留一份，避免刚写进来
    // 的备份因为单份就超过上限而被立刻删掉。
    int remain = rest.length;
    for (final StoredBackup item in rest.reversed) {
      if (remain <= 1) break;
      if (item.locked) continue;
      final File file = File(item.path);
      if (await file.exists()) {
        await file.delete();
        totalBytes -= item.bytes;
        remain--;
      }
      if (totalBytes <= meta.retention.totalLimitBytes) break;
    }
  }

  static Future<void> _trimOldest(List<StoredBackup> items, int keep) async {
    final List<StoredBackup> remaining = List<StoredBackup>.of(items);
    while (remaining.length > keep) {
      final int index = remaining.lastIndexWhere((StoredBackup item) => !item.locked);
      if (index < 0) break;
      final StoredBackup item = remaining.removeAt(index);
      final File file = File(item.path);
      if (await file.exists()) await file.delete();
    }
  }

  static Future<List<StoredBackup>> _collect(Directory dir, _BackupMeta meta) async {
    final List<StoredBackup> items = <StoredBackup>[];
    await for (final FileSystemEntity entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final String name = _nameOf(entity.path);
      if (!_isManagedName(name)) continue;
      try {
        final FileStat stat = await entity.stat();
        if (stat.type != FileSystemEntityType.file || stat.size <= 0) continue;
        final DateTime time = await _createdAtOf(entity, name, stat);
        items.add(
          StoredBackup(
            path: entity.path,
            name: name,
            bytes: stat.size,
            createdAt: time,
            auto: name.startsWith(autoPrefix),
            locked: meta.locked.contains(name),
          ),
        );
      } catch (_) {
        // 单个文件读不了就跳过，不影响其余列表。
      }
    }
    items.sort((StoredBackup a, StoredBackup b) {
      final int byTime = b.createdAt.compareTo(a.createdAt);
      if (byTime != 0) return byTime;
      // 同一秒的 `-2`、`-3` 后缀是后写的，必须排在基础名前，避免清理时删掉最新一份。
      return _serialOf(b.name).compareTo(_serialOf(a.name));
    });
    return items;
  }

  /// 同一秒重复保存时，基础名视为第 1 份，`-2.xbk` 视为第 2 份，以此类推。
  static int _serialOf(String name) {
    final RegExpMatch? match = RegExp(r'-20\d{6}-\d{6}-(\d+)\.xbk$').firstMatch(name);
    return match == null ? 1 : (int.tryParse(match.group(1)!) ?? 1);
  }

  static Future<DateTime> _createdAtOf(File file, String name, FileStat stat) async {
    final DateTime? parsed = parseStoredBackupTime(name);
    if (parsed != null) return parsed;
    try {
      return await file.lastModified();
    } catch (_) {
      return stat.modified;
    }
  }

  static bool _isManagedName(String name) {
    if (!name.endsWith('.xbk')) return false;
    return name.startsWith('$manualPrefix-') || name.startsWith('$autoPrefix-');
  }

  static String _nameOf(String path) => path.split(RegExp(r'[\\/]')).last;

  static StoredBackup _toStored(File file, bool auto, {required bool locked}) {
    return StoredBackup(
      path: file.path,
      name: _nameOf(file.path),
      bytes: file.lengthSync(),
      createdAt: parseStoredBackupTime(_nameOf(file.path)) ?? DateTime.now(),
      auto: auto,
      locked: locked,
    );
  }

  static Future<File> _uniqueFile(Directory dir, String name) async {
    final String sep = Platform.pathSeparator;
    File file = File('${dir.path}$sep$name');
    if (!await file.exists()) return file;
    final String stem = name.substring(0, name.length - 4);
    for (var i = 2; i < 1000; i++) {
      file = File('${dir.path}$sep$stem-$i.xbk');
      if (!await file.exists()) return file;
    }
    throw BackupException(_s('同名备份太多，先删一份再试', 'Too many backups share this name; delete one and try again'));
  }

  static Future<_BackupMeta> _readMeta(Directory dir) async {
    final File file = File('${dir.path}${Platform.pathSeparator}$_metaName');
    if (!await file.exists()) return _BackupMeta.defaults();
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return _BackupMeta.defaults();
      final Object? manual = decoded['manualKeep'];
      final Object? auto = decoded['autoKeep'];
      final Object? total = decoded['totalLimitBytes'];
      final Object? locked = decoded['locked'];
      final BackupRetention retention = BackupRetention(
        manualKeep: manual is num ? manual.toInt().clamp(2, 10).toInt() : manualKeep,
        autoKeep: auto is num ? auto.toInt().clamp(1, 6).toInt() : autoKeep,
        totalLimitBytes: total is num
            ? total.toInt().clamp(1 * 1024 * 1024, 2048 * 1024 * 1024).toInt()
            : defaultTotalLimitBytes,
      );
      final Set<String> names = <String>{
        if (locked is List)
          for (final Object? item in locked)
            if (item is String && _isManagedName(item)) item,
      };
      return _BackupMeta(retention: retention, locked: names);
    } catch (_) {
      return _BackupMeta.defaults();
    }
  }

  static Future<void> _writeMeta(Directory dir, _BackupMeta meta) async {
    final String path = '${dir.path}${Platform.pathSeparator}$_metaName';
    final File file = File(path);
    final File temp = File('$path.tmp');
    final String body = jsonEncode(<String, Object?>{
      'manualKeep': meta.retention.manualKeep,
      'autoKeep': meta.retention.autoKeep,
      'totalLimitBytes': meta.retention.totalLimitBytes,
      'locked': meta.locked.toList()..sort(),
    });
    await temp.writeAsString(body, flush: true);
    if (await file.exists()) await file.delete();
    await temp.rename(path);
  }
}

/// 本机留档的保留策略。
class BackupRetention {
  const BackupRetention({required this.manualKeep, required this.autoKeep, required this.totalLimitBytes});

  static const BackupRetention defaults = BackupRetention(
    manualKeep: BackupStore.manualKeep,
    autoKeep: BackupStore.autoKeep,
    totalLimitBytes: BackupStore.defaultTotalLimitBytes,
  );

  final int manualKeep;
  final int autoKeep;
  final int totalLimitBytes;

  int get totalLimitMb => totalLimitBytes ~/ (1024 * 1024);
}

class _BackupMeta {
  _BackupMeta({required this.retention, required this.locked});

  factory _BackupMeta.defaults() {
    return _BackupMeta(retention: BackupRetention.defaults, locked: <String>{});
  }

  BackupRetention retention;
  final Set<String> locked;
}

class StoredBackup {
  StoredBackup({
    required this.path,
    required this.name,
    required this.bytes,
    required this.createdAt,
    required this.auto,
    this.locked = false,
  });

  final String path;
  final String name;
  final int bytes;
  final DateTime createdAt;

  /// true 表示恢复前自动快照，false 表示用户主动导出后留的档。
  final bool auto;

  /// 锁定的备份不参与轮换清理和总容量清理；用户仍可手动删除。
  final bool locked;

  String get kindLabel => auto ? _s('恢复前快照', 'Pre-restore snapshot') : _s('手动备份', 'Manual backup');
}

/// 文件名到时间的解析只认自己生成的格式；旧文件解析不了就用文件系统时间。
DateTime? parseStoredBackupTime(String fileName) {
  final RegExpMatch? match = RegExp(r'-(20\d{6})-(\d{6})(?:-\d+)?\.xbk$').firstMatch(fileName);
  if (match == null) return null;
  final String date = match.group(1)!;
  final String time = match.group(2)!;
  final int year = int.parse(date.substring(0, 4));
  final int month = int.parse(date.substring(4, 6));
  final int day = int.parse(date.substring(6, 8));
  final int hour = int.parse(time.substring(0, 2));
  final int minute = int.parse(time.substring(2, 4));
  final int second = int.parse(time.substring(4, 6));
  if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 59) {
    return null;
  }
  return DateTime(year, month, day, hour, minute, second);
}

/// 本机留档的文件名与公共下载目录、缓存目录共用同一套格式。
String storedBackupName(DateTime at, {required bool auto}) {
  String two(int value) => value.toString().padLeft(2, '0');
  final String prefix = auto ? BackupStore.autoPrefix : BackupStore.manualPrefix;
  return '$prefix-${at.year}${two(at.month)}${two(at.day)}-'
      '${two(at.hour)}${two(at.minute)}${two(at.second)}.xbk';
}
