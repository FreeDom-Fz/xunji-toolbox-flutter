import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../data/note_doc.dart';
import '../data/note_quill_bridge.dart';

/// 便签编辑区域的状态中枢：Quill 控制器、焦点、内容回写、所有编辑动作都收在这里。
///
/// 页面只跟这个对象打交道（不再靠 GlobalKey 去问编辑器 State），
/// 工具条也监听它——光标换到另一段、选中范围变了，按钮高亮和「能不能撤销」
/// 跟着一起变。
class NoteEditorController extends ChangeNotifier {
  NoteEditorController({required this.doc}) {
    controller = q.QuillController(
      document: q.Document.fromJson(deltaFromNoteDoc(doc).toJson()),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _lastDelta = _deltaJson();
    controller.addListener(_handleControllerChanged);
  }

  /// 正在编辑的这篇便签：编辑器里的改动会实时写回它的 blocks
  final NoteDoc doc;

  late final q.QuillController controller;

  /// 正文的键盘焦点（点空白落位、标题回车跳到正文都用它）
  final FocusNode focusNode = FocusNode();

  /// 内容或样式真的变了才回调（移动光标不算），页面用它标记「有未保存改动」
  VoidCallback? onChanged;

  /// 由 NoteEditor 挂进来：把屏幕坐标翻译成文内位置要用它
  GlobalKey<q.EditorState>? editorKey;

  bool _mute = false;
  String _lastDelta = '';
  bool _disposed = false;

  // ---- 内容同步 ----

  String _deltaJson() => jsonEncode(controller.document.toDelta().toJson());

  void _handleControllerChanged() {
    if (_mute) {
      return;
    }
    final json = _deltaJson();
    final contentChanged = json != _lastDelta;
    if (contentChanged) {
      _lastDelta = json;
      _syncDoc();
    }
    // 光标移动不写盘，但工具条要高亮当前段落，所以照样通知
    notifyListeners();
    if (contentChanged) {
      onChanged?.call();
    }
  }

  void _syncDoc() {
    final next = noteDocFromDelta(controller.document.toDelta());
    doc.blocks
      ..clear()
      ..addAll(next.blocks);
  }

  /// 保存前把编辑器里的最新内容回写进 doc（页面落盘流程调用）
  void syncFromControllers() => _syncDoc();

  /// 改完之后统一走一次：刷新 doc、通知工具条、通知页面
  void _afterEdit() {
    _lastDelta = _deltaJson();
    _syncDoc();
    notifyListeners();
    onChanged?.call();
  }

  /// 屏蔽控制器自身回调执行一段动作（避免一次编辑触发两遍同步）
  void _mutate(VoidCallback action) {
    _mute = true;
    try {
      action();
    } finally {
      _mute = false;
    }
    _afterEdit();
  }

  /// 只动光标、不动内容：不写盘，只刷新工具条
  void _silent(VoidCallback action) {
    _mute = true;
    try {
      action();
    } finally {
      _mute = false;
    }
    notifyListeners();
  }

  // ---- 当前状态（工具条读它做高亮） ----

  CharFmt get currentInline {
    final attrs = controller.getSelectionStyle().attributes;
    return CharFmt(
      bold: attrs['bold']?.value == true,
      italic: attrs['italic']?.value == true,
      underline: attrs['underline']?.value == true,
      strike: attrs['strike']?.value == true,
      color: hexToColor(attrs['color']?.value),
    );
  }

  NoteBlockStyle get currentBlockStyle {
    final document = controller.document;
    final length = document.length;
    if (length <= 0) {
      return const NoteBlockStyle();
    }
    var offset = controller.selection.isValid ? controller.selection.start : length - 1;
    offset = offset.clamp(0, length - 1);
    final node = document.queryChild(offset).node;
    if (node is! q.Line) {
      return const NoteBlockStyle();
    }
    final attrs = <String, dynamic>{for (final entry in node.style.attributes.entries) entry.key: entry.value.value};
    return blockStyleFromAttrs(attrs);
  }

  bool get canUndo => controller.hasUndo;

  bool get canRedo => controller.hasRedo;

  int get charCount => doc.charCount();

  // ---- 行内样式 ----

  void applyInline(CharFmt Function(CharFmt old) transform) {
    final next = transform(currentInline);
    _mutate(() {
      _toggleFlag(q.Attribute.bold, next.bold);
      _toggleFlag(q.Attribute.italic, next.italic);
      _toggleFlag(q.Attribute.underline, next.underline);
      _toggleFlag(q.Attribute.strikeThrough, next.strike);
      controller.formatSelection(
        q.Attribute.clone(q.Attribute.color, next.color == null ? null : colorToHex(next.color!)),
      );
    });
  }

  void _toggleFlag(q.Attribute attr, bool on) {
    controller.formatSelection(on ? attr : q.Attribute.clone(attr, null));
  }

  void clearInline() {
    _mutate(() {
      _toggleFlag(q.Attribute.bold, false);
      _toggleFlag(q.Attribute.italic, false);
      _toggleFlag(q.Attribute.underline, false);
      _toggleFlag(q.Attribute.strikeThrough, false);
      controller.formatSelection(q.Attribute.clone(q.Attribute.color, null));
    });
  }

  // ---- 段落样式 ----

  /// 标题 / 对齐 / 列表 / 缩进 / 引用：一次作用到选中的每一段
  void applyBlockStyle(NoteBlockStyle Function(NoteBlockStyle old) transform) {
    final old = currentBlockStyle;
    final next = transform(old);
    _mutate(() {
      if (next.heading != old.heading) {
        controller.formatSelection(q.Attribute.clone(q.Attribute.h1, next.heading == 0 ? null : next.heading));
      }
      if (next.align != old.align) {
        controller.formatSelection(switch (next.align) {
          1 => q.Attribute.centerAlignment,
          2 => q.Attribute.rightAlignment,
          _ => q.Attribute.leftAlignment,
        });
      }
      if (next.list != old.list) {
        if (next.list == 0) {
          controller.formatSelection(q.Attribute.clone(q.Attribute.ul, null));
          controller.formatSelection(q.Attribute.clone(q.Attribute.ol, null));
        } else {
          controller.formatSelection(next.list == 1 ? q.Attribute.ul : q.Attribute.ol);
        }
      }
      if (next.indent != old.indent) {
        controller.formatSelection(q.Attribute.clone(q.Attribute.indentL1, next.indent == 0 ? null : next.indent));
      }
      if (next.quote != old.quote) {
        controller.formatSelection(
          next.quote ? q.Attribute.blockQuote : q.Attribute.clone(q.Attribute.blockQuote, null),
        );
      }
    });
  }

  // ---- 撤销 / 重做 ----

  void undo() {
    if (!controller.hasUndo) {
      return;
    }
    _mutate(controller.undo);
  }

  void redo() {
    if (!controller.hasRedo) {
      return;
    }
    _mutate(controller.redo);
  }

  // ---- 光标 ----

  /// 点正文之外的空白也能进编辑：光标落到文末
  void focusAtEnd() {
    if (controller.document.length <= 0) {
      return;
    }
    _silent(controller.moveCursorToEnd);
    focusNode.requestFocus();
  }

  /// 点正文里的空白：按点到的位置落光标。
  /// 点在最后一行下面 → 落到那一行（也就是文末）；点在段落左侧空白 → 落到该行行首。
  void focusAt(Offset globalPosition) {
    final state = editorKey?.currentState;
    if (state == null) {
      focusAtEnd();
      return;
    }
    focusNode.requestFocus();
    final position = state.renderEditor.getPositionForOffset(globalPosition);
    final offset = position.offset.clamp(0, controller.document.length - 1);
    _silent(() => controller.updateSelection(TextSelection.collapsed(offset: offset), q.ChangeSource.local));
  }

  // ---- 图片块 ----

  /// 在光标处插入一张图片；图片是块级内容，自己独占一行
  void insertImage(String path) {
    final document = controller.document;
    final length = document.length;
    final selection = controller.selection;
    final index = (selection.isValid ? selection.start : length - 1).clamp(0, length - 1);
    _mutate(() {
      controller.replaceText(
        index,
        0,
        q.BlockEmbed(kNoteImageEmbedType, path),
        TextSelection.collapsed(offset: index + 1),
      );
    });
  }

  int? indexOfEmbed(String path) {
    var offset = 0;
    for (final op in controller.document.toDelta().toList()) {
      final data = op.data;
      if (data is Map) {
        if (data[kNoteImageEmbedType] == path) {
          return offset;
        }
        offset += 1;
      } else if (data is String) {
        offset += data.length;
      }
    }
    return null;
  }

  void replaceImage(String oldPath, String newPath) {
    final index = indexOfEmbed(oldPath);
    if (index == null) {
      return;
    }
    _mutate(() {
      controller.replaceText(
        index,
        1,
        q.BlockEmbed(kNoteImageEmbedType, newPath),
        TextSelection.collapsed(offset: index + 1),
      );
    });
  }

  void deleteImage(String path) {
    final index = indexOfEmbed(path);
    if (index == null) {
      return;
    }
    // 只有图片独占一整行（前面是换行或文首、后面正好是换行）才连那行的换行一起删；
    // 两张图紧挨着时只删被点的那一张，别把旁边那张带走
    final before = _plainCharAt(index - 1);
    final next = _plainCharAt(index + 1);
    final aloneOnLine = (before == null || before == '\n') && next == '\n';
    _mutate(() => controller.replaceText(index, aloneOnLine ? 2 : 1, '', null));
  }

  /// 取文档某个位置的「纯字符」：越界或落在 embed 上返回 null
  String? _plainCharAt(int offset) {
    if (offset < 0) {
      return null;
    }
    var seen = 0;
    for (final op in controller.document.toDelta().toList()) {
      final data = op.data;
      if (data is String) {
        if (offset < seen + data.length) {
          return data[offset - seen];
        }
        seen += data.length;
      } else {
        if (offset == seen) {
          return null;
        }
        seen += 1;
      }
    }
    return null;
  }

  /// 文档里的第一张图（分享长图 / 导出时用）
  List<String> get imagePaths {
    final paths = <String>[];
    for (final op in controller.document.toDelta().toList()) {
      final data = op.data;
      if (data is Map) {
        final value = data[kNoteImageEmbedType];
        if (value is String && value.isNotEmpty) {
          paths.add(value);
        }
      }
    }
    return paths;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    controller.removeListener(_handleControllerChanged);
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }
}
