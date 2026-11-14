import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../data/note_quill_bridge.dart';
import '../theme/app_theme.dart';

/// 正文行高倍数。列表符号的行盒、正文行盒都按它算，符号才能和正文对齐。
const double kBodyLineHeight = 1.65;

/// 列表符号位宽度：段落左边缘 → 正文左边缘的距离。
/// 两位序号（10.）也要放得下，所以留得比符号本身宽一些。
const double kListMarkerWidth = 26;

/// 列表每缩进一级向右挪的距离
const double kListIndentStep = 16;

/// 正文样式（字号 16 / 行高 1.65）
TextStyle noteBodyStyle(AppPalette palette) =>
    TextStyle(fontSize: 16, height: kBodyLineHeight, color: palette.textPrimary);

/// 标题样式：列表符号要按段落实际的标题级别取字号，否则符号会落在另一个高度上
TextStyle noteHeadingStyle(int level, AppPalette palette) => switch (level) {
  1 => TextStyle(fontSize: 22, height: 1.35, fontWeight: FontWeight.w700, color: palette.textPrimary),
  2 => TextStyle(fontSize: 19, height: 1.4, fontWeight: FontWeight.w700, color: palette.textPrimary),
  3 => TextStyle(fontSize: 17, height: 1.45, fontWeight: FontWeight.w600, color: palette.textPrimary),
  _ => noteBodyStyle(palette),
};

/// 编辑器整套块样式。字号、行高、段落间距、引用竖线都在这里，
/// 改视觉只动这个文件，不碰编辑器逻辑。
q.DefaultStyles noteDefaultStyles(AppPalette palette) {
  const horizontal = q.HorizontalSpacing(0, 0);
  final zero = q.VerticalSpacing.zero;
  final body = noteBodyStyle(palette);

  return q.DefaultStyles(
    paragraph: q.DefaultTextBlockStyle(body, horizontal, zero, zero, null),
    h1: q.DefaultTextBlockStyle(noteHeadingStyle(1, palette), horizontal, const q.VerticalSpacing(12, 2), zero, null),
    h2: q.DefaultTextBlockStyle(noteHeadingStyle(2, palette), horizontal, const q.VerticalSpacing(10, 2), zero, null),
    h3: q.DefaultTextBlockStyle(noteHeadingStyle(3, palette), horizontal, const q.VerticalSpacing(8, 2), zero, null),
    quote: q.DefaultTextBlockStyle(
      TextStyle(fontSize: 16, height: kBodyLineHeight, color: palette.textSecondary),
      horizontal,
      const q.VerticalSpacing(4, 4),
      const q.VerticalSpacing(6, 2),
      BoxDecoration(
        border: Border(left: BorderSide(color: palette.textTertiary, width: 3)),
      ),
    ),
    lists: q.DefaultListBlockStyle(
      body,
      horizontal,
      const q.VerticalSpacing(2, 0),
      zero,
      null,
      null,
      indentWidthBuilder: noteListIndentWidth,
      // 符号位宽度固定，正文每一行的左边缘才在同一条竖线上
      numberPointWidthBuilder: (fontSize, count) => kListMarkerWidth,
    ),
    placeHolder: q.DefaultTextBlockStyle(
      TextStyle(fontSize: 16, height: kBodyLineHeight, color: palette.textTertiary),
      horizontal,
      zero,
      zero,
      null,
    ),
    // 符号不再走这份样式（由 buildNoteListLeading 自绘），留着只作兜底。
    // config.style 取自这里，所以行高必须和正文一致（1.65）。
    leading: q.DefaultTextBlockStyle(body, horizontal, zero, zero, null),
  );
}

/// 列表的左侧留白：符号位宽度 + 每级缩进。
q.HorizontalSpacing noteListIndentWidth(
  q.Block block,
  BuildContext context,
  int count,
  q.LeadingBlockNumberPointWidth numberPointWidth,
) {
  final indent = block.style.attributes[q.Attribute.indent.key]?.value;
  final extra = indent is int ? indent * kListIndentStep : 0.0;
  return q.HorizontalSpacing(kListMarkerWidth + extra, 0);
}

