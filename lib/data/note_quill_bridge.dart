import 'package:flutter_quill/quill_delta.dart';

import 'note_doc.dart';

/// 整篇富文本编辑器（flutter_quill）与本地存储格式（NoteDoc 块 JSON）之间的桥。
///
/// 存储格式刻意保持不变：编辑器换成整篇 Quill 只影响「怎么编辑」，
/// 落盘仍然是 `#xunji:doc:2:` + 块 JSON，老便签一条都不用迁移。
/// 每张便签打开时把块 JSON 转成 Delta 交给 Quill，改动时再转回块 JSON。
const String kNoteImageEmbedType = 'note_image';

/// 行内样式 → Quill 的 attributes
Map<String, dynamic> inlineAttrsOf(CharFmt fmt) {
  final attrs = <String, dynamic>{};
  if (fmt.bold) attrs['bold'] = true;
  if (fmt.italic) attrs['italic'] = true;
  if (fmt.underline) attrs['underline'] = true;
  if (fmt.strike) attrs['strike'] = true;
  if (fmt.color != null) attrs['color'] = colorToHex(fmt.color!);
  return attrs;
}

/// Quill 的 attributes → 行内样式
CharFmt charFmtFromAttrs(Map<String, dynamic>? attrs) {
  if (attrs == null || attrs.isEmpty) {
    return const CharFmt();
  }
  return CharFmt(
    bold: attrs['bold'] == true,
    italic: attrs['italic'] == true,
    underline: attrs['underline'] == true,
    strike: attrs['strike'] == true,
    color: hexToColor(attrs['color']),
  );
}

/// 段落样式 → Quill 的段落 attributes
Map<String, dynamic> blockAttrsOf(NoteBlockStyle style) {
  final attrs = <String, dynamic>{};
  if (style.heading > 0) attrs['header'] = style.heading;
  if (style.align == 1) attrs['align'] = 'center';
  if (style.align == 2) attrs['align'] = 'right';
  if (style.list == 1) attrs['list'] = 'bullet';
  if (style.list == 2) attrs['list'] = 'ordered';
  if (style.indent > 0) attrs['indent'] = style.indent;
  if (style.quote) attrs['blockquote'] = true;
  return attrs;
}

/// Quill 的段落 attributes → 段落样式
NoteBlockStyle blockStyleFromAttrs(Map<String, dynamic>? attrs) {
  if (attrs == null || attrs.isEmpty) {
    return const NoteBlockStyle();
  }
  var align = 0;
  if (attrs['align'] == 'center') {
    align = 1;
  } else if (attrs['align'] == 'right') {
    align = 2;
  }
  var list = 0;
  if (attrs['list'] == 'bullet') {
    list = 1;
  } else if (attrs['list'] == 'ordered') {
    list = 2;
  }
  final rawHeader = attrs['header'];
  final heading = rawHeader is num ? rawHeader.toInt().clamp(0, 6) : 0;
  final rawIndent = attrs['indent'];
  final indent = rawIndent is num ? rawIndent.toInt().clamp(0, 3) : 0;
  return NoteBlockStyle(heading: heading, align: align, list: list, indent: indent, quote: attrs['blockquote'] == true);
}

String colorToHex(int argb) {
  final rgb = argb & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

int? hexToColor(Object? raw) {
  if (raw is! String) {
    return null;
  }
  var text = raw.trim();
  if (text.startsWith('#')) {
    text = text.substring(1);
  }
  if (text.length == 3) {
    text = text.split('').map((c) => '$c$c').join();
  }
  if (text.length != 6) {
    return null;
  }
  final value = int.tryParse(text, radix: 16);
  if (value == null) {
    return null;
  }
  return 0xFF000000 | value;
}

/// 块 JSON → Quill Delta。每段末尾一定有换行，图片块是单独的 embed + 换行。
Delta deltaFromNoteDoc(NoteDoc doc) {
  final delta = Delta();
  for (final block in doc.blocks) {
    if (block.isImage) {
      delta.insert({kNoteImageEmbedType: block.path});
      delta.insert('\n');
      continue;
    }
    final text = block.text;
    if (text.isEmpty) {
      final lineAttrs = blockAttrsOf(block.style);
      delta.insert('\n', lineAttrs.isEmpty ? null : lineAttrs);
      continue;
    }
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i < text.length && formatAt(block, i) == formatAt(block, start)) {
        continue;
      }
      final runText = text.substring(start, i);
      final runAttrs = inlineAttrsOf(formatAt(block, start));
      delta.insert(runText, runAttrs.isEmpty ? null : runAttrs);
      start = i;
    }
    final lineAttrs = blockAttrsOf(block.style);
    delta.insert('\n', lineAttrs.isEmpty ? null : lineAttrs);
  }
  if (delta.toList().isEmpty) {
    delta.insert('\n');
  }
  return delta;
}

/// 越界取值时兜底成默认样式，避免 formats 和 text 长度不一致直接崩
CharFmt formatAt(NoteBlock block, int index) {
  if (index < 0 || index >= block.formats.length) {
    return const CharFmt();
  }
  return block.formats[index];
}

/// Quill Delta → 块 JSON
NoteDoc noteDocFromDelta(Delta delta) {
  final blocks = <NoteBlock>[];
  final buffer = StringBuffer();
  final formats = <CharFmt>[];
  // 图片 embed 后面紧跟的那个换行是这一行的结尾，不能再算成一个空段落
  var skipNextNewline = false;

  for (final op in delta.toList()) {
    final data = op.data;
    if (data is Map) {
      final value = data[kNoteImageEmbedType];
      if (value is String && value.isNotEmpty) {
        blocks.add(NoteBlock.image(value));
      }
      skipNextNewline = true;
      continue;
    }
    if (data is! String || data.isEmpty) {
      continue;
    }
    final attrs = op.attributes == null ? null : Map<String, dynamic>.from(op.attributes as Map);
    for (var i = 0; i < data.length; i++) {
      final ch = data[i];
      if (ch == '\n') {
        if (skipNextNewline) {
          skipNextNewline = false;
          continue;
        }
        blocks.add(
          NoteBlock.paragraph(
            text: buffer.toString(),
            formats: List<CharFmt>.of(formats),
            style: blockStyleFromAttrs(attrs),
          ),
        );
        buffer.clear();
        formats.clear();
      } else {
        buffer.write(ch);
        formats.add(charFmtFromAttrs(attrs));
      }
    }
  }
  if (buffer.isNotEmpty) {
    blocks.add(NoteBlock.paragraph(text: buffer.toString(), formats: formats));
  }
  if (blocks.isEmpty) {
    blocks.add(NoteBlock.paragraph());
  }
  return NoteDoc(blocks: blocks);
}
