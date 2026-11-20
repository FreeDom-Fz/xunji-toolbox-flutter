import 'dart:io';

import 'package:flutter/material.dart';

import '../data/note_doc.dart';
import '../i18n/app_language.dart';
import '../theme/app_theme.dart';
import '../util/note_meta.dart';

/// 便签的只读渲染，用来生成「以图片形式分享」的那张长图。
///
/// 和编辑器（一段一个 TextField）不同，这里不需要编辑能力，
/// 所以整篇就是一个 Column：段落用 Text.rich 复刻字号/字重/颜色/对齐，
/// 图片块用圆角 Image.file 显示。
class NoteExportCard extends StatelessWidget {
  const NoteExportCard({
    super.key,
    required this.title,
    required this.updatedAt,
    required this.doc,
    required this.palette,
  });

  final String title;
  final int updatedAt;
  final NoteDoc doc;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final en = LanguageStore.instance.isEnglish;
    final blocks = doc.blocks;
    final visible = blocks.where((b) => b.isImage || b.text.trim().isNotEmpty).toList();
    return Container(
      color: palette.surface,
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title.trim().isEmpty ? (en ? 'Untitled' : '未命名') : title,
            style: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            en
                ? '${formatNoteTimeEn(updatedAt)} | ${doc.charCount()} characters'
                : '${formatNoteTime(updatedAt)} ｜ ${doc.charCount()}字',
            style: TextStyle(fontSize: 12, color: palette.textTertiary),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < visible.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: _gapAfter(visible[i])),
              child: _buildBlock(visible[i], blocks.indexOf(visible[i])),
            ),
        ],
      ),
    );
  }

  double _gapAfter(NoteBlock block) => block.isImage ? 14 : 2;

  Widget _buildBlock(NoteBlock block, int index) {
    if (block.isImage) {
      final file = File(block.path);
      if (!file.existsSync()) {
        return Container(
          height: 90,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(12)),
          child: Text(
            LanguageStore.instance.isEnglish ? 'Image missing' : '图片已丢失',
            style: TextStyle(fontSize: 13, color: palette.textTertiary),
          ),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(file, width: double.infinity, fit: BoxFit.fitWidth),
      );
    }

    final style = block.style;
    final base = TextStyle(
      fontSize: _size(style.heading),
      fontWeight: _weight(style.heading),
      height: _height(style.heading),
      color: palette.textPrimary,
    );

    Widget text = Text.rich(_span(block, base), textAlign: _align(style.align));

    if (style.quote) {
      text = Container(
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: palette.textTertiary, width: 3)),
        ),
        child: text,
      );
    }

    final prefix = _prefix(block, index);
    return Padding(
      padding: EdgeInsets.only(left: style.indent * 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (prefix != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(prefix, style: TextStyle(fontSize: 16, height: 1.65, color: palette.textSecondary)),
            ),
          Expanded(child: text),
        ],
      ),
    );
  }

  TextSpan _span(NoteBlock block, TextStyle base) {
    final text = block.text;
    if (text.isEmpty) {
      return TextSpan(text: '', style: base);
    }
    final formats = block.formats.length == text.length
        ? block.formats
        : List<CharFmt>.filled(text.length, const CharFmt());
    final children = <TextSpan>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i == text.length || formats[i] != formats[start]) {
        final fmt = formats[start];
        children.add(TextSpan(text: text.substring(start, i), style: fmt.isEmpty ? null : _merge(base, fmt)));
        start = i;
      }
    }
    return TextSpan(style: base, children: children);
  }

  TextStyle _merge(TextStyle base, CharFmt fmt) {
    TextDecoration? decoration;
    if (fmt.underline || fmt.strike) {
      decoration = TextDecoration.combine([
        if (fmt.underline) TextDecoration.underline,
        if (fmt.strike) TextDecoration.lineThrough,
      ]);
    }
    return base.copyWith(
      fontWeight: fmt.bold ? FontWeight.w700 : base.fontWeight,
      fontStyle: fmt.italic ? FontStyle.italic : base.fontStyle,
      decoration: decoration ?? base.decoration,
      color: fmt.color != null ? Color(fmt.color!) : base.color,
    );
  }

  String? _prefix(NoteBlock block, int index) {
    final style = block.style;
    if (style.list == 1) {
      return '•';
    }
    if (style.list == 2) {
      return '${_orderedNumber(index)}.';
    }
    return null;
  }

  /// 和编辑器里一样的序号规则：往上看连续的「有序」段落，累计编号
  int _orderedNumber(int index) {
    var count = 0;
    for (var i = index; i >= 0; i--) {
      final block = doc.blocks[i];
      if (block.isImage || block.style.list != 2) {
        break;
      }
      count++;
    }
    return count;
  }

  double _size(int heading) {
    switch (heading) {
      case 1:
        return 22;
      case 2:
        return 19;
      case 3:
        return 17;
    }
    return 16;
  }

  FontWeight _weight(int heading) {
    switch (heading) {
      case 1:
      case 2:
        return FontWeight.w700;
      case 3:
        return FontWeight.w600;
    }
    return FontWeight.w400;
  }

  double _height(int heading) {
    switch (heading) {
      case 1:
        return 1.35;
      case 2:
        return 1.4;
      case 3:
        return 1.45;
    }
    return 1.65;
  }

  TextAlign _align(int align) {
    switch (align) {
      case 1:
        return TextAlign.center;
      case 2:
        return TextAlign.right;
    }
    return TextAlign.left;
  }
}
