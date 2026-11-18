import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 弹簧曲线：收尾略有过冲，像被弹簧推到槽位上
const Curve _springCurve = Cubic(0.18, 1.16, 0.32, 1.0);

/// 等高行的长按拖拽排序列表（与认知树文件夹里同一种手感）。
///
/// 拖动时被按住的那一行跟着手指走并轻微放大，其余行按当前插入位置让出空位，
/// 再用各自的弹簧动画滑到新槽位；插入位置每帧按手指中心重算。
/// 长按但没拖动就抬手，交给 [onLongPressIdle]（页面通常用它弹操作菜单）。
///
/// 与 [ReorderableListView] 的区别：行高等、不走系统拖拽浮层，所以能自定义
/// 放大比例、让位动画与拖动时的左右缩进；代价是行高必须固定。
class SpringReorderList<T> extends StatefulWidget {
  const SpringReorderList({
    super.key,
    required this.items,
    required this.idOf,
    required this.rowExtent,
    required this.rowBuilder,
    required this.onReorder,
    this.onLongPressIdle,
    this.scrollController,
    this.enabled = true,
  });

  final List<T> items;
  final String Function(T item) idOf;

  /// 每一行占的高度（含行间距），所有行等高，让位计算才能按整数槽位走
  final double rowExtent;
  final Widget Function(BuildContext context, T item, bool lifted) rowBuilder;
  final void Function(int oldIndex, int newIndex) onReorder;

  /// 长按但没拖动就抬手
  final void Function(T item)? onLongPressIdle;
  final ScrollController? scrollController;

  /// 关掉时长按不再起手拖动（多选态下继续按行就是勾选，不该再抬起一行）
  final bool enabled;

  @override
  State<SpringReorderList<T>> createState() => _SpringReorderListState<T>();
}

class _SpringReorderListState<T> extends State<SpringReorderList<T>> {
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
    final RenderObject? box = _listKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    final double localDy = box.globalToLocal(globalPosition).dy;
    final double grab = (localDy - _rowTopOf(index)).clamp(
      4.0,
      widget.rowExtent - 4.0,
    );
    setState(() {
      _dragIndex = index;
      _insertIndex = index;
      _grabDy = grab;
      _dragTop = _rowTopOf(index);
    });
  }

  void _updateDrag(Offset globalPosition) {
    final RenderObject? box = _listKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return;
    final double localDy = box.globalToLocal(globalPosition).dy;
    final int remaining = widget.items.length - 1;
    final double rawTop = localDy - _grabDy;
    final int slot = ((rawTop + widget.rowExtent / 2) / widget.rowExtent)
        .round()
        .clamp(0, remaining);
    final double top = rawTop.clamp(0.0, remaining * widget.rowExtent);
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

  /// 拖到屏幕上下边缘时让外层滚动跟上，不然长列表拖不过一屏
  void _autoScroll(Offset globalPosition) {
    final ScrollController? controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final double height = MediaQuery.of(context).size.height;
    final ScrollPosition position = controller.position;
    if (globalPosition.dy < 160) {
      controller.jumpTo(
        (controller.offset - 16).clamp(0.0, position.maxScrollExtent),
      );
    } else if (globalPosition.dy > height - 190) {
      controller.jumpTo(
        (controller.offset + 16).clamp(0.0, position.maxScrollExtent),
      );
    }
  }

  void _endDrag() {
    final int? from = _dragIndex;
    final int? to = _insertIndex;
    setState(() {
      _dragIndex = null;
      _insertIndex = null;
      _pressedIndex = null;
    });
    if (from != null && to != null && from != to) widget.onReorder(from, to);
  }

  /// 非拖动行该站哪个槽位：把它在「剩余项」里的序号和插入位置比一下
  int _slotOf(int index) {
    final int? dragIndex = _dragIndex;
    final int? insertIndex = _insertIndex;
    if (dragIndex == null || insertIndex == null || index == dragIndex) {
      return index;
    }
    final int restIndex = index > dragIndex ? index - 1 : index;
    return restIndex >= insertIndex ? restIndex + 1 : restIndex;
  }

  @override
  Widget build(BuildContext context) {
    final List<T> items = widget.items;
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (i == _dragIndex) continue;
      rows.add(_positionedRow(items, i, lifted: false));
    }
    final int? dragIndex = _dragIndex;
    if (dragIndex != null && dragIndex < items.length) {
      rows.add(_positionedRow(items, dragIndex, lifted: true));
    }
    return SizedBox(
      height: items.length * widget.rowExtent,
      child: Stack(key: _listKey, clipBehavior: Clip.none, children: rows),
    );
  }

  Widget _positionedRow(List<T> items, int index, {required bool lifted}) {
    return AnimatedPositioned(
      key: ValueKey<String>(widget.idOf(items[index])),
      duration: lifted
          ? Duration.zero
          : Duration(milliseconds: _dragIndex != null ? 280 : 200),
      curve: _dragIndex != null ? _springCurve : Curves.easeOutCubic,
      left: lifted ? 6 : 0,
      right: lifted ? 6 : 0,
      height: widget.rowExtent,
      top: lifted ? _dragTop : _rowTopOf(_slotOf(index)),
      child: _gestureRow(items[index], index, lifted: lifted),
    );
  }

  Widget _gestureRow(T item, int index, {required bool lifted}) {
    if (!widget.enabled) {
      return Transform.scale(
        scale: 1,
        child: widget.rowBuilder(context, item, lifted),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (LongPressStartDetails details) {
        HapticFeedback.mediumImpact();
        _pressedIndex = index;
        _pressedAt = details.globalPosition;
        _movedEnough = false;
      },
      onLongPressMoveUpdate: (LongPressMoveUpdateDetails details) {
        if (_dragIndex == null && _pressedIndex == index) {
          if (!_movedEnough &&
              (details.globalPosition - _pressedAt).distance < 10) {
            return;
          }
          _movedEnough = true;
          _beginDrag(index, _pressedAt);
        }
        if (_dragIndex == index) _updateDrag(details.globalPosition);
      },
      onLongPressUp: () {
        if (_dragIndex == index) {
          _endDrag();
          return;
        }
        final int? pressed = _pressedIndex;
        _pressedIndex = null;
        if (pressed == index) widget.onLongPressIdle?.call(item);
      },
      onLongPressCancel: () {
        _pressedIndex = null;
      },
      child: Transform.scale(
        scale: lifted ? 1.02 : 1.0,
        child: widget.rowBuilder(context, item, lifted),
      ),
    );
  }
}
