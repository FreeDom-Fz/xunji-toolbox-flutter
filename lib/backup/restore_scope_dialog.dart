import 'package:flutter/material.dart';

import 'backup_modules.dart';
import 'backup_snapshot.dart';

/// 恢复前的范围选择。
///
/// 十行默认全选；点「全不选」后主按钮禁用，避免空选提交。返回值是本次
/// 要恢复的模块 id 集合；取消返回 null。
Future<Set<String>?> showRestoreScopeDialog({
  required BuildContext context,
  required BackupSnapshot snapshot,
  required String metaText,
  String? label,
}) {
  return showDialog<Set<String>>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return RestoreScopeDialog(snapshot: snapshot, metaText: metaText, label: label);
    },
  );
}

class RestoreScopeDialog extends StatefulWidget {
  const RestoreScopeDialog({super.key, required this.snapshot, required this.metaText, this.label});

  final BackupSnapshot snapshot;
  final String metaText;
  final String? label;

  @override
  State<RestoreScopeDialog> createState() => _RestoreScopeDialogState();
}

class _RestoreScopeDialogState extends State<RestoreScopeDialog> {
  final Set<String> _selected = Set<String>.of(kAllBackupModuleIds);

  bool get _allSelected => _selected.length == kAllBackupModuleIds.length;

  void _toggleAll() {
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        _selected.addAll(kAllBackupModuleIds);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final BackupSnapshot snapshot = widget.snapshot;
    return AlertDialog(
      title: const Text('恢复预览'),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.label != null && widget.label!.isNotEmpty) ...<Widget>[
                Text(
                  '来源：${widget.label}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
              ],
              Text(widget.metaText, style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
              if (snapshot.migrated) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '这份备份写成 v${snapshot.sourceVersion}，已按 v${snapshot.formatVersion} 兼容读取；恢复后按当前格式落盘。',
                  style: TextStyle(fontSize: 11, height: 1.45, color: scheme.primary),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '选择恢复范围',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                    ),
                  ),
                  TextButton(
                    onPressed: _toggleAll,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(_allSelected ? '全不选' : '全选', style: const TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '未勾选的保持本机现状；勾选的整体替换成备份里的那一份。',
                style: TextStyle(fontSize: 11, height: 1.4, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              for (final BackupModule module in kBackupModules)
                CheckboxListTile(
                  value: _selected.contains(module.id),
                  onChanged: (bool? value) {
                    setState(() {
                      if (value == true) {
                        _selected.add(module.id);
                      } else {
                        _selected.remove(module.id);
                      }
                    });
                  },
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    module.label,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                  ),
                  subtitle: Text(
                    module.countKey == null ? (module.hint ?? '') : '备份里 ${module.count(snapshot.counts)} 项',
                    style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
                  ),
                ),
              if (snapshot.missingNoteImages > 0) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  '有 ${snapshot.missingNoteImages} 张便签图片没进包，恢复后这些图会缺。',
                  style: TextStyle(fontSize: 11, height: 1.45, color: scheme.error),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '只写勾选的模块，未勾选的保持本机现状。勾选的模块会整体换成备份里的那一份；'
                  '备份里缺这一块时，勾选后会清空本机这一块。确认后先自动留一份当前数据的快照。',
                  style: TextStyle(fontSize: 11, height: 1.5, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: _selected.isEmpty ? null : () => Navigator.pop(context, Set<String>.of(_selected)),
          child: Text(_allSelected ? '覆盖并恢复' : '恢复选中 ${_selected.length} 块'),
        ),
      ],
    );
  }
}
