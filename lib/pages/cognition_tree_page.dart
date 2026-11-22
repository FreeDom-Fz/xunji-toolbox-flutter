import 'package:flutter/material.dart';

import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../data/tree_transfer.dart';
import '../i18n/app_language.dart';
import '../services/transfer_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/mind_map_view.dart';
import '../widgets/name_dialog.dart';
import '../widgets/node_actions.dart';
import '../widgets/simple_sheet.dart';
import 'file_detail_page.dart';
import 'folder_detail_page.dart';

/// 认知树主页：顶栏（返回 / 树名 / 功能选项 / 设置）+ 搜索栏 + 卡片流
class CognitionTreePage extends StatefulWidget {
  const CognitionTreePage({super.key, this.initialTreeId});

  /// 从首页「最近记录」、记录页时间线这类横向入口点进来时带上的树 id。
  ///
  /// 以前这些入口只把「认知树」模块名传下去，页面一律落到默认树，于是
  /// 第二棵树里写的笔记点开看到的是默认树的内容。为空时才落默认树。
  final String? initialTreeId;

  @override
  State<CognitionTreePage> createState() => _CognitionTreePageState();
}

class _CognitionTreePageState extends State<CognitionTreePage> {
  final TreeRepository _repo = TreeRepository.instance;
  final TextEditingController _search = TextEditingController();

  late String _treeId = _initialTreeId();

  /// 带了有效树 id 就用它，否则落默认树；树被删掉时也不能空指针
  String _initialTreeId() {
    final String? wanted = widget.initialTreeId;
    if (wanted != null && wanted.isNotEmpty) {
      final TreeItem? hit = _repo.find(wanted);
      if (hit != null) {
        return hit.id;
      }
    }
    return _repo.find(_repo.defaultTreeId)?.id ?? _repo.trees.first.id;
  }

  String _query = '';
  bool _mindmap = false;

  TreeItem get _tree => _repo.find(_treeId) ?? _repo.trees.first;

  bool get _en => LanguageStore.instance.isEnglish;

  String _s(String zh, String en) => _en ? en : zh;

