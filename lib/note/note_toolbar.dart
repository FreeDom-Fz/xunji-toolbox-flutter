import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'note_editor_controller.dart';

/// 键盘上方的编辑工具条。
///
/// 底部一排固定两个入口（图片插入、文字编辑），点「文字」展开上面两排格式按钮；
/// 右边是撤销/重做，改错了能退回去。
/// 格式按钮固定成两排、一行放得下，不横滑，避免右侧按钮被裁掉。
class NoteToolbar extends StatelessWidget {
  const NoteToolbar({
    super.key,
    required this.palette,
    required this.controller,
    required this.onInsertImage,
    required this.stylesOpen,
    required this.onToggleStyles,
    required this.colorOpen,
    required this.onToggleColors,
  });

  final AppPalette palette;
  final NoteEditorController controller;
  final Future<void> Function() onInsertImage;
  final bool stylesOpen;
  final VoidCallback onToggleStyles;
  final bool colorOpen;
  final VoidCallback onToggleColors;

  static const List<({String label, int color})> textColors = [
    (label: '红', color: 0xFFC0392B),
    (label: '橙', color: 0xFFD2691E),
    (label: '黄', color: 0xFFB78A00),
    (label: '绿', color: 0xFF2E8B57),
    (label: '蓝', color: 0xFF2F6BD8),
    (label: '紫', color: 0xFF7C5CD6),
    (label: '粉', color: 0xFFC8497E),
    (label: '灰', color: 0xFF7A8089),
  ];

  @override
  Widget build(BuildContext context) {
    // 光标挪到别的段落、选中范围变了，高亮跟着变
    return AnimatedBuilder(animation: controller, builder: (context, _) => _buildBar(context));
  }

  Widget _buildBar(BuildContext context) {
    final inline = controller.currentInline;
    final block = controller.currentBlockStyle;

    Widget button({
      required IconData icon,
      String? label,
      required VoidCallback onTap,
      bool active = false,
      bool enabled = true,
      String? tooltip,
      double width = 38,
    }) {
      final color = !enabled ? palette.textTertiary : (active ? palette.brandBlue : palette.textSecondary);
      return Semantics(
        button: true,
        label: tooltip ?? label ?? '',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: enabled ? onTap : null,
          child: Container(
            width: width,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? palette.iconTileBg : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: color),
                if (label != null) ...[
                  const SizedBox(width: 2),
                  Text(
                    label,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    Widget textButton({
      required String label,
      required VoidCallback onTap,
      bool active = false,
      String? tooltip,
      double width = 42,
    }) {
      final color = active ? palette.brandBlue : palette.textSecondary;
      return Semantics(
        button: true,
        label: tooltip ?? label,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            width: width,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? palette.iconTileBg : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ),
      );
    }

    // 第一排：标题级别 + 行内样式 + 引用
    final styleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        textButton(
          label: 'H1',
          tooltip: '大标题',
          active: block.heading == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 1 ? 0 : 1)),
        ),
        textButton(
          label: 'H2',
          tooltip: '中标题',
          active: block.heading == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 2 ? 0 : 2)),
        ),
        textButton(
          label: 'H3',
          tooltip: '小标题',
          active: block.heading == 3,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 3 ? 0 : 3)),
        ),
        const SizedBox(width: 4),
        button(
          icon: Icons.format_bold,
          tooltip: '加粗',
          active: inline.bold,
          onTap: () => controller.applyInline((old) => old.copyWith(bold: !old.bold)),
        ),
        button(
          icon: Icons.format_italic,
          tooltip: '斜体',
          active: inline.italic,
          onTap: () => controller.applyInline((old) => old.copyWith(italic: !old.italic)),
        ),
        button(
          icon: Icons.format_underline,
          tooltip: '下划线',
          active: inline.underline,
          onTap: () => controller.applyInline((old) => old.copyWith(underline: !old.underline)),
        ),
        button(
          icon: Icons.format_strikethrough,
          tooltip: '删除线',
          active: inline.strike,
          onTap: () => controller.applyInline((old) => old.copyWith(strike: !old.strike)),
        ),
        button(
          icon: Icons.format_quote,
          tooltip: '引用',
          active: block.quote,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(quote: !old.quote)),
        ),
      ],
    );

    // 第二排：列表 + 缩进 + 对齐 + 颜色 + 清除
    final blockRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          icon: Icons.format_list_bulleted,
          tooltip: '无序列表',
          active: block.list == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(list: old.list == 1 ? 0 : 1)),
        ),
        button(
          icon: Icons.format_list_numbered,
          tooltip: '有序列表',
          active: block.list == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(list: old.list == 2 ? 0 : 2)),
        ),
        const SizedBox(width: 6),
        button(
          icon: Icons.format_align_left,
          tooltip: '左对齐',
          active: block.align == 0,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 0)),
        ),
        button(
          icon: Icons.format_align_center,
          tooltip: '居中',
          active: block.align == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 1)),
        ),
        button(
          icon: Icons.format_align_right,
          tooltip: '右对齐',
          active: block.align == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 2)),
        ),
        const SizedBox(width: 4),
        button(icon: Icons.palette_outlined, tooltip: '文字颜色', active: colorOpen, onTap: onToggleColors),
        textButton(label: '清除', tooltip: '清除文字格式', onTap: controller.clearInline),
      ],
    );

    return Container(
      color: palette.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (colorOpen)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final item in textColors)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        child: Semantics(
                          button: true,
                          label: '${item.label}色文字',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              controller.applyInline((old) => old.copyWith(color: item.color));
                              onToggleColors();
                            },
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(item.color),
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Semantics(
                      button: true,
                      label: '恢复默认颜色',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          controller.applyInline((old) => old.copyWith(clearColor: true));
                          onToggleColors();
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: palette.surfaceContainer,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.cardStroke),
                          ),
                          child: Icon(Icons.format_color_reset, size: 16, color: palette.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (stylesOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                // 一行放不下时等比缩一点，绝不让按钮跑到屏幕外
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(fit: BoxFit.scaleDown, child: styleRow),
                    FittedBox(fit: BoxFit.scaleDown, child: blockRow),
                  ],
                ),
              ),
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  button(
                    icon: Icons.image_outlined,
                    label: '图片',
                    width: 60,
                    tooltip: '插入图片',
                    onTap: () => onInsertImage(),
                  ),
                  const SizedBox(width: 6),
                  button(
                    icon: Icons.text_fields,
                    label: '文字',
                    width: 60,
                    tooltip: '文字编辑',
                    active: stylesOpen,
                    onTap: onToggleStyles,
                  ),
                  const SizedBox(width: 4),
                  button(icon: Icons.undo, tooltip: '撤销', enabled: controller.canUndo, onTap: controller.undo),
                  button(icon: Icons.redo, tooltip: '重做', enabled: controller.canRedo, onTap: controller.redo),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          stylesOpen ? '再点「文字」收起' : '再点「文字」改样式',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: palette.textTertiary),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
