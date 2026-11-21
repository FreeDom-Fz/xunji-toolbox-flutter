import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/app_language.dart';
import 'tree_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 树与节点的持久化：SharedPreferences 存一份嵌套 JSON，与原生版结构一致
class TreeRepository {
  TreeRepository._();

  static final TreeRepository instance = TreeRepository._();

  /// 写盘计数。认知树自己的页面靠 setState 刷新，但首页的「最近记录」
  /// 是另一棵子树，只有仓库能告诉它「树变了」（例如删掉一篇笔记之后）。
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static const String _keyTrees = 'trees';
  static const String _keyDefaultTree = 'default_tree_id';

  SharedPreferences? _prefs;
  final List<TreeItem> _trees = [];
  String _defaultTreeId = '';

  int _seq = 0;

  List<TreeItem> get trees => List.unmodifiable(_trees);

  String get defaultTreeId => _defaultTreeId;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_keyTrees);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw);
        if (list is List) {
          for (final item in list.whereType<Map<String, dynamic>>()) {
            _trees.add(TreeItem.fromJson(item));
          }
        }
      } catch (_) {
        _trees.clear();
      }
    }
    if (_trees.isEmpty) {
      _trees.add(
        TreeItem(
          id: _newId('tree'),
          name: _s('认知树', 'Cognition tree'),
          builtin: true,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
    _defaultTreeId = _prefs!.getString(_keyDefaultTree) ?? _trees.first.id;
    if (find(_defaultTreeId) == null) {
      _defaultTreeId = _trees.first.id;
    }
    await _persist();
  }

  /// 全量恢复后重新读盘：清掉内存里的树，再按新 prefs 初始化
  Future<void> reload() async {
    _trees.clear();
    _defaultTreeId = '';
    _prefs = null;
    await init();
  }

  TreeItem? find(String id) {
    for (final tree in _trees) {
      if (tree.id == id) {
        return tree;
      }
    }
    return null;
  }

  Future<void> setDefault(String id) async {
    if (find(id) == null) {
      return;
    }
    _defaultTreeId = id;
    await _prefs?.setString(_keyDefaultTree, id);
  }

  bool nameExists(String name, {String? ignoreId}) {
    final trimmed = name.trim();
    return _trees.any(
      (tree) =>
          tree.id != ignoreId &&
          tree.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
  }

  Future<TreeItem> addTree(String name) async {
    final tree = TreeItem(
      id: _newId('tree'),
      name: name.trim(),
      builtin: false,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _trees.add(tree);
    await _persist();
    return tree;
  }

  /// 导入一棵树：节点与 id 都已经由 `parseTreeImport` 重排好，这里只负责落库
  Future<void> addImportedTree(TreeItem tree) async {
    _trees.add(tree);
    await _persist();
  }

  /// 导入时重名就往后加序号：「树名（导入）」「树名（导入 2）」…
  String uniqueTreeName(String wanted) {
    final base = wanted.trim().isEmpty ? _s('导入的树', 'Imported tree') : wanted.trim();
    if (!nameExists(base)) {
      return base;
    }
    var index = 1;
    while (true) {
      final candidate = index == 1
          ? (_en ? '$base (imported)' : '$base（导入）')
          : (_en ? '$base (imported $index)' : '$base（导入 $index）');
      if (!nameExists(candidate)) {
        return candidate;
      }
      index++;
    }
  }

  Future<void> renameTree(String id, String name) async {
    final tree = find(id);
    if (tree == null) {
      return;
    }
    tree.name = name.trim();
    await _persist();
  }

  Future<void> deleteTree(String id) async {
    _trees.removeWhere((tree) => tree.id == id);
    if (_defaultTreeId == id) {
      _defaultTreeId = _trees.isEmpty ? '' : _trees.first.id;
      if (_defaultTreeId.isNotEmpty) {
        await _prefs?.setString(_keyDefaultTree, _defaultTreeId);
      }
    }
    if (_trees.isEmpty) {
      // 永远至少留一棵内置树，避免页面没数据可看
      _trees.add(
        TreeItem(
          id: _newId('tree'),
          name: _s('认知树', 'Cognition tree'),
          builtin: true,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      _defaultTreeId = _trees.first.id;
    }
    await _persist();
  }

  List<TreeNode> roots(String treeId) => find(treeId)?.nodes ?? <TreeNode>[];

  bool nodeNameExists(
    String treeId,
    String? parentId,
    String title, {
    String? ignoreNodeId,
  }) {
    final siblings = parentId == null
        ? roots(treeId)
        : (TreeNode.find(roots(treeId), parentId)?.children ?? <TreeNode>[]);
    final trimmed = title.trim().toLowerCase();
    return siblings.any(
      (node) =>
          node.id != ignoreNodeId && node.title.trim().toLowerCase() == trimmed,
    );
  }

  Future<TreeNode> addNode(
    String treeId,
    String? parentId,
    String type,
    String title,
  ) async {
    final node = TreeNode(
      id: _newId('node'),
      type: type,
      title: title.trim(),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final siblings = parentId == null
        ? find(treeId)?.nodes
        : TreeNode.find(roots(treeId), parentId)?.children;
    if (siblings != null) {
      // 同层顺序：文件夹在前、文件在后，新建的节点插到自己那一段的末尾，
      // 免得文件被夹在两个文件夹中间
      if (node.isFolder) {
        var insertAt = 0;
        for (var i = 0; i < siblings.length; i++) {
          if (siblings[i].isFolder) {
            insertAt = i + 1;
          }
        }
        siblings.insert(insertAt, node);
      } else {
        siblings.add(node);
      }
    }
    await _persist();
    return node;
  }

  Future<void> updateFile(
    String treeId,
    String nodeId,
    String title,
    String content,
  ) async {
    final node = TreeNode.find(roots(treeId), nodeId);
    if (node == null) {
      return;
    }
    final changed = node.title != title.trim() || node.content != content;
    node.title = title.trim();
    node.content = content;
    if (changed) {
      node.updatedAt = DateTime.now().millisecondsSinceEpoch;
    }
    await _persist();
  }

  /// 便签所属的文件夹名（根层的便签返回树名）
  String folderLabelOf(String treeId, String nodeId) {
    final roots0 = roots(treeId);
    final parent = TreeNode.parentOf(roots0, nodeId);
    if (parent != null) {
      return parent.title;
    }
    return find(treeId)?.name ?? '';
  }

  /// 拖动排序：只在同层的「文件」之间换位，文件夹原位不动
  Future<void> moveFileInFolder(
    String treeId,
    String folderId,
    int oldIndex,
    int newIndex,
  ) async {
    final children = TreeNode.find(roots(treeId), folderId)?.children;
    if (children == null) {
      return;
    }
    final fileSlots = <int>[
      for (var i = 0; i < children.length; i++)
        if (!children[i].isFolder) i,
    ];
    if (oldIndex < 0 ||
        oldIndex >= fileSlots.length ||
        newIndex < 0 ||
        newIndex >= fileSlots.length ||
        oldIndex == newIndex) {
      return;
    }
    final node = children[fileSlots[oldIndex]];
    children.removeAt(fileSlots[oldIndex]);
    final remaining = <int>[
      for (var i = 0; i < children.length; i++)
        if (!children[i].isFolder) i,
    ];
    final target = newIndex >= remaining.length
        ? (remaining.isEmpty ? children.length : remaining.last + 1)
        : remaining[newIndex];
    children.insert(target, node);
    await _persist();
  }

  Future<void> renameNode(String treeId, String nodeId, String title) async {
    final node = TreeNode.find(roots(treeId), nodeId);
    if (node == null) {
      return;
    }
    node.title = title.trim();
    await _persist();
  }

  Future<void> deleteNode(String treeId, String nodeId) async {
    final container = TreeNode.containerOf(roots(treeId), nodeId);
    container?.removeWhere((node) => node.id == nodeId);
    await _persist();
  }

  String _newId(String prefix) {
    _seq++;
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$_seq';
  }

  Future<void> _persist() async {
    final prefs = _prefs;
    if (prefs == null) {
      return;
    }
    final raw = jsonEncode(_trees.map((tree) => tree.toJson()).toList());
    await prefs.setString(_keyTrees, raw);
    await prefs.setString(_keyDefaultTree, _defaultTreeId);
    revision.value++;
  }
}