  /// 内置树的落盘名是中文，英文界面只在显示处换掉，不动存量数据
  String _nameOf(TreeItem tree) =>
      _en && tree.builtin && tree.name == '认知树' ? 'Cognition tree' : tree.name;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(palette),
            if (!_mindmap) _buildSearchBar(palette),
            Expanded(
              child: _mindmap
                  ? MindMapView(
                      rootTitle: _nameOf(_tree),
                      nodes: _tree.nodes,
                      onOpenNode: (node) => _openNode(node, keepMindmap: true),
                    )
                  : _buildContent(palette),
            ),
          ],
        ),
      ),
      floatingActionButton: _mindmap
          ? null
          : FloatingActionButton.extended(
              onPressed: _showCreateSheet,
              backgroundColor: palette.brandBlue,
              foregroundColor: AppPalette.inkOn(palette.brandBlue),
              icon: const Icon(Icons.add),
              label: Text(_s('新建', 'New')),
            ),
    );
  }

  Widget _buildTopBar(AppPalette palette) {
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
              _nameOf(_tree),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          PopupMenuButton<String>(
            key: const ValueKey<String>('tree_menu'),
            tooltip: _s('树管理', 'Tree options'),
            padding: EdgeInsets.zero,
            position: PopupMenuPosition.under,
            icon: Icon(Icons.more_horiz, size: 22, color: palette.textPrimary),
            onSelected: _onTreeMenuSelected,
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              _menuItem(
                value: 'create',
                icon: Icons.account_tree_outlined,
                label: _s('创建新的树', 'Create a new tree'),
              ),
              _menuItem(
                value: 'switch',
                icon: Icons.swap_horiz_rounded,
                label: _s('切换已有树', 'Switch tree'),
              ),
              const PopupMenuDivider(height: 8),
              _menuItem(
                value: 'export',
                icon: Icons.ios_share_rounded,
                label: _s('导出这棵树', 'Export this tree'),
              ),
              _menuItem(
                value: 'import',
                icon: Icons.file_download_outlined,
                label: _s('导入树文件', 'Import a tree file'),
              ),
              const PopupMenuDivider(height: 8),
              _menuItem(
                value: 'default',
                icon: Icons.star_outline_rounded,
                label: _s('设为默认进入的树', 'Set as the default tree'),
              ),
              _menuItem(
                value: 'rename',
                icon: Icons.drive_file_rename_outline_rounded,
                label: _s('重命名当前树', 'Rename this tree'),
              ),
              _menuItem(
                value: 'delete',
                icon: Icons.delete_outline_rounded,
                label: _s('删除当前树', 'Delete this tree'),
                danger: true,
              ),
            ],
          ),
          IconButton(
            onPressed: () => setState(() => _mindmap = !_mindmap),
            tooltip: _mindmap ? _s('目录模式', 'List view') : _s('脑图模式', 'Mind map'),
            icon: Icon(
              _mindmap ? Icons.view_list_rounded : Icons.hub_outlined,
              size: 22,
              color: palette.textPrimary,
            ),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildSearchBar(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: palette.searchBarBg,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(Icons.search, size: 18, color: palette.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (value) => setState(() => _query = value.trim()),
                style: TextStyle(fontSize: 14, color: palette.textPrimary),
                cursorColor: palette.brandBlue,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: _s('搜索当前树内的标题', 'Search titles in this tree'),
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty)
              IconButton(
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
                tooltip: _s('清空', 'Clear'),
                icon: Icon(Icons.close, size: 16, color: palette.textTertiary),
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 40,
                ),
                padding: EdgeInsets.zero,
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  /// 同层里文件夹排前面、文件排在后面，组内保持原有顺序
  List<TreeNode> _foldersFirst(List<TreeNode> nodes) {
    return <TreeNode>[
      ...nodes.where((node) => node.isFolder),
      ...nodes.where((node) => !node.isFolder),
    ];
  }

  Widget _buildContent(AppPalette palette) {
    final nodes = _query.isEmpty ? _tree.nodes : _tree.searchTitles(_query);
    if (nodes.isEmpty) {
      final searching = _query.isNotEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                searching ? Icons.search_off : Icons.account_tree_outlined,
                size: 52,
                color: palette.textTertiary.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 14),
              Text(
                searching ? _s('没有匹配的标题', 'No matching titles') : _s('还没有任何节点', 'No nodes yet'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                searching
                    ? (_en ? 'Nothing matches in "${_nameOf(_tree)}"' : '「${_tree.name}」内无结果')
                    : _s('点右下角「新建」', 'Tap "New" at the bottom right'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final shown = _query.isEmpty ? _foldersFirst(nodes) : nodes;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      itemCount: shown.length,
      itemBuilder: (context, index) => _nodeCard(shown[index], palette),
    );
  }

  Widget _nodeCard(TreeNode node, AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: LongPressNodeCard(
          borderRadius: 16,
          onTap: () => _openNode(node),
          onLongPress: () => _nodeActions(node),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.cardStroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: palette.iconTileBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    node.isFolder
                        ? Icons.folder_rounded
                        : Icons.sticky_note_2_outlined,
                    size: 19,
                    color: palette.brandBlueDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    node.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  TreeNode.formatTime(node.createdAt),
                  style: TextStyle(fontSize: 12, color: palette.textTertiary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _nodeActions(TreeNode node) async {
    await showNodeActions(
      context,
      treeId: _treeId,
      node: node,
      onChanged: () {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  Future<void> _openNode(TreeNode node, {bool keepMindmap = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => node.isFolder
            ? FolderDetailPage(
                treeId: _treeId,
                folderId: node.id,
                initialMindmap: keepMindmap,
              )
            : FileDetailPage(treeId: _treeId, nodeId: node.id),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  // ---------- 弹层 ----------

  /// 顶栏只有一个「⋯」，七件事都在这一个菜单里。
  ///
  /// 原来拆成两个入口：⋯ 管创建/切换/导入/导出，齿轮管默认树/重命名/删除，
  /// 两者都是「树级」操作，点进去还得先判断自己在哪一层。iOS 的 nav bar
  /// trailing 本来也不该并排两个功能入口，收成一个菜单，危险项压最后标红。
  PopupMenuItem<String> _menuItem({
    required String value,
    required IconData icon,
    required String label,
    bool danger = false,
  }) {
    final AppPalette palette = paletteOf(context);
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: <Widget>[
          Icon(
            icon,
            size: 18,
            color: danger ? palette.danger : palette.textSecondary,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: danger ? FontWeight.w600 : FontWeight.w500,
              color: danger ? palette.danger : palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onTreeMenuSelected(String value) async {
    switch (value) {
      case 'create':
        await _createTree();
      case 'switch':
        await _showSwitchSheet();
      case 'export':
        await _exportCurrentTree();
      case 'import':
        await _importTree();
      case 'default':
        await _showSwitchSheet(forDefault: true);
      case 'rename':
        await _renameTree();
      case 'delete':
        await _deleteTree(paletteOf(context));
    }
  }

  // ---------- 导入 / 导出 ----------

  /// 导出：先问要不要带图片，再打包成 JSON 交给系统分享面板
  Future<void> _exportCurrentTree() async {
    final includeImages = await showAppSheet<bool>(
      context,
      title: _en ? 'Export "${_nameOf(_tree)}"' : '导出「${_tree.name}」',
      children: [
        SheetRow(
          title: _s('带图片一起走', 'Include images'),
          subtitle: _s(
            '正文里的图片内嵌进文件，换台设备打开也看得见（文件会变大）',
            'Images in the notes are embedded in the file, so they open on another device too (the file gets larger)',
          ),
          onTap: () => Navigator.of(context).pop(true),
        ),
        const SheetGap(),
        SheetRow(
          title: _s('只导文字', 'Text only'),
          subtitle: _s('不打包图片，文件小很多', 'No images are packed in; the file is much smaller'),
          onTap: () => Navigator.of(context).pop(false),
        ),
      ],
    );
    if (includeImages == null || !mounted) {
      return;
    }

    TreeExportResult result;
    try {
      result = await _runWithBusy(
        _s('正在打包这棵树…', 'Packing this tree…'),
        () => buildTreeExport(
          _tree,
          includeImages: includeImages,
          nameOverride: _en ? _nameOf(_tree) : null,
        ),
      );
    } on TreeTransferException catch (error) {
      if (mounted) {
        _snack(error.message);
      }
      return;
    } catch (error) {
      if (mounted) {
        _snack(_en ? 'Export failed: $error' : '导出失败了：$error');
      }
      return;
    }
    if (!mounted) {
      return;
    }

    final savedPath = await TransferService.shareTreeJson(
      json: result.json,
      fileName: result.fileName,
    );
    if (!mounted) {
      return;
    }
    final missingCount = result.stats.missingImages;
    final missing = missingCount > 0
        ? (_en
            ? ' · $missingCount ${missingCount == 1 ? 'image is' : 'images are'} missing on this device'
            : '，其中 $missingCount 张图在这台设备上已经找不到')
        : '';
    if (savedPath == null) {
      _snack(_s('文件已经生成，但分享面板没打开', 'The file was created, but the share sheet did not open'));
    } else {
      _snack(
        '${_en ? 'Exported' : '已导出'} ${result.stats.describe()} · ${result.stats.describeImages()}$missing',
      );
    }
  }

  /// 导入：拉系统文件选择器 → 解析 → 作为一棵新树加进来并切过去
  Future<void> _importTree() async {
    final picked = await TransferService.pickTreeFile();
    if (!mounted || picked == null) {
      return;
    }
    final raw = picked['content'] ?? '';
    if (raw.isEmpty) {
      _snack(_s('这个文件是空的', 'This file is empty'));
      return;
    }

    TreeImportResult result;
    try {
      result = await _runWithBusy(
        _s('正在导入…', 'Importing…'),
        () =>
            parseTreeImport(raw, saveImage: TransferService.saveImportedImage),
      );
    } on TreeTransferException catch (error) {
      if (mounted) {
        _snack(error.message);
      }
      return;
    } catch (error) {
      if (mounted) {
        _snack(_en ? 'Import failed: $error' : '导入失败了：$error');
      }
      return;
    }
    if (!mounted) {
      return;
    }

    result.tree.name = _repo.uniqueTreeName(result.tree.name);
    await _repo.addImportedTree(result.tree);
    if (!mounted) {
      return;
    }
    setState(() {
      _treeId = result.tree.id;
      _query = '';
      _search.clear();
    });
    _snack(
      _en
          ? 'Imported "${result.tree.name}": ${result.stats.describe()}'
          : '已导入「${result.tree.name}」：${result.stats.describe()}',
    );
  }

  /// 干活期间压着一个不可取消的进度层，用 DialogRoute 句柄精确移除，
  /// 避免 pop 到别的页面上
  Future<T> _runWithBusy<T>(String message, Future<T> Function() task) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.22),
      builder: (_) => _BusyDialog(message: message),
    );
    navigator.push(route);
    try {
      return await task();
    } finally {
      if (route.isActive) {
        navigator.removeRoute(route);
      }
    }
  }

  Future<void> _showSwitchSheet({bool forDefault = false}) async {
    await showAppSheet(
      context,
      title: forDefault ? _s('默认进入的树', 'Default tree') : _s('切换已创建的树', 'Switch tree'),
      children: [
        for (final tree in _repo.trees)
          SheetRow(
            title: _nameOf(tree),
            subtitle: tree.builtin ? _s('系统内置', 'Built-in') : _s('自定义树', 'Custom tree'),
            checked: forDefault
                ? tree.id == _repo.defaultTreeId
                : tree.id == _treeId,
            showChevron: false,
            onTap: () async {
              Navigator.of(context).pop();
              if (forDefault) {
                await _repo.setDefault(tree.id);
                _snack(
                  _en
                      ? 'Default tree set to "${_nameOf(tree)}"'
                      : '默认进入的树已设为「${tree.name}」',
                );
                if (mounted) {
                  setState(() {});
                }
              } else {
                if (mounted) {
                  setState(() {
                    _treeId = tree.id;
                    _query = '';
                    _search.clear();
                  });
                }
              }
            },
          ),
      ],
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
            _createNode(TreeNode.typeFolder);
          },
        ),
        SheetRow(
          title: _s('新建文件', 'New note'),
          subtitle: _s('纯文本便签', 'Plain text note'),
          onTap: () {
            Navigator.of(context).pop();
            _createNode(TreeNode.typeFile);
          },
        ),
      ],
    );
  }

  // ---------- 数据操作 ----------

  Future<void> _createTree() async {
    final name = await _askName(_s('新建认知树', 'New cognition tree'));
    if (name == null) {
      return;
    }
    if (name.trim().isEmpty) {
      _snack(_s('名称不能为空', 'The name cannot be empty'));
      return;
    }
    if (_repo.nameExists(name)) {
      _snack(_s('已有同名的树，换一个名字', 'A tree with this name already exists'));
      return;
    }
    final tree = await _repo.addTree(name);
    if (!mounted) {
      return;
    }
    setState(() {
      _treeId = tree.id;
      _query = '';
      _search.clear();
    });
    _snack(_en ? 'Created and switched to "${tree.name}"' : '已创建并切换到「${tree.name}」');
  }

  Future<void> _renameTree() async {
    final name = await _askName(_s('重命名认知树', 'Rename cognition tree'), initial: _tree.name);
    if (name == null) {
      return;
    }
    if (name.trim().isEmpty) {
      _snack(_s('名称不能为空', 'The name cannot be empty'));
      return;
    }
    if (_repo.nameExists(name, ignoreId: _treeId)) {
      _snack(_s('已有同名的树，换一个名字', 'A tree with this name already exists'));
      return;
    }
    await _repo.renameTree(_treeId, name);
    if (mounted) {
      setState(() {});
      _snack(_en ? 'Renamed to "${name.trim()}"' : '已重命名为「${name.trim()}」');
    }
  }

  Future<void> _deleteTree(AppPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.sheetBg,
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        title: Text(_s('删除认知树', 'Delete cognition tree'), style: dialogTitleStyle(palette)),
        content: Text(
          _en
              ? 'All folders and notes under "${_nameOf(_tree)}" will be deleted. This cannot be undone.'
              : '「${_tree.name}」及其下面的所有文件夹与便签都会被删除，无法恢复。',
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
    );
    if (confirmed != true) {
      return;
    }
    await _repo.deleteTree(_treeId);
    if (!mounted) {
      return;
    }
    setState(() {
      _treeId = _repo.find(_repo.defaultTreeId)?.id ?? _repo.trees.first.id;
      _query = '';
      _search.clear();
    });
    _snack(_s('已删除', 'Deleted'));
  }

  Future<void> _createNode(String type) async {
    final name = await _askName(
      type == TreeNode.typeFolder ? _s('新建文件夹', 'New folder') : _s('新建文件', 'New note'),
    );
    if (name == null) {
      return;
    }
    if (name.trim().isEmpty) {
      _snack(_s('名称不能为空', 'The name cannot be empty'));
      return;
    }
    if (_repo.nodeNameExists(_treeId, null, name)) {
      _snack(_s('这一层已有同名节点，换一个名字', 'A node with this name already exists here'));
      return;
    }
    final TreeNode node = await _repo.addNode(_treeId, null, type, name);
    if (!mounted) {
      return;
    }
    setState(() {});
    if (node.isFolder) {
      _snack(_s('文件夹已创建', 'Folder created'));
      return;
    }
    // 新建的便签是空白的，停在这一页等于让用户再点一次才写得了字。
    // 文件夹相反：建完就停在这里，不需要跳进去。
    await _openNode(node);
  }

  Future<String?> _askName(String title, {String initial = ''}) {
    return askNameDialog(context, title: title, initial: initial);
  }
}

/// 导出 / 导入时压在屏幕中间的进度提示
class _BusyDialog extends StatelessWidget {
  const _BusyDialog({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Dialog(
      backgroundColor: palette.sheetBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: SizedBox(
        width: 240,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.brandBlue,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(fontSize: 14, color: palette.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
