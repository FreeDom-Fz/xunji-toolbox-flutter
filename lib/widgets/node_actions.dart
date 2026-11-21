import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/note_doc.dart';
import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../i18n/app_language.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import 'name_dialog.dart';
import 'simple_sheet.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 长按才弹操作的卡片：长按到时间先给震动，等手指抬起后再弹弹层。
/// 直接在 onLongPress 里弹会出问题——弹层在手指还按着时就出现，抬手那一下正好落在
/// 遮罩上，把弹层当点击关掉，观感就是“弹出来闪一下就没了”。
class LongPressNodeCard extends StatelessWidget {
  const LongPressNodeCard({
    super.key,
    required this.onTap,
    required this.onLongPress,
    required this.borderRadius,
    required this.child,
  });

  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => HapticFeedback.mediumImpact(),
      onLongPressUp: onLongPress,
      child: InkWell(borderRadius: BorderRadius.circular(borderRadius), onTap: onTap, child: child),
    );
  }
}

/// 长按文件夹 / 便签后弹出操作：重命名、删除（删除二次确认）
/// onChanged 由页面传入，用来在处理完之后刷新列表（setState）。
Future<void> showNodeActions(
  BuildContext context, {
  required String treeId,
  required TreeNode node,
  required VoidCallback onChanged,
}) async {
  final String? picked = await showAppSheet<String>(
    context,
    title: node.displayTitle,
    children: [
      SheetRow(
        title: _s('重命名', 'Rename'),
        subtitle: node.isFolder ? _s('文件夹', 'Folder') : _s('便签', 'Note'),
        onTap: () => Navigator.of(context).pop('rename'),
      ),
      SheetRow(
        title: _s('删除', 'Delete'),
        subtitle: node.isFolder && node.count() > 1
            ? (_en
                ? 'Deletes all ${node.count() - 1} nodes inside; this cannot be undone'
                : '连同里面 ${node.count() - 1} 个节点一起删除，无法恢复')
            : _s('删除后无法恢复', 'This cannot be undone'),
        danger: true,
        onTap: () => Navigator.of(context).pop('delete'),
      ),
      if (!node.isFolder)
        SheetRow(
          title: _s('分享文件', 'Share note'),
          subtitle: _s('把标题和正文发给其它应用，不改变原文件', 'Sends the title and text to another app; the note itself is not changed'),
          onTap: () => Navigator.of(context).pop('share'),
        ),
    ],
  );
  if (!context.mounted || picked == null) {
    return;
  }

  if (picked == 'rename') {
    await _renameNode(context, treeId: treeId, node: node, onChanged: onChanged);
  } else if (picked == 'delete') {
    await _deleteNode(context, treeId: treeId, node: node, onChanged: onChanged);
  } else if (picked == 'share') {
    await _shareNode(context, node);
  }
}

/// 分享便签正文：标题 + 空行 + 正文；正文为空的便签只发标题。
/// 正文里的段落样式和图片会被剥掉，只发纯文字。
Future<void> _shareNode(BuildContext context, TreeNode node) async {
  final body = NoteDoc.fromContent(node.content).toPlainText().trim();
  final text = body.isEmpty ? node.title : '${node.title}\n\n$body';
  final ok = await ShareService.shareText(title: node.title, text: text);
  if (!context.mounted) {
    return;
  }
  if (!ok) {
    _snack(context, _s('当前设备没有可用的分享面板', 'No share sheet is available on this device'));
  }
}

Future<void> _renameNode(
  BuildContext context, {
  required String treeId,
  required TreeNode node,
  required VoidCallback onChanged,
}) async {
  final repo = TreeRepository.instance;
  final String? name = await askNameDialog(context, title: _s('重命名', 'Rename'), initial: node.title);
  if (!context.mounted || name == null) {
    return;
  }
  if (name.trim().isEmpty) {
    _snack(context, _s('名称不能为空', 'The name cannot be empty'));
    return;
  }
  final String? parentId = TreeNode.parentOf(repo.roots(treeId), node.id)?.id;
  if (repo.nodeNameExists(treeId, parentId, name, ignoreNodeId: node.id)) {
    _snack(context, _s('这一层已有同名节点，换一个名字', 'A node with this name already exists here'));
    return;
  }
  await repo.renameNode(treeId, node.id, name);
  if (!context.mounted) {
    return;
  }
  onChanged();
  _snack(context, _en ? 'Renamed to "${name.trim()}"' : '已重命名为「${name.trim()}」');
}

Future<void> _deleteNode(
  BuildContext context, {
  required String treeId,
  required TreeNode node,
  required VoidCallback onChanged,
}) async {
  final palette = paletteOf(context);
  final bool confirmed =
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: palette.sheetBg,
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          title: Text(
            node.isFolder ? _s('删除文件夹', 'Delete folder') : _s('删除便签', 'Delete note'),
            style: dialogTitleStyle(palette),
          ),
          content: Text(
            node.isFolder && node.count() > 1
                ? (_en
                    ? '"${node.title}" and all ${node.count() - 1} nodes inside it will be deleted. This cannot be undone.'
                    : '「${node.title}」及里面 ${node.count() - 1} 个节点都会被删除，无法恢复。')
                : (_en
                    ? '"${node.title}" will be deleted. This cannot be undone.'
                    : '「${node.title}」会被删除，无法恢复。'),
            style: dialogBodyStyle(palette),
          ),
          actions: [
            TextButton(
              style: dialogActionStyle(palette, color: palette.textSecondary),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(_s('取消', 'Cancel')),
            ),
            TextButton(
              style: dialogActionStyle(palette, color: palette.danger),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(_s('删除', 'Delete')),
            ),
          ],
        ),
      ) ??
      false;
  if (!context.mounted || !confirmed) {
    return;
  }
  await TreeRepository.instance.deleteNode(treeId, node.id);
  if (!context.mounted) {
    return;
  }
  onChanged();
  _snack(context, _s('已删除', 'Deleted'));
}

void _snack(BuildContext context, String message) {
  AppToast.show(context,
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
}
