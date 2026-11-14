import 'dart:convert';

import '../util/note_meta.dart';

/// 便签正文的数据模型：正文不再是纯字符串，而是一串「段落块 / 图片块」。
///
/// 存在 `TreeNode.content` 里时前面会带一个标记前缀，读的时候：
/// 带前缀 → 按块解析；不带前缀 → 当成老版纯文本便签，按换行拆成普通段落。
/// 这样老数据不用迁移，也不会被新格式影响。
const String kNoteDocPrefix = '#xunji:doc:2:';

/// 单个字符（更准确说是单段文字）的字符级样式
class CharFmt {
  const CharFmt({this.bold = false, this.italic = false, this.underline = false, this.strike = false, this.color});

  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;
  final int? color;

  bool get isEmpty => !bold && !italic && !underline && !strike && color == null;

  CharFmt copyWith({bool? bold, bool? italic, bool? underline, bool? strike, int? color, bool clearColor = false}) {
    return CharFmt(
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      strike: strike ?? this.strike,
      color: clearColor ? null : (color ?? this.color),
    );
  }

  int get flags => (bold ? 1 : 0) | (italic ? 2 : 0) | (underline ? 4 : 0) | (strike ? 8 : 0);

  static CharFmt fromFlags(int flags, int? color) {
    return CharFmt(
      bold: flags & 1 != 0,
      italic: flags & 2 != 0,
      underline: flags & 4 != 0,
      strike: flags & 8 != 0,
      color: color,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CharFmt &&
        other.bold == bold &&
        other.italic == italic &&
        other.underline == underline &&
        other.strike == strike &&
        other.color == color;
  }

  @override
  int get hashCode => Object.hash(bold, italic, underline, strike, color);
}

/// 段落级样式：标题层级、对齐、列表、缩进、引用
class NoteBlockStyle {
  const NoteBlockStyle({this.heading = 0, this.align = 0, this.list = 0, this.indent = 0, this.quote = false});

  /// 0 = 正文，1..3 = H1..H3
  final int heading;

  /// 0 左、1 居中、2 右
  final int align;

  /// 0 无、1 无序、2 有序
  final int list;

  /// 0..3
  final int indent;

  final bool quote;

  bool get isPlain => heading == 0 && align == 0 && list == 0 && indent == 0 && !quote;

  NoteBlockStyle copyWith({int? heading, int? align, int? list, int? indent, bool? quote}) {
    return NoteBlockStyle(
      heading: heading ?? this.heading,
      align: align ?? this.align,
      list: list ?? this.list,
      indent: indent ?? this.indent,
      quote: quote ?? this.quote,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (heading != 0) map['h'] = heading;
    if (align != 0) map['a'] = align;
    if (list != 0) map['l'] = list;
    if (indent != 0) map['i'] = indent;
    if (quote) map['q'] = 1;
    return map;
  }

  static NoteBlockStyle fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const NoteBlockStyle();
    }
    return NoteBlockStyle(
      heading: (json['h'] as num?)?.toInt() ?? 0,
      align: (json['a'] as num?)?.toInt() ?? 0,
      list: (json['l'] as num?)?.toInt() ?? 0,
      indent: (json['i'] as num?)?.toInt() ?? 0,
      quote: (json['q'] as num?)?.toInt() == 1,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NoteBlockStyle &&
        other.heading == heading &&
        other.align == align &&
        other.list == list &&
        other.indent == indent &&
        other.quote == quote;
  }

  @override
  int get hashCode => Object.hash(heading, align, list, indent, quote);
}

/// 正文里的一个块：普通段落，或者一张图片
class NoteBlock {
  NoteBlock.paragraph({this.text = '', List<CharFmt>? formats, this.style = const NoteBlockStyle()})
    : formats = formats ?? const <CharFmt>[],
      path = '';

  NoteBlock.image(this.path) : text = '', formats = const <CharFmt>[], style = const NoteBlockStyle();

  String text;

  /// 与 text 等长，每个字符一份样式
  List<CharFmt> formats;
  NoteBlockStyle style;

  /// 图片块用
  String path;

  bool get isImage => path.isNotEmpty;

