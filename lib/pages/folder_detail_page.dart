import 'dart:async';

import 'package:flutter/material.dart';

import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../i18n/app_language.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/mind_map_view.dart';
import '../widgets/name_dialog.dart';
import '../widgets/node_actions.dart';
import '../widgets/reorderable_file_list.dart';
import '../widgets/simple_sheet.dart';
import 'file_detail_page.dart';

/// 文件夹详情：上半子文件夹横向轮播、下半文件列表
class FolderDetailPage extends StatefulWidget {
  const FolderDetailPage({super.key, required this.treeId, required this.folderId, this.initialMindmap = false});

  final String treeId;
  final String folderId;

  /// 从脑图里点进来时保持脑图模式，免得来回切
  final bool initialMindmap;

  @override
  State<FolderDetailPage> createState() => _FolderDetailPageState();
}

class _FolderDetailPageState extends State<FolderDetailPage> {
  final TreeRepository _repo = TreeRepository.instance;

  bool _emptyDialogShown = false;
  late bool _mindmap = widget.initialMindmap;
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  TreeNode? get _folder => TreeNode.find(_repo.roots(widget.treeId), widget.folderId);

  bool get _en => LanguageStore.instance.isEnglish;

  String _s(String zh, String en) => _en ? en : zh;

  @override
  void initState() {
    super.initState();
    // 空目录进来给一次引导，只弹一次；脑图里点进来的不打断画布
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _mindmap) {
        return;
      }
      final folder = _folder;
      if (folder != null && folder.children.isEmpty && !_emptyDialogShown) {
        _emptyDialogShown = true;
        _showEmptyGuide();
      }
    });
  }

  void _snack(String message) {
    AppToast.show(context,
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final folder = _folder;

    if (folder == null) {
      return Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(palette, _s('文件夹', 'Folder')),
              Expanded(
                child: Center(
                  child: Text(_s('这个文件夹已经不在了', 'This folder no longer exists'),
                      style: TextStyle(color: palette.textSecondary)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final subFolders = folder.children.where((node) => node.isFolder).toList();
    final files = folder.children.where((node) => !node.isFolder).toList();
    final isEmpty = folder.children.isEmpty;

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(palette, folder.title),
            Expanded(
              child: _mindmap
                  ? MindMapView(rootTitle: folder.title, nodes: folder.children, onOpenNode: _openFromMindmap)
                  : (isEmpty ? _buildEmptyState(palette) : _buildBody(palette, subFolders, files)),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateSheet,
        backgroundColor: palette.brandBlue,
        foregroundColor: AppPalette.inkOn(palette.brandBlue),
        icon: const Icon(Icons.add),
        label: Text(_s('新建', 'New')),
      ),
    );
  }

  void _toggleView() {
    setState(() => _mindmap = !_mindmap);
    // 从脑图切回目录、且这一层还是空的：补一次新建引导
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _mindmap) {
        return;
      }
      final folder = _folder;
      if (folder != null && folder.children.isEmpty && !_emptyDialogShown) {
        _emptyDialogShown = true;
        _showEmptyGuide();
      }
    });
  }

  Widget _buildTopBar(AppPalette palette, String title) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: _s('返回上一级', 'Back'),
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
          ),
          IconButton(
            onPressed: _toggleView,
            tooltip: _mindmap ? _s('目录模式', 'List view') : _s('脑图模式', 'Mind map'),
            icon: Icon(_mindmap ? Icons.view_list_rounded : Icons.hub_outlined, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            onPressed: _backToTreeHome,
            tooltip: _s('回到主页', 'Home'),
            icon: Icon(Icons.home_outlined, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  /// 清掉所有文件夹页，直接回到认知树主页
  void _backToTreeHome() {
    Navigator.of(context).popUntil((route) => route.settings.name == '/cognition');
  }

  Widget _buildBody(AppPalette palette, List<TreeNode> subFolders, List<TreeNode> files) {
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subFolders.isNotEmpty) ...[
            Text(_s('子文件夹', 'Subfolders'), style: TextStyle(fontSize: 13, color: palette.textTertiary)),
            const SizedBox(height: 8),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: subFolders.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) => _folderTile(subFolders[index], palette),
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (files.isNotEmpty) ...[
            Text(_s('文件', 'Notes'), style: TextStyle(fontSize: 13, color: palette.textTertiary)),
            const SizedBox(height: 8),
            // 长按起来拖动可换顺序：其余行让出空位再用弹簧滑过去
            ReorderableFileList(
              items: files,
              rowExtent: _fileRowExtent,
              scrollController: _scroll,
              rowBuilder: (context, node, lifted) => _fileCard(node, palette, lifted: lifted),
              onActions: _nodeActions,
              onReorder: _reorderFiles,
            ),
          ],
        ],
      ),
    );
  }

  /// 文件行固定高度：60 卡片 + 10 行距，让位算法按整数槽位算
  static const double _fileRowExtent = 74;

  void _reorderFiles(int oldIndex, int newIndex) {
    // 先就地换位让这一帧的顺序就对上，落盘在后面异步完成
    unawaited(_repo.moveFileInFolder(widget.treeId, widget.folderId, oldIndex, newIndex));
    setState(() {});
  }

  Widget _folderTile(TreeNode node, AppPalette palette) {
    return SizedBox(
      width: 144,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: LongPressNodeCard(
          borderRadius: 16,
          onTap: () => _openFolder(node),
          onLongPress: () => _nodeActions(node),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.cardStroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.folder_rounded, size: 18, color: palette.brandBlueDark),
                ),
                const Spacer(),
                Text(
                  node.displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: palette.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(TreeNode.formatTime(node.createdAt), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fileCard(TreeNode node, AppPalette palette, {bool lifted = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surface,
        elevation: lifted ? 10 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openFile(node),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: lifted ? palette.brandBlue.withValues(alpha: 0.5) : palette.cardStroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(11)),
                  child: Icon(Icons.sticky_note_2_outlined, size: 20, color: palette.brandBlueDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    node.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                ),
                const SizedBox(width: 10),
                Text(TreeNode.formatTime(node.createdAt), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppPalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_rounded, size: 52, color: palette.textTertiary.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(
              _s('这一层还是空的', 'This level is empty'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              _s('点右下角「新建」，给这个文件夹加点内容', 'Tap "New" at the bottom right to add something here'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEmptyGuide() async {
    final palette = paletteOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ConstrainedBox(
        // 三个中文按钮要在一行排开：宽度不足时 AlertDialog 会把 actions 折成竖排
        constraints: const BoxConstraints(minWidth: 300),
        child: AlertDialog(
          backgroundColor: palette.sheetBg,
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          title: Text(_s('这里还是空的', 'This folder is empty'), style: dialogTitleStyle(palette)),
          content: Text(
            _s(
              '可以先建一个文件夹整理下一层，或者直接写一份纯文本便签。',
              'Start a folder for the next level, or write a plain text note right away.',
            ),
            style: dialogBodyStyle(palette),
          ),
          actions: [
            // 用 Row 强制三个按钮并排（OverflowBar 在窄屏会折成竖排）
            Row(
              children: [
                TextButton(
                  style: dialogActionStyle(palette),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _createChild(TreeNode.typeFile);
                  },
                  child: Text(_s('新建文件', 'New note')),
                ),
                const Spacer(),
                TextButton(
                  style: dialogActionStyle(palette, color: palette.textSecondary),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(_s('以后再说', 'Later')),
                ),
                const Spacer(),
                TextButton(
                  style: dialogActionStyle(palette),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _createChild(TreeNode.typeFolder);
                  },
                  child: Text(_s('新建文件夹', 'New folder')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateSheet() async {
    await showAppSheet(
      context,
      title: _s('新建', 'New'),
      children: [
        SheetRow(
          title: _s('新建文件夹', 'New folder'),
          onTap: () {
            Navigator.of(context).pop();
            _createChild(TreeNode.typeFolder);
          },
        ),
        SheetRow(
          title: _s('新建文件', 'New note'),
          subtitle: _s('纯文本便签', 'Plain text note'),
          onTap: () {
            Navigator.of(context).pop();
            _createChild(TreeNode.typeFile);
          },
        ),
      ],
    );
  }

  Future<void> _createChild(String type) async {
    final name = await askNameDialog(
      context,
      title: type == TreeNode.typeFolder ? _s('新建文件夹', 'New folder') : _s('新建文件', 'New note'),
    );
    if (!mounted || name == null) {
      return;
    }
    if (name.trim().isEmpty) {
      _snack(_s('名称不能为空', 'The name cannot be empty'));
      return;
    }
    if (_repo.nodeNameExists(widget.treeId, widget.folderId, name)) {
      _snack(_s('这一层已有同名节点，换一个名字', 'A node with this name already exists here'));
      return;
    }
    final TreeNode node = await _repo.addNode(widget.treeId, widget.folderId, type, name);
    if (!mounted) {
      return;
    }
    setState(() {});
    if (node.isFolder) {
      _snack(_s('文件夹已创建', 'Folder created'));
      return;
    }
    // 新建的便签是空白的，停在这一页等于让用户再点一次才写得了字。
    await _openFile(node);
  }

  Future<void> _nodeActions(TreeNode node) async {
    await showNodeActions(
      context,
      treeId: widget.treeId,
      node: node,
      onChanged: () {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  Future<void> _openFolder(TreeNode node, {bool keepMindmap = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FolderDetailPage(treeId: widget.treeId, folderId: node.id, initialMindmap: keepMindmap),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  /// 脑图里点节点：文件夹继续进下一层（沿用脑图模式），文件进便签
  Future<void> _openFromMindmap(TreeNode node) async {
    if (node.isFolder) {
      await _openFolder(node, keepMindmap: true);
    } else {
      await _openFile(node);
    }
  }

  Future<void> _openFile(TreeNode node) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FileDetailPage(treeId: widget.treeId, nodeId: node.id),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }
}
