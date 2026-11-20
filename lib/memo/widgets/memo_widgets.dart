import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';

/// 便签模块的通用小件：顶栏、下拉胶囊、类型色点、记录卡片、空态
class MemoTopBar extends StatelessWidget {
  const MemoTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: LanguageStore.instance.isEnglish ? 'Back' : '返回',
            icon: const Icon(Icons.arrow_back_rounded),
            color: palette.textPrimary,
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: palette.textPrimary,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// 顶栏右侧的小图标按钮
class MemoIconAction extends StatelessWidget {
  const MemoIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      color: palette.textPrimary,
      onPressed: onTap,
    );
  }
}

/// 一行里的下拉胶囊：文案 + 可选前置色点 + 下拉箭头
class MemoPill extends StatelessWidget {
  const MemoPill({
    super.key,
    required this.label,
    required this.onTap,
    this.dotColor,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final Color? dotColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.cardStroke),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (dotColor != null) ...<Widget>[
              MemoKindDot(color: dotColor!, size: 7),
              const SizedBox(width: 7),
            ],
            if (icon != null) ...<Widget>[
              Icon(icon, size: 14, color: palette.textSecondary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: palette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 类型色点
class MemoKindDot extends StatelessWidget {
  const MemoKindDot({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// 一条记录的卡片
///
/// 待办多一个左侧勾选框（点它只切完成状态，点卡片其余部分进详情）；
/// 已完成的待办文字划线、颜色降到次要层。
class MemoCard extends StatelessWidget {
  const MemoCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onToggle,
    this.dragging = false,
    this.leading,
    this.showCheck = true,
  });

  final MemoItem item;
  final VoidCallback onTap;
  final VoidCallback? onToggle;
  final bool dragging;

  /// 插在卡片最左侧的附加控件（多选态的选择圈走这里）
  final Widget? leading;

  /// 待办卡片左侧的完成圈；多选态要关掉，避免一行出现两个圆圈
  final bool showCheck;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Color kindColor = Color(item.kind.colorValue);
    final bool todo = item.kind == MemoKind.todo;
    final bool dim = todo && item.done;
    final String title = item.displayTitle;
    final String rest = item.remainder;

    return Opacity(
      opacity: dragging ? 0.92 : 1,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey<String>('memo_card_${item.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              todo || leading != null ? 10 : 14,
              11,
              14,
              11,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: dragging
                    ? palette.brandBlue.withValues(alpha: 0.55)
                    : palette.cardStroke,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (leading != null) ...<Widget>[
                  leading!,
                  const SizedBox(width: 6),
                ],
                if (todo && showCheck) ...<Widget>[
                  _TodoCheck(
                    done: item.done,
                    color: kindColor,
                    onTap: onToggle,
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // 类型圆点已去掉：卡片底部的「待办 · 18:09」「日记 · 22:07」
                          // 已经把类型说清楚了，标题前再放一颗彩色点只是重复，
                          // 而且那是全 App 唯一不在暖色板里的颜色（紫 / 金 / 蓝）。
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: dim
                                    ? palette.textTertiary
                                    : palette.textPrimary,
                                decoration: dim
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                decorationColor: palette.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (rest.isNotEmpty && !todo)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            rest,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: <Widget>[
                            Text(
                              '${item.kind.label} · ${MemoEngine.timeText(item.createdAt)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textTertiary,
                              ),
                            ),
                            if (todo && item.dueAt != null) ...<Widget>[
                              const SizedBox(width: 8),
                              Flexible(
                                child: _DueChip(
                                  due: item.dueAt!,
                                  done: item.done,
                                  color: kindColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodoCheck extends StatelessWidget {
  const _TodoCheck({required this.done, required this.color, this.onTap});

  final bool done;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          key: ValueKey<String>(done ? 'memo_check_on' : 'memo_check_off'),
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? color : Colors.transparent,
            border: Border.all(
              color: done ? color : palette.cardStroke,
              width: 1.6,
            ),
          ),
          child: done
              ? Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: AppPalette.inkOn(color),
                )
              : null,
        ),
      ),
    );
  }
}

class _DueChip extends StatelessWidget {
  const _DueChip({required this.due, required this.done, required this.color});

  final DateTime due;
  final bool done;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool overdue = !done && due.isBefore(DateTime.now());
    final Color tone = overdue
        ? palette.danger
        : (done ? palette.textTertiary : color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        MemoEngine.dueText(due),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: tone),
      ),
    );
  }
}

/// 多选态每行左侧的圆圈：未选是空心描边，选中填色并出勾
class MemoSelectDot extends StatelessWidget {
  const MemoSelectDot({super.key, required this.selected, this.color});

  final bool selected;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Color tone = color ?? palette.brandBlue;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Container(
        key: ValueKey<String>(selected ? 'memo_select_on' : 'memo_select_off'),
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? tone : Colors.transparent,
          border: Border.all(
            color: selected ? tone : palette.cardStroke,
            width: 1.6,
          ),
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 14,
                color: AppPalette.inkOn(tone),
              )
            : null,
      ),
    );
  }
}

/// 左滑删除的列表行：从右往左滑过阈值，整张卡片跟着手指移出并回调删除。
///
/// 用 [Dismissible] 而不是自己做手势，是为了让它和 ListView 的纵向滚动、
/// 长按拖动各自拿到该拿的手势；[resizeDuration] 置空表示移出后立刻从树里
/// 拿掉，避免收缩动画与「数据已删、列表重建」抢同一帧。
class MemoSwipeRow extends StatelessWidget {
  const MemoSwipeRow({
    super.key,
    required this.rowKey,
    required this.onDelete,
    required this.child,
  });

  final String rowKey;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Dismissible(
      key: ValueKey<String>('memo_swipe_$rowKey'),
      direction: DismissDirection.endToStart,
      dismissThresholds: const <DismissDirection, double>{
        DismissDirection.endToStart: 0.32,
      },
      movementDuration: const Duration(milliseconds: 180),
      resizeDuration: null,
      onDismissed: (DismissDirection _) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: palette.danger,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      child: child,
    );
  }
}

/// 空态
class MemoEmpty extends StatelessWidget {
  const MemoEmpty({
    super.key,
    required this.text,
    this.icon = Icons.edit_note_rounded,
    this.action,
  });

  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 44, 24, 24),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 44, color: palette.textTertiary),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: palette.textSecondary,
            ),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// 弹层里的一行选择项（带色点 / 勾选 / 可选副标题）
class MemoSheetChoice extends StatelessWidget {
  const MemoSheetChoice({
    super.key,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.color,
    this.checked = false,
  });

  final String label;
  final String? subtitle;
  final Color? color;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
        child: Row(
          children: <Widget>[
            if (color != null) ...<Widget>[
              MemoKindDot(color: color!, size: 8),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: checked ? FontWeight.w700 : FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (checked) Icon(Icons.check, size: 18, color: palette.brandBlue),
          ],
        ),
      ),
    );
  }
}