  Map<String, dynamic> toJson() {
    if (isImage) {
      return {'t': 'i', 'p': path};
    }
    if (formats.length != text.length) {
      // 手写构造 / 老数据可能没给够份数，缺的一律当普通文字，别让序列化崩
      final fixed = List<CharFmt>.filled(text.length, const CharFmt());
      final keep = formats.length < text.length ? formats.length : text.length;
      for (var i = 0; i < keep; i++) {
        fixed[i] = formats[i];
      }
      formats = fixed;
    }
    final runs = <List<dynamic>>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      final end = i == text.length || formats[i] != formats[start];
      if (end) {
        if (!formats[start].isEmpty) {
          runs.add([start, i - start, formats[start].flags, formats[start].color]);
        }
        start = i;
      }
    }
    return {'t': 'p', 'x': text, if (!style.isPlain) 's': style.toJson(), if (runs.isNotEmpty) 'r': runs};
  }

  static NoteBlock fromJson(Map<String, dynamic> json) {
    final type = json['t'] as String? ?? 'p';
    if (type == 'i') {
      return NoteBlock.image(json['p'] as String? ?? '');
    }
    final text = json['x'] as String? ?? '';
    final formats = List<CharFmt>.filled(text.length, const CharFmt());
    final rawRuns = json['r'];
    if (rawRuns is List) {
      for (final run in rawRuns) {
        if (run is! List || run.length < 3) {
          continue;
        }
        final start = (run[0] as num?)?.toInt() ?? 0;
        final length = (run[1] as num?)?.toInt() ?? 0;
        final flags = (run[2] as num?)?.toInt() ?? 0;
        final color = run.length > 3 ? (run[3] as num?)?.toInt() : null;
        final fmt = CharFmt.fromFlags(flags, color);
        final end = (start + length).clamp(0, text.length);
        for (var i = start; i < end; i++) {
          formats[i] = fmt;
        }
      }
    }
    final rawStyle = json['s'];
    return NoteBlock.paragraph(
      text: text,
      formats: formats,
      style: NoteBlockStyle.fromJson(rawStyle is Map<String, dynamic> ? rawStyle : null),
    );
  }
}

/// 一整篇便签正文
class NoteDoc {
  NoteDoc({List<NoteBlock>? blocks}) : blocks = blocks ?? <NoteBlock>[];

  final List<NoteBlock> blocks;

  factory NoteDoc.plain(String raw) {
    if (raw.isEmpty) {
      return NoteDoc(blocks: [NoteBlock.paragraph()]);
    }
    final parts = raw.split('\n');
    return NoteDoc(blocks: parts.map((line) => NoteBlock.paragraph(text: line)).toList());
  }

  factory NoteDoc.fromContent(String? raw) {
    if (raw == null || raw.isEmpty) {
      return NoteDoc(blocks: [NoteBlock.paragraph()]);
    }
    if (!raw.startsWith(kNoteDocPrefix)) {
      return NoteDoc.plain(raw);
    }
    try {
      final decoded = jsonDecode(raw.substring(kNoteDocPrefix.length));
      if (decoded is! Map<String, dynamic>) {
        return NoteDoc.plain(raw);
      }
      final rawBlocks = decoded['b'];
      if (rawBlocks is! List) {
        return NoteDoc(blocks: [NoteBlock.paragraph()]);
      }
      final blocks = rawBlocks.whereType<Map<String, dynamic>>().map(NoteBlock.fromJson).toList();
      if (blocks.isEmpty) {
        blocks.add(NoteBlock.paragraph());
      }
      return NoteDoc(blocks: blocks);
    } catch (_) {
      return NoteDoc.plain(raw);
    }
  }

  String toContent() {
    final payload = {'b': blocks.map((block) => block.toJson()).toList()};
    return kNoteDocPrefix + jsonEncode(payload);
  }

  /// 导出纯文本（分享、字数统计、老接口兜底都用它）
  String toPlainText() {
    final parts = <String>[];
    for (final block in blocks) {
      if (block.isImage) {
        continue;
      }
      parts.add(block.text);
    }
    return parts.join('\n');
  }

  int charCount() => countNoteChars(toPlainText());

  bool get isEmpty {
    for (final block in blocks) {
      if (block.isImage) {
        return false;
      }
      if (block.text.trim().isNotEmpty) {
        return false;
      }
    }
    return true;
  }
}
