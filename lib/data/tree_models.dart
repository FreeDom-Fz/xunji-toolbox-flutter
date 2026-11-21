import '../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 认知树的数据模型：一棵树 → 若干节点（文件夹可再嵌套文件夹 / 便签）
class TreeNode {
  TreeNode({
    required this.id,
    required this.type,
    required this.title,
    this.content = '',
    required this.createdAt,
    int? updatedAt,
    List<TreeNode>? children,
  }) : updatedAt = updatedAt ?? createdAt,
       children = children ?? <TreeNode>[];

  static const String typeFolder = 'folder';
  static const String typeFile = 'file';

  final String id;
  final String type;
  String title;
  String content;
  final int createdAt;

  /// 最后一次编辑时间（便签页标题下的「上次编辑」用它；老数据没有这个字段，回落到创建时间）
  int updatedAt;
  final List<TreeNode> children;

  bool get isFolder => type == typeFolder;

  /// 老数据里空白标题存的是「未命名」，英文态在显示处换掉
  String get displayTitle => _en && title == '未命名' ? 'Untitled' : title;

  /// 含自身在内的节点总数
  int count() {
    var total = 1;
    for (final child in children) {
      total += child.count();
    }
    return total;
  }

  /// 在当前节点下按标题模糊检索（不区分大小写）
  List<TreeNode> collectMatches(String query, {bool includeSelf = false}) {
    final q = query.toLowerCase();
    final hits = <TreeNode>[];
    if (includeSelf && title.toLowerCase().contains(q)) {
      hits.add(this);
    }
    for (final child in children) {
      if (child.title.toLowerCase().contains(q)) {
        hits.add(child);
      }
      hits.addAll(child.collectMatches(query));
    }
    return hits;
  }

  static TreeNode? find(List<TreeNode> nodes, String id) {
    for (final node in nodes) {
      if (node.id == id) {
        return node;
      }
      final inner = find(node.children, id);
      if (inner != null) {
        return inner;
      }
    }
    return null;
  }

  /// 找 id 所在的那一层容器（根层返回 null）
  static List<TreeNode>? containerOf(List<TreeNode> roots, String id) {
    for (final node in roots) {
      if (node.id == id) {
        return roots;
      }
      final inner = containerOf(node.children, id);
      if (inner != null) {
        return inner;
      }
    }
    return null;
  }

  static TreeNode? parentOf(List<TreeNode> roots, String id) {
    for (final node in roots) {
      if (node.children.any((child) => child.id == id)) {
        return node;
      }
      final inner = parentOf(node.children, id);
      if (inner != null) {
        return inner;
      }
    }
    return null;
  }

  static String formatTime(int millis) {
    final t = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'content': content,
    'created': createdAt,
    'updated': updatedAt,
    'children': children.map((child) => child.toJson()).toList(),
  };

  factory TreeNode.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['children'];
    final created = (json['created'] as num?)?.toInt() ?? 0;
    return TreeNode(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? typeFile,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      createdAt: created,
      updatedAt: (json['updated'] as num?)?.toInt() ?? created,
      children: rawChildren is List
          ? rawChildren.whereType<Map<String, dynamic>>().map(TreeNode.fromJson).toList()
          : <TreeNode>[],
    );
  }

  static String get untitled => _en ? 'Untitled' : '未命名';
}

/// 一棵树（内置树或自定义树）
class TreeItem {
  TreeItem({
    required this.id,
    required this.name,
    required this.builtin,
    required this.createdAt,
    List<TreeNode>? nodes,
  }) : nodes = nodes ?? <TreeNode>[];

  final String id;
  String name;
  final bool builtin;
  final int createdAt;
  final List<TreeNode> nodes;

  int nodeCount() {
    var total = 0;
    for (final node in nodes) {
      total += node.count();
    }
    return total;
  }

  List<TreeNode> searchTitles(String query) {
    final hits = <TreeNode>[];
    for (final node in nodes) {
      hits.addAll(node.collectMatches(query, includeSelf: true));
    }
    return hits;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'builtin': builtin,
    'createdAt': createdAt,
    'nodes': nodes.map((node) => node.toJson()).toList(),
  };

  factory TreeItem.fromJson(Map<String, dynamic> json) {
    final rawNodes = json['nodes'];
    return TreeItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      builtin: json['builtin'] as bool? ?? false,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      nodes: rawNodes is List
          ? rawNodes.whereType<Map<String, dynamic>>().map(TreeNode.fromJson).toList()
          : <TreeNode>[],
    );
  }
}