/// 段落实际用的文字样式：标题级别、引用都会换字号／颜色，
/// 符号必须跟正文同一号字，才能对得上基线。
TextStyle _lineTextStyle(q.Node node, AppPalette palette) {
  final style = blockStyleFromAttrs({for (final entry in node.style.attributes.entries) entry.key: entry.value.value});
  if (style.heading > 0) {
    return noteHeadingStyle(style.heading, palette);
  }
  if (style.quote) {
    return TextStyle(fontSize: 16, height: kBodyLineHeight, color: palette.textSecondary);
  }
  return noteBodyStyle(palette);
}

/// 量出一段文字「从行盒顶端到字母基线」的距离。
///
/// 关键点：正文和符号必须用同一次测量。字号、系统字体放大倍数（textScaler）、
/// 字体回退链（汉字用 CJK 字库、数字可能用西文字库，两者 ascent 不同）
/// 任何一项不同，按行盒居中去摆都会偏——真机把系统字体调大以后偏得最明显。
double _baselineOffset(TextStyle style, String sample, TextScaler textScaler) {
  final painter = TextPainter(
    text: TextSpan(text: sample, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.dispose();
  return baseline;
}

/// 列表符号自己画（无序的圆点 / 有序的「1.」）。
///
/// flutter_quill 给符号区的约束是 `maxHeight: 整段高度`（自动换行成三行就给三行合计），
/// 所以任何「按父高度居中」的写法都会把符号居中到整段中间——多行段落里就落在两行之间。
/// 这里先用 `Align(topEnd)` 放松父约束、再套一个固定「一行高」的盒子把符号锁在第一行；
/// 盒子里不再用垂直居中，而是把符号按**实测基线**平移到位（见 [_baselineOffset]）。
Widget? buildNoteListLeading(
  q.Node node,
  q.LeadingConfig config,
  AppPalette palette, {
  required TextScaler textScaler,
}) {
  final attribute = config.attribute;
  final isOrdered = attribute == q.Attribute.ol;
  final isUnordered = attribute == q.Attribute.ul;
  if (!isOrdered && !isUnordered) {
    return null;
  }

  final style = _lineTextStyle(node, palette);
  final scaledFontSize = textScaler.scale(style.fontSize ?? 16);
  final lineHeight = scaledFontSize * (style.height ?? kBodyLineHeight);
  // 正文首行基线：用同一个 style 和一个汉字量，字体回退链和正文一致
  final bodyBaseline = _baselineOffset(style, '国', textScaler);
  final width = config.width ?? kListMarkerWidth;

  Widget marker;

  if (isOrdered) {
    final text = '${config.getIndexNumberByIndent}.';
    final markerBaseline = _baselineOffset(style, text, textScaler);
    // 用 CustomPaint 直接画，不走 Text 组件：Text 会继承主题的 leadingDistribution
    // 等字段，实际落笔位置和上面量的基线对不上（真机实测偏高 2dp 左右）
    marker = Positioned(right: 5, top: bodyBaseline - markerBaseline, child: _paintedText(text, style, textScaler));
  } else {
    // 圆点直径 5dp，圆心压在汉字的视觉中线（基线往上约 0.36 em）
    const dot = 5.0;
    marker = Positioned(
      right: 5,
      top: bodyBaseline - scaledFontSize * 0.36 - dot / 2,
      child: Container(
        width: dot,
        height: dot,
        decoration: BoxDecoration(shape: BoxShape.circle, color: palette.textPrimary),
      ),
    );
  }

  return SizedBox(
    width: width,
    child: Align(
      alignment: AlignmentDirectional.topEnd,
      child: SizedBox(
        width: width,
        height: lineHeight,
        child: Stack(clipBehavior: Clip.none, children: [marker]),
      ),
    ),
  );
}

/// 把一段文字按「测量时的那套参数」直接画出来，不受环境 DefaultTextStyle 影响
Widget _paintedText(String text, TextStyle style, TextScaler textScaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  return CustomPaint(size: Size(painter.width, painter.height), painter: _SingleTextPainter(painter));
}

class _SingleTextPainter extends CustomPainter {
  _SingleTextPainter(this.painter);

  final TextPainter painter;

  @override
  void paint(Canvas canvas, Size size) => painter.paint(canvas, Offset.zero);

  @override
  bool shouldRepaint(_SingleTextPainter oldDelegate) =>
      oldDelegate.painter.text != painter.text || oldDelegate.painter.textScaler != painter.textScaler;
}
