import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/note_doc.dart';
import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import 'name_dialog.dart';
import 'simple_sheet.dart';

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
    title: node.title,
    children: [
      SheetRow(title: '重命名', subtitle: node.isFolder ? '文件夹' : '便签', onTap: () => Navigator.of(context).pop('rename')),
      SheetRow(
        title: '删除',
        subtitle: node.isFolder && node.count() > 1 ? '连同里面 ${node.count() - 1} 个节点一起删除，无法恢复' : '删除后无法恢复',
        danger: true,
        onTap: () => Navigator.of(context).pop('delete'),
      ),
      if (!node.isFolder)
        SheetRow(title: '分享文件', subtitle: '把标题和正文发给其它应用，不改变原文件', onTap: () => Navigator.of(context).pop('share')),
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
    _snack(context, '当前设备没有可用的分享面板');
  }
}

Future<void> _renameNode(
  BuildContext context, {
  required String treeId,
  required TreeNode node,
  required VoidCallback onChanged,
}) async {
  final repo = TreeRepository.instance;
  final String? name = await askNameDialog(context, title: '重命名', initial: node.title);
  if (!context.mounted || name == null) {
    return;
  }
  if (name.trim().isEmpty) {
    _snack(context, '名称不能为空');
    return;
  }
  final String? parentId = TreeNode.parentOf(repo.roots(treeId), node.id)?.id;
  if (repo.nodeNameExists(treeId, parentId, name, ignoreNodeId: node.id)) {
    _snack(context, '这一层已有同名节点，换一个名字');
    return;
  }
  await repo.renameNode(treeId, node.id, name);
  if (!context.mounted) {
    return;
  }
  onChanged();
  _snack(context, '已重命名为「${name.trim()}」');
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
          title: Text(node.isFolder ? '删除文件夹' : '删除便签', style: dialogTitleStyle(palette)),
          content: Text(
            node.isFolder && node.count() > 1
                ? '「${node.title}」及里面 ${node.count() - 1} 个节点都会被删除，无法恢复。'
                : '「${node.title}」会被删除，无法恢复。',
            style: dialogBodyStyle(palette),
          ),
          actions: [
            TextButton(
              style: dialogActionStyle(palette, color: palette.textSecondary),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              style: dialogActionStyle(palette, color: palette.danger),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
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
  _snack(context, '已删除');
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
}
