import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/data/note_doc.dart';
import 'package:studyapp/data/note_quill_bridge.dart';
import 'package:studyapp/note/note_editor.dart';
import 'package:studyapp/note/note_editor_controller.dart';
import 'package:studyapp/note/note_selection_menu.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  NoteBlock paragraph(String text, {NoteBlockStyle style = const NoteBlockStyle(), CharFmt fmt = const CharFmt()}) {
    return NoteBlock.paragraph(text: text, formats: List<CharFmt>.filled(text.length, fmt), style: style);
  }

  group('NoteDoc ↔ Delta 互转', () {
    test('段落样式与行内样式能原样往返', () {
      final source = NoteDoc(
        blocks: [
          paragraph('大标题', style: const NoteBlockStyle(heading: 1, align: 1)),
          paragraph('这一段既粗又红', fmt: const CharFmt(bold: true, color: 0xFFC0392B)),
          paragraph('引用', style: const NoteBlockStyle(quote: true)),
          paragraph('列表项', style: const NoteBlockStyle(list: 2, indent: 2)),
        ],
      );

      final back = noteDocFromDelta(deltaFromNoteDoc(source));

      expect(back.blocks.length, 4);
      expect(back.blocks[0].style.heading, 1);
      expect(back.blocks[0].style.align, 1);
      expect(back.blocks[1].formats.every((f) => f.bold), isTrue);
      expect(back.blocks[1].formats.first.color, 0xFFC0392B);
      expect(back.blocks[2].style.quote, isTrue);
      expect(back.blocks[3].style.list, 2);
      expect(back.blocks[3].style.indent, 2);
      expect(back.toPlainText(), source.toPlainText());
    });

    test('图片块往返后不丢，也不会多出空段落', () {
      final source = NoteDoc(
        blocks: [
          paragraph('前面'),
          NoteBlock.image('/data/user/0/com.example.studyapp/files/note_images/a.jpg'),
          paragraph('后面'),
        ],
      );

      final back = noteDocFromDelta(deltaFromNoteDoc(source));

      expect(back.blocks.length, 3);
      expect(back.blocks[1].isImage, isTrue);
      expect(back.blocks[1].path, endsWith('a.jpg'));
      expect(back.blocks[2].text, '后面');
    });

    test('空文档往返仍有一段空段落', () {
      final back = noteDocFromDelta(deltaFromNoteDoc(NoteDoc(blocks: [NoteBlock.paragraph()])));
      expect(back.blocks.length, 1);
      expect(back.blocks.first.text, isEmpty);
    });
  });

  group('整篇编辑器里跨段改样式', () {
    test('选区跨两段时一次加粗作用到两段', () {
      final source = NoteDoc(blocks: [paragraph('第一段'), paragraph('第二段')]);
      final document = q.Document.fromJson(deltaFromNoteDoc(source).toJson());
      final controller = q.QuillController(
        document: document,
        selection: const TextSelection(baseOffset: 0, extentOffset: 8),
      );

      controller.formatSelection(q.Attribute.bold);
      final back = noteDocFromDelta(document.toDelta());

      expect(back.blocks.length, 2);
      expect(back.blocks[0].formats.every((f) => f.bold), isTrue);
      expect(back.blocks[1].formats.every((f) => f.bold), isTrue);
      controller.dispose();
    });

    test('跨段选中的两段可以一起改成 H1', () {
      final source = NoteDoc(blocks: [paragraph('甲'), paragraph('乙'), paragraph('丙')]);
      final document = q.Document.fromJson(deltaFromNoteDoc(source).toJson());
      final controller = q.QuillController(
        document: document,
        selection: const TextSelection(baseOffset: 0, extentOffset: 3),
      );

      controller.formatSelection(q.Attribute.h1);
      final back = noteDocFromDelta(document.toDelta());

      expect(back.blocks[0].style.heading, 1);
      expect(back.blocks[1].style.heading, 1);
      expect(back.blocks[2].style.heading, 0);
      controller.dispose();
    });

    test('图片插到光标处后能转换回图片块', () {
      final document = q.Document.fromJson(deltaFromNoteDoc(NoteDoc(blocks: [NoteBlock.paragraph()])).toJson());
      final controller = q.QuillController(document: document, selection: const TextSelection.collapsed(offset: 0));

      controller.replaceText(
        0,
        0,
        q.BlockEmbed(kNoteImageEmbedType, '/tmp/x.jpg'),
        const TextSelection.collapsed(offset: 1),
      );
      final back = noteDocFromDelta(document.toDelta());

      expect(back.blocks.any((b) => b.isImage && b.path == '/tmp/x.jpg'), isTrue);
      controller.dispose();
    });
  });

  group('编辑控制器：图片块', () {
    test('两张图紧挨着插进去，删第一张后第二张还在', () {
      final doc = NoteDoc(blocks: [NoteBlock.paragraph()]);
      final editor = NoteEditorController(doc: doc);

      editor.insertImage('/tmp/a.jpg');
      editor.insertImage('/tmp/b.jpg');
      expect(doc.blocks.where((b) => b.isImage).length, 2);

      editor.deleteImage('/tmp/a.jpg');
      final left = doc.blocks.where((b) => b.isImage).toList();
      expect(left.length, 1);
      expect(left.first.path, '/tmp/b.jpg');
      editor.dispose();
    });

    test('单独占一行的图片删掉后，不留空行', () {
      final doc = NoteDoc(
        blocks: [
          NoteBlock.paragraph(text: '前面'),
          NoteBlock.image('/tmp/a.jpg'),
          NoteBlock.paragraph(text: '后面'),
        ],
      );
      final editor = NoteEditorController(doc: doc);

      final before = doc.blocks.length;
      editor.deleteImage('/tmp/a.jpg');

      expect(doc.blocks.length, before - 1);
      expect(doc.blocks.map((b) => b.text).join('|'), '前面|后面');
      editor.dispose();
    });

    test('删错了能撤销回来', () {
      final doc = NoteDoc(
        blocks: [
          NoteBlock.paragraph(text: '前面'),
          NoteBlock.image('/tmp/a.jpg'),
        ],
      );
      final editor = NoteEditorController(doc: doc);
      expect(editor.canUndo, isFalse);

      editor.deleteImage('/tmp/a.jpg');
      expect(doc.blocks.where((b) => b.isImage).length, 0);
      expect(editor.canUndo, isTrue);

      editor.undo();
      expect(doc.blocks.where((b) => b.isImage).length, 1);
      expect(editor.canRedo, isTrue);
      editor.dispose();
    });

    test('图片路径能从文档里取出来（分享长图用）', () {
      final doc = NoteDoc(
        blocks: [
          NoteBlock.paragraph(text: '文字'),
          NoteBlock.image('/tmp/a.jpg'),
        ],
      );
      final editor = NoteEditorController(doc: doc);
      expect(editor.imagePaths, ['/tmp/a.jpg']);
      editor.dispose();
    });
  });

  group('编辑控制器：样式动作', () {
    test('选中跨两段后加粗，两段都变粗且 doc 立刻同步', () {
      final doc = NoteDoc(blocks: [paragraph('第一段'), paragraph('第二段')]);
      final editor = NoteEditorController(doc: doc);
      editor.controller.updateSelection(const TextSelection(baseOffset: 0, extentOffset: 8), q.ChangeSource.local);

      editor.applyInline((old) => old.copyWith(bold: true));

      expect(doc.blocks[0].formats.every((f) => f.bold), isTrue);
      expect(doc.blocks[1].formats.every((f) => f.bold), isTrue);
      editor.dispose();
    });

    test('切到有序列表，段落样式立刻反映在头状态上', () {
      final doc = NoteDoc(blocks: [paragraph('求扩散')]);
      final editor = NoteEditorController(doc: doc);
      editor.controller.updateSelection(const TextSelection.collapsed(offset: 1), q.ChangeSource.local);

      editor.applyBlockStyle((old) => old.copyWith(list: 2));

      expect(doc.blocks.first.style.list, 2);
      expect(editor.currentBlockStyle.list, 2);
      editor.dispose();
    });
  });

  group('选区菜单（中文）', () {
    test('选中带网址的文字：最前面是「跳转浏览器 / 复制链接」', () {
      expect(noteSelectionMenuLabels(url: 'https://yhyu.asia/', hasSelection: true), [
        '跳转浏览器',
        '复制链接',
        '剪切',
        '复制',
        '粘贴',
        '全选',
      ]);
    });

    test('选中普通文字：没有浏览器入口', () {
      expect(noteSelectionMenuLabels(url: null, hasSelection: true), ['剪切', '复制', '粘贴', '全选']);
    });

    test('只有光标没选中：只剩粘贴 / 全选', () {
      expect(noteSelectionMenuLabels(url: null, hasSelection: false), ['粘贴', '全选']);
    });
  });

  group('点空白落光标', () {
    testWidgets('点正文下方空白，光标落到文末', (tester) async {
      final palette = AppPalette.fromSeed(const Color(0xFF2E6F5E), Brightness.light);
      final doc = NoteDoc(blocks: [paragraph('第一段'), paragraph('第二段')]);
      final editor = NoteEditorController(doc: doc);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(palette, Brightness.light),
          home: Scaffold(
            body: NoteEditor(controller: editor, onRequestImage: () async => null),
          ),
        ),
      );
      await tester.pump();

      final rect = tester.getRect(find.byType(q.QuillEditor));
      editor.focusAt(Offset(rect.left + 20, rect.bottom + 80));
      await tester.pump();

      expect(editor.controller.selection.isCollapsed, isTrue);
      // 点在最后一行下方，光标应落在最后一行里（而不是跳回文首）
      expect(editor.controller.selection.start, greaterThanOrEqualTo(4));
      expect(editor.controller.selection.start, lessThanOrEqualTo(editor.controller.document.length - 1));
      editor.dispose();
    });
  });
}
