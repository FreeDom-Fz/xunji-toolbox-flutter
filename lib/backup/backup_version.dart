import '../i18n/app_language.dart';
import 'backup_exception.dart';
import 'backup_format.dart';
import 'backup_modules.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 一份已按当前格式规范化的 manifest。
class NormalizedBackupManifest {
  NormalizedBackupManifest({
    required this.data,
    required this.sourceVersion,
    required this.formatVersion,
    required this.moduleCounts,
  });

  final Map<String, dynamic> data;
  final int sourceVersion;
  final int formatVersion;

  /// 模块 id → 条目数；只含 [kBackupModules] 里带 countKey 的模块。
  final Map<String, int> moduleCounts;

  bool get migrated => sourceVersion < formatVersion;
}

/// manifest 版本迁移。
///
/// 只做「读旧写新」：旧版本在内存里补齐成当前结构，恢复完仍按当前版本写。
/// 任何比当前新的版本都直接拒绝，不猜测字段含义。
class BackupManifestMigrator {
  BackupManifestMigrator._();

  static NormalizedBackupManifest normalize(Map<String, dynamic> raw) {
    final Object? rawVersion = raw['version'];
    final int version = rawVersion is num ? rawVersion.toInt() : 0;
    if (version == 0) {
      throw BackupException(_s('备份头里没有版本号，无法确认格式', 'The backup header has no version number, so the format cannot be confirmed'));
    }
    if (version < kBackupMinVersion) {
      throw BackupException(_s('备份格式是 v$version，当前最低支持 v$kBackupMinVersion', 'The backup format is v$version; the oldest supported is v$kBackupMinVersion'));
    }
    if (version > kBackupVersion) {
      throw BackupException(_s('备份格式是 v$version，当前最高支持 v$kBackupVersion；请先升级 App', 'The backup format is v$version; the newest supported is v$kBackupVersion. Update the app first.'));
    }

    Map<String, dynamic> data = Map<String, dynamic>.from(raw);
    if (version < 2) {
      data = _v1ToV2(data);
    }
    data['version'] = kBackupVersion;

    final Map<String, int> counts = _moduleCounts(data['moduleCounts'], fallback: data['counts']);
    data['moduleCounts'] = <String, int>{...counts};
    data.remove('counts');

    return NormalizedBackupManifest(
      data: data,
      sourceVersion: version,
      formatVersion: kBackupVersion,
      moduleCounts: counts,
    );
  }

  /// v1 的 `counts` 用中文标签做键，改名或换语言就会错位。v2 固定用模块 id。
  static Map<String, dynamic> _v1ToV2(Map<String, dynamic> raw) {
    final Map<String, dynamic> data = Map<String, dynamic>.from(raw);
    data['moduleCounts'] = _labelsToModuleCounts(data['counts']);
    return data;
  }

  static Map<String, int> _moduleCounts(Object? raw, {Object? fallback}) {
    final Map<String, int> result = _readCountMap(raw);
    if (result.isNotEmpty) return result;
    return _labelsToModuleCounts(fallback);
  }

  static Map<String, int> _readCountMap(Object? raw) {
    if (raw is! Map) return <String, int>{};
    final Map<String, int> result = <String, int>{};
    for (final BackupModule module in kBackupModules) {
      if (module.countKey == null) continue;
      final Object? value = raw[module.id];
      if (value is num) {
        final int count = value.toInt();
        if (count >= 0) result[module.id] = count;
      }
    }
    return result;
  }

  static Map<String, int> _labelsToModuleCounts(Object? raw) {
    if (raw is! Map) return <String, int>{};
    final Map<String, String> labelToId = <String, String>{
      for (final BackupModule module in kBackupModules)
        if (module.countKey != null) module.countKey!: module.id,
    };
    final Map<String, int> result = <String, int>{};
    for (final MapEntry<Object?, Object?> entry in raw.entries) {
      final String? id = labelToId[entry.key];
      final Object? value = entry.value;
      if (id == null || value is! num) continue;
      final int count = value.toInt();
      if (count >= 0) result[id] = count;
    }
    return result;
  }
}
