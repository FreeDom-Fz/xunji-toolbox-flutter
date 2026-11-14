import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/tree_models.dart';

/// 弹簧曲线：收尾略有过冲，像被弹簧推到槽位上
const Curve _springCurve = Cubic(0.18, 1.16, 0.32, 1.0);

/// 文件夹内的行队列，长按起来可以拖动排序。
///
/// 拖动时被按住的那一行脱离队列跟着手指走，剩下各行按当前插入位置主动让出一个空位，
/// 再用各自的弹簧动画滑到新槽位；插入位置每帧按手指中心重新计算，
/// 所以手指停在半路，其它行也停在半路。
class ReorderableFileList extends StatefulWidget {
  const ReorderableFileList({
    super.key,
    required this.items,
    required this.rowExtent,
    required this.rowBuilder,
    required this.onActions,
    required this.onReorder,
    this.scrollController,
  });

  final List<TreeNode> items;

  /// 每一行占的高度（含行间距），所有行等高，让位计算才能按整数槽位走
  final double rowExtent;
  final Widget Function(BuildContext context, TreeNode node, bool lifted) rowBuilder;

  /// 长按但没拖动就抬手 → 交给页面弹重命名 / 删除
  final void Function(TreeNode node) onActions;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ScrollController? scrollController;

  @override
  State<ReorderableFileList> createState() => _ReorderableFileListState();
}

class _ReorderableFileListState extends State<ReorderableFileList> with SingleTickerProviderStateMixin {
  final GlobalKey _listKey = GlobalKey();

  int? _dragIndex;
  int? _insertIndex;
  double _dragTop = 0;
  double _grabDy = 0;

  int? _pressedIndex;
  Offset _pressedAt = Offset.zero;
  bool _movedEnough = false;

  double _rowTopOf(int index) => index * widget.rowExtent;
  void _beginDrag(int index, Offset globalPosition) {
    final box = _listKey.currentContext?.findRenderObject();
    if (box is! RenderBox) {
      return;
    }
    final localDy = box.globalToLocal(globalPosition).dy;
    final grab = (localDy - _rowTopOf(index)).clamp(4.0, widget.rowExtent - 4.0);
    setState(() {
      _dragIndex = index;
      _insertIndex = index;
      _grabDy = grab;
      _dragTop = _rowTopOf(index);
    });
  }

  void _updateDrag(Offset globalPosition) {
    final box = _listKey.currentContext?.findRenderObject();
    if (box is! RenderBox) {
      return;
    }
    final localDy = box.globalToLocal(globalPosition).dy;
    final remaining = widget.items.length - 1;
    final rawTop = localDy - _grabDy;
    // 手指中心落在第几个槽位，就是这一帧的插入位置
    final slot = ((rawTop + widget.rowExtent / 2) / widget.rowExtent).round().clamp(0, remaining);
    final top = rawTop.clamp(0.0, remaining * widget.rowExtent * 1.0);
    if (slot != _insertIndex || (top - _dragTop).abs() > 0.01) {
      setState(() {
        _insertIndex = slot;
        _dragTop = top;
      });
    } else {
      _dragTop = top;
    }
    _autoScroll(globalPosition);
  }

  /// 拖到屏幕上下边缘时，让外层的滚动跟上，不然长列表拖不过一屏
  void _autoScroll(Offset globalPosition) {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) {
      return;
    }
    final height = MediaQuery.of(context).size.height;
    final position = controller.position;
    if (globalPosition.dy < 160) {
      controller.jumpTo((controller.offset - 16).clamp(0.0, position.maxScrollExtent));
    } else if (globalPosition.dy > height - 190) {
      controller.jumpTo((controller.offset + 16).clamp(0.0, position.maxScrollExtent));
    }
  }

  void _endDrag() {
    final from = _dragIndex;
    final to = _insertIndex;
    setState(() {
      _dragIndex = null;
      _insertIndex = null;
      _pressedIndex = null;
    });
    if (from != null && to != null && from != to) {
      widget.onReorder(from, to);
    }
  }

  /// 非拖动行该站哪个槽位：把它在“剩余项”里的序号和插入位置比一下
  int _slotOf(int index) {
    final dragIndex = _dragIndex;
    final insertIndex = _insertIndex;
    if (dragIndex == null || insertIndex == null || index == dragIndex) {
      return index;
    }
    final restIndex = index > dragIndex ? index - 1 : index;
    return restIndex >= insertIndex ? restIndex + 1 : restIndex;
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    // 被拖的这一行放到 children 末位，才能压在其他行上面画
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i == _dragIndex) {
        continue;
      }
      rows.add(_positionedRow(items, i, lifted: false));
    }
    final dragIndex = _dragIndex;
    if (dragIndex != null && dragIndex < items.length) {
      rows.add(_positionedRow(items, dragIndex, lifted: true));
    }
    return SizedBox(
      height: items.length * widget.rowExtent,
      child: Stack(key: _listKey, clipBehavior: Clip.none, children: rows),
    );
  }

  Widget _positionedRow(List<TreeNode> items, int index, {required bool lifted}) {
    return AnimatedPositioned(
      key: ValueKey<String>(items[index].id),
      // 拖动中：被拖行跟手、其余行走弹簧让位；松手落下：一律平滑归位，不再回弹
      duration: lifted ? Duration.zero : Duration(milliseconds: _dragIndex != null ? 280 : 200),
      curve: _dragIndex != null ? _springCurve : Curves.easeOutCubic,
      left: lifted ? 6 : 0,
      right: lifted ? 6 : 0,
      height: widget.rowExtent,
      top: lifted ? _dragTop : _rowTopOf(_slotOf(index)),
      child: _gestureRow(items[index], index, lifted: lifted),
    );
  }

  Widget _gestureRow(TreeNode node, int index, {required bool lifted}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (details) {
        HapticFeedback.mediumImpact();
        _pressedIndex = index;
        _pressedAt = details.globalPosition;
        _movedEnough = false;
      },
      onLongPressMoveUpdate: (details) {
        if (_dragIndex == null && _pressedIndex == index) {
          if (!_movedEnough && (details.globalPosition - _pressedAt).distance < 10) {
            return;
          }
          _movedEnough = true;
          _beginDrag(index, _pressedAt);
        }
        if (_dragIndex == index) {
          _updateDrag(details.globalPosition);
        }
      },
      onLongPressUp: () {
        if (_dragIndex == index) {
          _endDrag();
          return;
        }
        final pressed = _pressedIndex;
        _pressedIndex = null;
        if (pressed == index) {
          widget.onActions(node);
        }
      },
      onLongPressCancel: () {
        _pressedIndex = null;
      },
      child: Transform.scale(scale: lifted ? 1.02 : 1.0, child: widget.rowBuilder(context, node, lifted)),
    );
  }
}
