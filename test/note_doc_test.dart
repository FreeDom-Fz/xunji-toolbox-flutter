import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/data/note_doc.dart';

void main() {
  test('老版纯文本便签能读出来，并且原样再存一遍不丢字', () {
    final doc = NoteDoc.fromContent('第一行\n第二行\n\n第四行');
    expect(doc.blocks.length, 4);
    expect(doc.toPlainText(), '第一行\n第二行\n\n第四行');
    expect(doc.charCount(), 9);
    expect(doc.isEmpty, isFalse);
  });

  test('空便签读出来有一个可写段落', () {
    final doc = NoteDoc.fromContent('');
    expect(doc.blocks.length, 1);
    expect(doc.blocks.first.isImage, isFalse);
    expect(doc.isEmpty, isTrue);
  });

  test('段落样式 + 行内样式能存成 JSON 再还原', () {
    final block = NoteBlock.paragraph(
      text: '加粗的标题',
      formats: [
        const CharFmt(bold: true, color: 0xFFC0392B),
        const CharFmt(bold: true, color: 0xFFC0392B),
        const CharFmt(bold: true, color: 0xFFC0392B),
        ...List<CharFmt>.filled(3, const CharFmt()),
      ],
      style: const NoteBlockStyle(heading: 2, align: 1, indent: 1, quote: true),
    );

    final doc = NoteDoc(blocks: [block, NoteBlock.image('/tmp/a.jpg')]);
    final restored = NoteDoc.fromContent(doc.toContent());

    expect(restored.blocks.length, 2);
    expect(restored.blocks.first.text, '加粗的标题');
    expect(restored.blocks.first.formats[0].bold, isTrue);
    expect(restored.blocks.first.formats[0].color, 0xFFC0392B);
    expect(restored.blocks.first.formats[3].bold, isFalse);
    expect(restored.blocks.first.style.heading, 2);
    expect(restored.blocks.first.style.align, 1);
    expect(restored.blocks.first.style.indent, 1);
    expect(restored.blocks.first.style.quote, isTrue);
    expect(restored.blocks.last.isImage, isTrue);
    expect(restored.blocks.last.path, '/tmp/a.jpg');
    // 图片不进纯文本，分享和字数都不带它
    expect(restored.toPlainText(), '加粗的标题');
  });

  test('内容坏掉时回落到纯文本，不抛异常', () {
    final broken = '$kNoteDocPrefix{坏掉的 json';
    final doc = NoteDoc.fromContent(broken);
    expect(doc.toPlainText(), broken);
  });
}
