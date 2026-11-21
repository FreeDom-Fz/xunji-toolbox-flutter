import 'dart:convert';

import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../services/transfer_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import 'simple_sheet.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 新模块（工时 / 专注 / 健身）共用的备份与恢复入口
///
/// 与记账同一套口径：导出的 JSON 落到 `cache/exports/` 再交给系统分享面板，
/// 恢复走系统文件选择器读文本。文件外层多包一层 `app / kind / module /
/// exportedAt`，恢复时按 `kind` 校验，避免把别的模块的备份灌进来。
class ModuleBackup {
  static const String appTag = '寻烬工具箱';

  /// 把 store 的 `backupJson()` 包成带抬头的外层文件
  static String encode({
    required String kind,
    required String label,
    required String moduleJson,
  }) {
    final Object? data = jsonDecode(moduleJson);
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'app': appTag,
      'kind': '$kind-backup',
      'module': label,
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': data,
    });
  }

  /// 从文件文本里取出本模块能吃的 JSON；不匹配时抛 [FormatException]
  static String decode({
    required String kind,
    required String label,
    required String raw,
  }) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw FormatException(_s('不是一个 JSON 对象', 'The file is not a JSON object'));
    }
    final Object? k = decoded['kind'];
    if (k == '$kind-backup') {
      final Object? data = decoded['data'];
      if (data is! Map) {
        throw FormatException(_s('备份文件里没有数据段', 'The backup file has no data section'));
      }
      return jsonEncode(data);
    }
    if (k == null) {
      // 兼容：有人直接把 store 的 JSON 存成了文件
      if (_looksLike(kind, decoded)) return raw;
      throw FormatException(_s('这个文件里没有「$label」的数据', 'This file holds no data for “$label”'));
    }
    final String owner = (decoded['module'] as String?) ?? '$k';
    throw FormatException(_s('这个备份属于「$owner」，不是「$label」的',
        'This backup belongs to “$owner”, not “$label”'));
  }

  static bool _looksLike(String kind, Map<dynamic, dynamic> json) {
    switch (kind) {
      case 'work':
        return json.containsKey('shifts');
      case 'focus':
        return json.containsKey('sessions');
      case 'fit':
        return json.containsKey('weights') || json.containsKey('workouts');
      case 'checkin':
        return json.containsKey('habits');
      default:
        return false;
    }
  }

  /// 落到缓存目录并拉起系统分享面板；失败返回 null
  static Future<String?> share({
    required String kind,
    required String label,
    required String moduleJson,
  }) {
    final String name =
        _en ? 'Xunji-$label-Backup-${_stamp()}.json' : '寻烬-$label备份-${_stamp()}.json';
    return TransferService.shareTreeJson(
      json: encode(kind: kind, label: label, moduleJson: moduleJson),
      fileName: name,
    );
  }

  static String _stamp() {
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
  }
}

/// 打开「数据备份」弹层：导出 / 从文件恢复
///
/// [backupJson] 取当前数据，[restore] 收到的是本模块能直接吃的 JSON，
/// [summary] 用一句话说明现在有多少数据（恢复确认框里会用到）。
Future<void> showModuleBackupSheet({
  required BuildContext context,
  required String kind,
  required String label,
  required String Function() backupJson,
  required String Function() summary,
  required Future<void> Function(String raw) restore,
}) async {
  final String? action = await showAppSheet<String>(
    context,
    title: _s('$label · 数据备份', '$label · Data backup'),
    children: <Widget>[
      SheetSection(_s('备份文件', 'Backup file')),
      Builder(
        builder: (BuildContext ctx) => SheetRow(
          title: _s('导出 JSON 备份', 'Export a JSON backup'),
          subtitle: _s('生成到手机存储，再由系统分享面板保存或发送',
              'Save it to phone storage, then use the system share sheet to keep or send it'),
          onTap: () => Navigator.of(ctx).pop('export'),
        ),
      ),
      const SheetGap(),
      Builder(
        builder: (BuildContext ctx) => SheetRow(
          title: _s('从文件恢复', 'Restore from a file'),
          subtitle: _s('选一个「$label」的备份文件，整体替换当前数据',
              'Pick a “$label” backup file to replace the current data as a whole'),
          onTap: () => Navigator.of(ctx).pop('restore'),
        ),
      ),
      _BackupHint(
        text: _s(
            '数据只存在本机，卸载即清空。导出的 JSON 里是明文，'
            '含备注这类私人内容，收好别外发；换手机时用它搬过去。',
            'Data lives on this device only and is wiped on uninstall. '
            'The exported JSON is plain text and includes private content such as remarks, '
            'so keep it to yourself; use it to move data to a new phone.'),
      ),
    ],
  );
  if (!context.mounted) return;

  if (action == 'export') {
    final String? path = await ModuleBackup.share(
      kind: kind,
      label: label,
      moduleJson: backupJson(),
    );
    if (!context.mounted) return;
    _toast(
      context,
      path == null
          ? _s('备份失败，看看系统分享面板是否被拦', 'The backup failed; check whether the system share sheet was blocked')
          : _s('备份文件已生成，选个应用保存', 'The backup file is ready; choose an app to keep it'),
    );
    return;
  }
  if (action != 'restore') return;

  final Map<String, String>? picked = await TransferService.pickTreeFile();
  if (!context.mounted) return;
  if (picked == null) return;
  final String raw = picked['content'] ?? '';
  if (raw.isEmpty) {
    _toast(context, _s('这个文件读不出内容', 'Nothing can be read from this file'));
    return;
  }
  final String moduleJson;
  try {
    moduleJson = ModuleBackup.decode(kind: kind, label: label, raw: raw);
  } on FormatException catch (e) {
    _toast(context, e.message);
    return;
  } catch (_) {
    _toast(context, _s('不是「$label」的备份：文件结构读不懂',
        'Not a “$label” backup: the file structure cannot be read'));
    return;
  }

  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(_s('用这份备份替换「$label」的数据？', 'Replace “$label” data with this backup?')),
      content: Text(_s(
          '当前数据是「${summary()}」，会被备份文件里的内容整体替换，恢复后不能撤销。\n'
          '建议先把当前数据导出一份再恢复。',
          'Current data: “${summary()}”. It will be replaced as a whole by the file contents, '
          'and a restore cannot be undone.\n'
          'Export the current data first as a precaution.')),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(_s('先不动', 'Keep as is')),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(_s('替换', 'Replace')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await restore(moduleJson);
    if (!context.mounted) return;
    _toast(context, _s('已恢复：$label', 'Restored: $label'));
  } catch (e) {
    if (!context.mounted) return;
    _toast(context, _s('恢复失败：$e', 'Restore failed: $e'));
  }
}

void _toast(BuildContext context, String text) {
  AppToast.show(context,
    SnackBar(content: Text(text), duration: const Duration(milliseconds: 1800)),
  );
}

class _BackupHint extends StatelessWidget {
  const _BackupHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          height: 1.5,
          color: palette.textTertiary,
        ),
      ),
    );
  }
}

/// 顶栏上的「备份」按钮曾在这里，2026-11 下线。
///
/// 三个模块的顶栏各挂一个「数据备份」，是换手机才用一次的动作却占着最显眼的
/// 位置，还和「我的 → 备份与迁移」里的全量备份语义重叠。现在单模块导出统一
/// 收进备份页的「单模块明文导出」，模块页顶栏只留高频动作。
/// 导出与恢复逻辑仍在 [showModuleBackupSheet]，能力没有减少。
