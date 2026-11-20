import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../theme/app_theme.dart';
import 'note_editor_controller.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 颜色圆点的无障碍标签：中文态是「红色文字」，英文态是「Red text」
String _colorLabel(String zh) {
  if (!_en) return '$zh色文字';
  return switch (zh) {
    '红' => 'Red text',
    '橙' => 'Orange text',
    '黄' => 'Yellow text',
    '绿' => 'Green text',
    '蓝' => 'Blue text',
    '紫' => 'Purple text',
    '粉' => 'Pink text',
    _ => 'Gray text',
  };
}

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
          tooltip: _s('大标题', 'Large heading'),
          active: block.heading == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 1 ? 0 : 1)),
        ),
        textButton(
          label: 'H2',
          tooltip: _s('中标题', 'Medium heading'),
          active: block.heading == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 2 ? 0 : 2)),
        ),
        textButton(
          label: 'H3',
          tooltip: _s('小标题', 'Small heading'),
          active: block.heading == 3,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(heading: old.heading == 3 ? 0 : 3)),
        ),
        const SizedBox(width: 4),
        button(
          icon: Icons.format_bold,
          tooltip: _s('加粗', 'Bold'),
          active: inline.bold,
          onTap: () => controller.applyInline((old) => old.copyWith(bold: !old.bold)),
        ),
        button(
          icon: Icons.format_italic,
          tooltip: _s('斜体', 'Italic'),
          active: inline.italic,
          onTap: () => controller.applyInline((old) => old.copyWith(italic: !old.italic)),
        ),
        button(
          icon: Icons.format_underline,
          tooltip: _s('下划线', 'Underline'),
          active: inline.underline,
          onTap: () => controller.applyInline((old) => old.copyWith(underline: !old.underline)),
        ),
        button(
          icon: Icons.format_strikethrough,
          tooltip: _s('删除线', 'Strikethrough'),
          active: inline.strike,
          onTap: () => controller.applyInline((old) => old.copyWith(strike: !old.strike)),
        ),
        button(
          icon: Icons.format_quote,
          tooltip: _s('引用', 'Quote'),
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
          tooltip: _s('无序列表', 'Bulleted list'),
          active: block.list == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(list: old.list == 1 ? 0 : 1)),
        ),
        button(
          icon: Icons.format_list_numbered,
          tooltip: _s('有序列表', 'Numbered list'),
          active: block.list == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(list: old.list == 2 ? 0 : 2)),
        ),
        const SizedBox(width: 6),
        button(
          icon: Icons.format_align_left,
          tooltip: _s('左对齐', 'Align left'),
          active: block.align == 0,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 0)),
        ),
        button(
          icon: Icons.format_align_center,
          tooltip: _s('居中', 'Center'),
          active: block.align == 1,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 1)),
        ),
        button(
          icon: Icons.format_align_right,
          tooltip: _s('右对齐', 'Align right'),
          active: block.align == 2,
          onTap: () => controller.applyBlockStyle((old) => old.copyWith(align: 2)),
        ),
        const SizedBox(width: 4),
        button(
          icon: Icons.palette_outlined,
          tooltip: _s('文字颜色', 'Text color'),
          active: colorOpen,
          onTap: onToggleColors,
        ),
        textButton(label: _s('清除', 'Clear'), tooltip: _s('清除文字格式', 'Clear formatting'), onTap: controller.clearInline),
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
                          label: _colorLabel(item.label),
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
                      label: _s('恢复默认颜色', 'Reset color'),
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
                    label: _s('图片', 'Image'),
                    width: 64,
                    tooltip: _s('插入图片', 'Insert image'),
                    onTap: () => onInsertImage(),
                  ),
                  const SizedBox(width: 6),
                  button(
                    icon: Icons.text_fields,
                    label: _s('文字', 'Text'),
                    width: 62,
                    tooltip: _s('文字编辑', 'Text editing'),
                    active: stylesOpen,
                    onTap: onToggleStyles,
                  ),
                  const SizedBox(width: 4),
                  button(
                    icon: Icons.undo,
                    tooltip: _s('撤销', 'Undo'),
                    enabled: controller.canUndo,
                    onTap: controller.undo,
                  ),
                  button(
                    icon: Icons.redo,
                    tooltip: _s('重做', 'Redo'),
                    enabled: controller.canRedo,
                    onTap: controller.redo,
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          stylesOpen ? _s('再点「文字」收起', 'Tap “Text” to fold') : _s('再点「文字」改样式', 'Tap “Text” for styles'),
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
