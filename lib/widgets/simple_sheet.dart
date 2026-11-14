import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 底部弹层：上圆角 + 顶部拖拽条 + 标题（可省略）+ 内容
Future<T?> showAppSheet<T>(BuildContext context, {String? title, required List<Widget> children}) {
  final palette = paletteOf(context);

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: palette.sheetBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: palette.textTertiary.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          if (title != null && title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
              ),
            )
          else
            const SizedBox(height: 12),
          ...children,
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}

/// 弹层里的一个分组标签
class SheetSection extends StatelessWidget {
  const SheetSection(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Text(label, style: TextStyle(fontSize: 12, color: palette.textTertiary)),
    );
  }
}

/// 弹层里行与行之间的细分隔线（没有分组标题时用来区分条目）
class SheetGap extends StatelessWidget {
  const SheetGap({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Container(height: 1, margin: const EdgeInsets.fromLTRB(20, 0, 16, 0), color: palette.cardStroke);
  }
}

/// 弹层里的一行：左标题右副标题，可带勾选 / 箭头 / 危险色
class SheetRow extends StatelessWidget {
  const SheetRow({
    super.key,
    required this.title,
    this.subtitle,
    this.checked = false,
    this.showChevron = true,
    this.danger = false,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool checked;
  final bool showChevron;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final titleColor = danger ? palette.danger : palette.textPrimary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: titleColor),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(subtitle!, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                    ),
                ],
              ),
            ),
            if (checked)
              Icon(Icons.check, size: 18, color: palette.brandBlue)
            else if (showChevron)
              Icon(Icons.chevron_right, size: 18, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}
