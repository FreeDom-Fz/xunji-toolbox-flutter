import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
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

  bool get _en => LanguageStore.instance.isEnglish;

  String _s(String zh, String en) => _en ? en : zh;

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
      title: Text(_s('恢复预览', 'Restore preview')),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.label != null && widget.label!.isNotEmpty) ...<Widget>[
                Text(
                  _s('来源：${widget.label}', 'From: ${widget.label}'),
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
                  _s('这份备份写成 v${snapshot.sourceVersion}，已按 v${snapshot.formatVersion} 兼容读取；恢复后按当前格式落盘。', 'This backup was written as v${snapshot.sourceVersion} and is read in compatibility with v${snapshot.formatVersion}; it is stored in the current format after a restore.'),
                  style: TextStyle(fontSize: 11, height: 1.45, color: scheme.primary),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _s('选择恢复范围', 'Modules to restore'),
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
                    child: Text(_allSelected ? _s('全不选', 'None') : _s('全选', 'All'), style: const TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _s('未勾选的保持本机现状；勾选的整体替换成备份里的那一份。', 'Unticked modules keep their current state on this device; ticked ones are replaced as a whole by the copy in the backup.'),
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
                    module.displayLabel,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                  ),
                  subtitle: Text(
                    module.countKey == null
                        ? module.displayHint
                        : _s(
                            '备份里 ${module.count(snapshot.counts)} 项',
                            '${module.count(snapshot.counts)} item${module.count(snapshot.counts) == 1 ? '' : 's'} in the backup',
                          ),
                    style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
                  ),
                ),
              if (snapshot.missingNoteImages > 0) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _s(
                    '有 ${snapshot.missingNoteImages} 张便签图片没进包，恢复后这些图会缺。',
                    '${snapshot.missingNoteImages} note image(s) are missing from the package; those images will be missing after a restore.',
                  ),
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
                  _s(
                    '只写勾选的模块，未勾选的保持本机现状。勾选的模块会整体换成备份里的那一份；'
                    '备份里缺这一块时，勾选后会清空本机这一块。确认后先自动留一份当前数据的快照。',
                    'Only the ticked modules are written; unticked ones keep their current state on this device. '
                    'A ticked module is replaced as a whole by the copy in the backup; '
                    'if the backup lacks that module, ticking it clears the local copy. '
                    'A snapshot of the current data is taken automatically once you confirm.',
                  ),
                  style: TextStyle(fontSize: 11, height: 1.5, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(context), child: Text(_s('取消', 'Cancel'))),
        FilledButton(
          onPressed: _selected.isEmpty ? null : () => Navigator.pop(context, Set<String>.of(_selected)),
          child: Text(
            _allSelected
                ? _s('覆盖并恢复', 'Overwrite and restore')
                : _s('恢复选中 ${_selected.length} 块', 'Restore ${_selected.length} selected module(s)'),
          ),
        ),
      ],
    );
  }
}
