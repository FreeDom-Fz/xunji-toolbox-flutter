import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/transfer_service.dart';
import '../theme/app_theme.dart';
import 'simple_sheet.dart';

/// 新模块（工时 / 专注 / 健身）共用的备份与恢复入口
///
/// 与记账同一套口径：导出的 JSON 落到 `cache/exports/` 再交给系统分享面板，
/// 恢复走系统文件选择器读文本。文件外层多包一层 `app / kind / module /
/// exportedAt`，恢复时按 `kind` 校验，避免把别的模块的备份灌进来。
class ModuleBackup {
  static const String appTag = '寻烬工具箱';

  /// 把 store 的 `backupJson()` 包成带抬头的外层文件
  static String encode({required String kind, required String label, required String moduleJson}) {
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
  static String decode({required String kind, required String label, required String raw}) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('不是一个 JSON 对象');
    }
    final Object? k = decoded['kind'];
    if (k == '$kind-backup') {
      final Object? data = decoded['data'];
      if (data is! Map) {
        throw const FormatException('备份文件里没有数据段');
      }
      return jsonEncode(data);
    }
    if (k == null) {
      // 兼容：有人直接把 store 的 JSON 存成了文件
      if (_looksLike(kind, decoded)) return raw;
      throw FormatException('这个文件里没有「$label」的数据');
    }
    final String owner = (decoded['module'] as String?) ?? '$k';
    throw FormatException('这个备份属于「$owner」，不是「$label」的');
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
  static Future<String?> share({required String kind, required String label, required String moduleJson}) {
    final String name = '寻烬-$label备份-${_stamp()}.json';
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
    title: '$label · 数据备份',
    children: <Widget>[
      SheetSection('备份文件'),
      Builder(
        builder: (BuildContext ctx) => SheetRow(
          title: '导出 JSON 备份',
          subtitle: '生成到手机存储，再由系统分享面板保存或发送',
          onTap: () => Navigator.of(ctx).pop('export'),
        ),
      ),
      const SheetGap(),
      Builder(
        builder: (BuildContext ctx) => SheetRow(
          title: '从文件恢复',
          subtitle: '选一个「$label」的备份文件，整体替换当前数据',
          onTap: () => Navigator.of(ctx).pop('restore'),
        ),
      ),
      _BackupHint(
        text:
            '数据只存在本机，卸载即清空。导出的 JSON 里是明文，'
            '含备注这类私人内容，收好别外发；换手机时用它搬过去。',
      ),
    ],
  );
  if (!context.mounted) return;

  if (action == 'export') {
    final String? path = await ModuleBackup.share(kind: kind, label: label, moduleJson: backupJson());
    if (!context.mounted) return;
    _toast(context, path == null ? '备份失败，看看系统分享面板是否被拦' : '备份文件已生成，选个应用保存');
    return;
  }
  if (action != 'restore') return;

  final Map<String, String>? picked = await TransferService.pickTreeFile();
  if (!context.mounted) return;
  if (picked == null) return;
  final String raw = picked['content'] ?? '';
  if (raw.isEmpty) {
    _toast(context, '这个文件读不出内容');
    return;
  }
  final String moduleJson;
  try {
    moduleJson = ModuleBackup.decode(kind: kind, label: label, raw: raw);
  } on FormatException catch (e) {
    _toast(context, e.message);
    return;
  } catch (_) {
    _toast(context, '不是「$label」的备份：文件结构读不懂');
    return;
  }

  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text('用这份备份替换「$label」的数据？'),
      content: Text(
        '当前数据是「${summary()}」，会被备份文件里的内容整体替换，恢复后不能撤销。\n'
        '建议先把当前数据导出一份再恢复。',
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('先不动')),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('替换')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await restore(moduleJson);
    if (!context.mounted) return;
    _toast(context, '已恢复：$label');
  } catch (e) {
    if (!context.mounted) return;
    _toast(context, '恢复失败：$e');
  }
}

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text), duration: const Duration(milliseconds: 1800)));
}

class _BackupHint extends StatelessWidget {
  const _BackupHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Text(text, style: TextStyle(fontSize: 12, height: 1.5, color: palette.textTertiary)),
    );
  }
}

/// 顶栏上那个「备份」按钮：三个模块共用同一个图标与提示
class ModuleBackupButton extends StatelessWidget {
  const ModuleBackupButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return IconButton(
      key: const ValueKey<String>('module_backup'),
      onPressed: onPressed,
      tooltip: '数据备份',
      icon: Icon(Icons.inventory_2_outlined, size: 20, color: palette.textSecondary),
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
    );
  }
}
