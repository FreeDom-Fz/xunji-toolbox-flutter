import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/tree_models.dart';
import '../i18n/app_language.dart';
import '../theme/app_theme.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 思维导图视图：同一棵树换一种渲染方式（不改底层数据）
/// - 文件夹 = 可折叠父节点，点一下展开 / 收起
/// - 文件 = 叶子节点，点一下打开便签内容
/// - 连线由 CustomPainter 画，布局是「分层 + 子树居中」的常规树形排布
class MindMapView extends StatefulWidget {
  const MindMapView({super.key, required this.rootTitle, required this.nodes, required this.onOpenNode});

  /// 根节点文字：认知树主页传树名，文件夹页传当前文件夹名
  final String rootTitle;
  final List<TreeNode> nodes;

  /// 点节点主体时回调：文件夹由页面决定进文件夹页，文件进便签详情
  final void Function(TreeNode node) onOpenNode;

  @override
  State<MindMapView> createState() => _MindMapViewState();
}

const double _nodeW = 132;
const double _nodeH = 42;
const double _hGap = 36;
const double _vGap = 10;
const double _pad = 22;

class _MindMapViewState extends State<MindMapView> {
  /// 收起状态的节点 id（默认全部展开）
  final Set<String> _folded = <String>{};
  final TransformationController _controller = TransformationController();
  Size? _lastViewport;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    if (widget.nodes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 60),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.account_tree_outlined, size: 52, color: palette.textTertiary.withValues(alpha: 0.6)),
              const SizedBox(height: 14),
              Text(
                _s('还没有任何节点', 'No nodes yet'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                _s('切回目录模式，点右下角「新建」先建一个文件夹或便签', 'Switch back to list view and tap "New" at the bottom right to add a folder or a note'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.6),
              ),
            ],
          ),
        ),
      );
    }

    final root = _buildRoot();
    _place(root, _pad, _pad);
    final Size canvas = Size(_maxRight(root) + _pad, _pad * 2 + root.subtreeH);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 进来先把整张图缩到屏幕宽度内，免得一屏只看到根节点
        WidgetsBinding.instance.addPostFrameCallback((_) => _fit(constraints, canvas));
        return InteractiveViewer(
          transformationController: _controller,
          constrained: false,
          minScale: 0.3,
          maxScale: 3.5,
          // 无限边界：整张画布随便拖，像 Obsidian 关系图谱那样不受限
          boundaryMargin: const EdgeInsets.all(double.infinity),
          child: SizedBox(
            width: canvas.width,
            height: canvas.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _EdgePainter(edges: _collectEdges(root), color: palette.brandBlue.withValues(alpha: 0.45)),
                  ),
                ),
                for (final laid in _flatten(root)) _nodeWidget(laid, palette),
              ],
            ),
          ),
        );
      },
    );
  }

  void _fit(BoxConstraints constraints, Size canvas) {
    final Size viewport = Size(constraints.maxWidth, constraints.maxHeight);
    if (viewport.width <= 0 || viewport.height <= 0) {
      return;
    }
    // 只在真正进入视图 / 屏幕尺寸变化时入屏一次；之后展开收起、拖动都由手势决定，不再抢镜头
    if (_lastViewport == viewport) {
      return;
    }
    _lastViewport = viewport;
    // 默认整张图入屏（看重结构优先）；真有很深的树才退到 0.5 下限，用户可双指放大
    final double fitScale = (viewport.width - 16) / canvas.width;
    final double scale = math.min(1.0, math.max(0.5, fitScale));
    final double tx = math.max(8.0, (viewport.width - canvas.width * scale) / 2);
    final double ty = math.max(8.0, (viewport.height - canvas.height * scale) / 2);
    _controller.value = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
  }

  // ---------- 布局 ----------

  /// 同一层里文件夹排前面、文件排在后面，组内保持原有顺序
  List<TreeNode> _foldersFirst(List<TreeNode> nodes) {
    return <TreeNode>[...nodes.where((node) => node.isFolder), ...nodes.where((node) => !node.isFolder)];
  }

  _LayoutNode _buildRoot() {
    final root = _LayoutNode(node: null, depth: 0, title: widget.rootTitle, isFolder: true, isRoot: true);
    // 根节点文字是树名，比节点标题长，给它更宽的一格，免得被截成「Cognitio…」
    root.width = 176;
    final collapsed = _folded.contains('__root');
    final children = collapsed ? <TreeNode>[] : _foldersFirst(widget.nodes);
    root.childCount = widget.nodes.length;
    for (final child in children) {
      root.children.add(_buildNode(child, 1));
    }
    _measure(root);
    return root;
  }

  _LayoutNode _buildNode(TreeNode node, int depth) {
    final laid = _LayoutNode(node: node, depth: depth, title: node.displayTitle, isFolder: node.isFolder, isRoot: false);
    laid.childCount = node.children.length;
    final collapsed = _folded.contains(node.id);
    if (!collapsed) {
      for (final child in _foldersFirst(node.children)) {
        laid.children.add(_buildNode(child, depth + 1));
      }
    }
    _measure(laid);
    return laid;
  }

  void _measure(_LayoutNode n) {
    if (n.children.isEmpty) {
      n.subtreeH = _nodeH;
      return;
    }
    var total = 0.0;
    for (final child in n.children) {
      total += child.subtreeH;
    }
    n.subtreeH = total + _vGap * (n.children.length - 1);
  }

  void _place(_LayoutNode n, double top, double left) {
    n.x = left;
    n.y = top + n.subtreeH / 2 - _nodeH / 2;
    var childTop = top;
    for (final child in n.children) {
      _place(child, childTop, n.x + n.width + _hGap);
      childTop += child.subtreeH + _vGap;
    }
  }

  /// 整棵树最右缘（节点宽度可不同，根节点那一格更宽）
  double _maxRight(_LayoutNode n) {
    var right = n.x + n.width;
    for (final child in n.children) {
      right = math.max(right, _maxRight(child));
    }
    return right;
  }

  List<_LayoutNode> _flatten(_LayoutNode n) {
    final list = <_LayoutNode>[n];
    for (final child in n.children) {
      list.addAll(_flatten(child));
    }
    return list;
  }

  List<_Edge> _collectEdges(_LayoutNode n) {
    final edges = <_Edge>[];
    for (final child in n.children) {
      final Offset from = Offset(n.x + n.width, n.y + _nodeH / 2);
      final Offset to = Offset(child.x, child.y + _nodeH / 2);
      edges.add(_Edge(from, to));
      edges.addAll(_collectEdges(child));
    }
    return edges;
  }

  // ---------- 节点绘制 ----------

  Widget _nodeWidget(_LayoutNode laid, AppPalette palette) {
    final bool root = laid.isRoot;
    final bool folder = laid.isFolder;
    final Color bg = root ? palette.brandBlue : palette.surface;
    final Color ink = AppPalette.inkOn(bg);
    final Color fg = root ? ink : palette.textPrimary;
    final Color sub = root ? ink.withValues(alpha: 0.8) : palette.textTertiary;

    return Positioned(
      left: laid.x,
      top: laid.y,
      width: laid.width,
      height: _nodeH,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _onTapBody(laid),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: root ? palette.brandBlue : palette.cardStroke),
            ),
            child: Row(
              children: [
                Icon(
                  root ? Icons.account_tree_rounded : (folder ? Icons.folder_rounded : Icons.sticky_note_2_outlined),
                  size: 17,
                  color: root ? ink : palette.brandBlueDark,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    laid.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: root || folder ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                if (laid.childCount > 0)
                  // 右侧箭头是独立的折叠热区：点这里只展开/收起，不进入文件夹
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _toggleFold(laid),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 10, 2, 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isFolded(laid)) Text('${laid.childCount}', style: TextStyle(fontSize: 11, color: sub)),
                          Icon(_isFolded(laid) ? Icons.chevron_right : Icons.expand_more, size: 16, color: sub),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isFolded(_LayoutNode laid) => _folded.contains(laid.node?.id ?? '__root');

  void _toggleFold(_LayoutNode laid) {
    final String key = laid.node?.id ?? '__root';
    setState(() {
      if (!_folded.remove(key)) {
        _folded.add(key);
      }
    });
  }

  /// 点卡片主体：根节点等同于收起 / 展开，文件夹进文件夹页，文件进便签页
  void _onTapBody(_LayoutNode laid) {
    if (laid.isRoot) {
      _toggleFold(laid);
      return;
    }
    final node = laid.node;
    if (node != null) {
      widget.onOpenNode(node);
    }
  }
}

class _LayoutNode {
  _LayoutNode({
    required this.node,
    required this.depth,
    required this.title,
    required this.isFolder,
    required this.isRoot,
  });

  final TreeNode? node;
  final int depth;
  final String title;
  final bool isFolder;
  final bool isRoot;
  final List<_LayoutNode> children = [];

  /// 数据层面有几个子节点（用来在收起时显示数量）
  int childCount = 0;
  double x = 0;
  double y = 0;
  double width = _nodeW;
  double subtreeH = _nodeH;
}

class _Edge {
  const _Edge(this.from, this.to);

  final Offset from;
  final Offset to;
}

class _EdgePainter extends CustomPainter {
  _EdgePainter({required this.edges, required this.color});

  final List<_Edge> edges;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final edge in edges) {
      final Path path = Path()..moveTo(edge.from.dx, edge.from.dy);
      final double dx = (edge.to.dx - edge.from.dx) / 2;
      path.cubicTo(edge.from.dx + dx, edge.from.dy, edge.to.dx - dx, edge.to.dy, edge.to.dx, edge.to.dy);
      canvas.drawPath(path, paint);
      // 末端加个小圆点，视觉上把线接到节点边上
      canvas.drawCircle(edge.to, 2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.edges.length != edges.length;
}
