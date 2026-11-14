import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/data/note_doc.dart';
import 'package:studyapp/data/tree_models.dart';
import 'package:studyapp/data/tree_transfer.dart';

/// 一张便签：标题 + 两段文字（带加粗/颜色）+ 一张图
String _noteWithImage(String imagePath) {
  const text = '第二段 加粗';
  final doc = NoteDoc(
    blocks: [
      NoteBlock.paragraph(text: '第一段 正文'),
      NoteBlock.paragraph(
        text: text,
        formats: [
          for (var i = 0; i < text.length; i++)
            if (i < 3) const CharFmt(bold: true, color: 0xFFFF5722) else const CharFmt(),
        ],
        style: const NoteBlockStyle(list: 1, indent: 1),
      ),
      NoteBlock.image(imagePath),
    ],
  );
  return doc.toContent();
}

TreeItem _sampleTree() {
  final folder = TreeNode(id: 'node_a', type: TreeNode.typeFolder, title: '文件夹甲', createdAt: 1000);
  folder.children.add(
    TreeNode(
      id: 'node_b',
      type: TreeNode.typeFile,
      title: '带图的便签',
      content: _noteWithImage('/data/app/note_images/a.png'),
      createdAt: 1100,
      updatedAt: 1200,
    ),
  );
  return TreeItem(
    id: 'tree_x',
    name: '我的树',
    builtin: false,
    createdAt: 900,
    nodes: [
      folder,
      TreeNode(id: 'node_c', type: TreeNode.typeFile, title: '纯文本便签', content: '没有前缀的老便签\n第二行', createdAt: 1300),
    ],
  );
}

/// 40 字节的假 PNG 前缀，够判断是否原样搬运
Uint8List _fakeBytes() {
  final bytes = Uint8List(40);
  for (var i = 0; i < 40; i++) {
    bytes[i] = i;
  }
  return bytes;
}

void main() {
  group('导出', () {
    test('带描述头、树名、节点层级都在', () async {
      final result = await buildTreeExport(_sampleTree(), readImage: (_) async => _fakeBytes());
      final map = jsonDecode(result.json) as Map<String, dynamic>;
      expect(map['schema'], kTreeExportSchema);
      expect(map['version'], kTreeExportVersion);
      final tree = map['tree'] as Map<String, dynamic>;
      expect(tree['name'], '我的树');
      final nodes = tree['nodes'] as List;
      expect(nodes.length, 2);
      expect((nodes[0] as Map)['type'], TreeNode.typeFolder);
      expect(((nodes[0] as Map)['children'] as List).length, 1);
      expect(result.stats.folders, 1);
      expect(result.stats.files, 2);
      expect(result.stats.images, 1);
      expect(result.stats.imageBytes, 40);
      expect(result.fileName.startsWith('寻烬-我的树-'), isTrue);
      expect(result.fileName.endsWith('.json'), isTrue);
    });

    test('图片变成内嵌 base64，并且原路径被去掉', () async {
      final result = await buildTreeExport(_sampleTree(), readImage: (_) async => _fakeBytes());
      final raw = result.json;
      expect(raw.contains('/data/app/note_images/a.png'), isFalse);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final folder = (map['tree']['nodes'] as List)[0] as Map<String, dynamic>;
      final note = (folder['children'] as List)[0] as Map<String, dynamic>;
      final content = note['content'] as String;
      expect(content.startsWith(kNoteDocPrefix), isTrue);
      final payload = jsonDecode(content.substring(kNoteDocPrefix.length)) as Map<String, dynamic>;
      final blocks = payload['b'] as List;
      final image = blocks[2] as Map<String, dynamic>;
      expect(image['t'], 'i');
      expect(image.containsKey('p'), isFalse);
      expect(base64Decode(image['d'] as String), _fakeBytes());
      expect(image['m'], 'image/png');
    });

    test('不带图片时正文一个字节都不动', () async {
      final tree = _sampleTree();
      final before = tree.nodes[0].children[0].content;
      var read = 0;
      final result = await buildTreeExport(
        tree,
        includeImages: false,
        readImage: (_) async {
          read++;
          return _fakeBytes();
        },
      );
      expect(read, 0);
      expect(result.stats.images, 0);
      final map = jsonDecode(result.json) as Map<String, dynamic>;
      final folder = (map['tree']['nodes'] as List)[0] as Map<String, dynamic>;
      final note = (folder['children'] as List)[0] as Map<String, dynamic>;
      expect(note['content'], before);
    });

    test('图片文件丢了不致命，记一笔缺图', () async {
      final result = await buildTreeExport(_sampleTree(), readImage: (_) async => null);
      expect(result.stats.missingImages, 1);
      expect(result.stats.images, 1);
      expect(result.stats.imageBytes, 0);
    });

    test('图片总量超上限就报错并提示只导文字', () async {
      final big = Uint8List(kMaxExportImageBytes + 1);
      await expectLater(
        buildTreeExport(_sampleTree(), readImage: (_) async => big),
        throwsA(isA<TreeTransferException>()),
      );
    });
  });

  group('导入', () {
    Future<String> fakeSave(Uint8List bytes, String ext) async => '/data/app/note_images/import_9.$ext';

    test('往返：结构、文字、样式、图片路径全部还原，id 全换新', () async {
      final exported = await buildTreeExport(_sampleTree(), readImage: (_) async => _fakeBytes());
      final imported = await parseTreeImport(exported.json, saveImage: fakeSave);
      final tree = imported.tree;

      expect(tree.name, '我的树');
      expect(tree.builtin, isFalse);
      expect(tree.createdAt, 900);
      expect(tree.id, isNot('tree_x'));
      expect(tree.nodes.length, 2);

      final folder = tree.nodes[0];
      expect(folder.type, TreeNode.typeFolder);
      expect(folder.title, '文件夹甲');
      expect(folder.id, isNot('node_a'));
      expect(folder.children.length, 1);

      final note = folder.children[0];
      expect(note.title, '带图的便签');
      expect(note.id, isNot('node_b'));
      expect(note.createdAt, 1100);
      expect(note.updatedAt, 1200);

      final doc = NoteDoc.fromContent(note.content);
      expect(doc.blocks.length, 3);
      expect(doc.blocks[0].text, '第一段 正文');
      expect(doc.blocks[1].text, '第二段 加粗');
      expect(doc.blocks[1].style.list, 1);
      expect(doc.blocks[1].style.indent, 1);
      expect(doc.blocks[1].formats[0].bold, isTrue);
      expect(doc.blocks[1].formats[0].color, 0xFFFF5722);
      expect(doc.blocks[2].isImage, isTrue);
      expect(doc.blocks[2].path, '/data/app/note_images/import_9.png');
      expect(note.content.contains('"d"'), isFalse);

      expect(tree.nodes[1].content, '没有前缀的老便签\n第二行');
    });

    test('导入两次 id 不撞', () async {
      final exported = await buildTreeExport(_sampleTree(), readImage: (_) async => _fakeBytes());
      final a = await parseTreeImport(exported.json, saveImage: fakeSave);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final b = await parseTreeImport(exported.json, saveImage: fakeSave);
      expect(a.tree.id, isNot(b.tree.id));
      expect(a.tree.nodes[0].id, isNot(b.tree.nodes[0].id));
    });

    test('顶层就是节点数组也能导入', () async {
      final raw = jsonEncode([
        {'id': 'n1', 'type': 'dir', 'name': '目录', 'children': <dynamic>[]},
        {'id': 'n2', 'type': 'file', 'title': '便签', 'body': '正文'},
      ]);
      final result = await parseTreeImport(raw, saveImage: fakeSave);
      expect(result.tree.name, '导入的树');
      expect(result.tree.nodes.length, 2);
      expect(result.tree.nodes[0].type, TreeNode.typeFolder);
      expect(result.tree.nodes[0].title, '目录');
      expect(result.tree.nodes[1].content, '正文');
    });

    test('没有描述头但顶层是一棵树也能认', () async {
      final raw = jsonEncode({
        'name': '裸树',
        'nodes': [
          {'id': 'n1', 'type': 'file', 'title': '只有一条'},
        ],
      });
      final result = await parseTreeImport(raw, saveImage: fakeSave);
      expect(result.tree.name, '裸树');
      expect(result.tree.nodes.single.title, '只有一条');
    });

    test('别的应用的 schema 直接拒绝', () async {
      final raw = jsonEncode({
        'schema': 'other-app',
        'tree': {'nodes': []},
      });
      await expectLater(parseTreeImport(raw, saveImage: fakeSave), throwsA(isA<TreeTransferException>()));
    });

    test('版本比当前新就提示升级', () async {
      final raw = jsonEncode({
        'schema': kTreeExportSchema,
        'version': kTreeExportVersion + 5,
        'tree': {'nodes': <dynamic>[]},
      });
      await expectLater(parseTreeImport(raw, saveImage: fakeSave), throwsA(isA<TreeTransferException>()));
    });

    test('不是 JSON 就给出人话', () async {
      await expectLater(parseTreeImport('随便一段话', saveImage: fakeSave), throwsA(isA<TreeTransferException>()));
    });

    test('层级过深被挡下', () async {
      var node = <String, dynamic>{'id': 'leaf', 'type': 'file', 'title': '最里面'};
      for (var i = 0; i < kMaxImportDepth + 5; i++) {
        node = {
          'id': 'level_$i',
          'type': 'folder',
          'title': '第 $i 层',
          'children': [node],
        };
      }
      final raw = jsonEncode({
        'schema': kTreeExportSchema,
        'version': kTreeExportVersion,
        'tree': {
          'name': '很深的树',
          'nodes': [node],
        },
      });
      await expectLater(parseTreeImport(raw, saveImage: fakeSave), throwsA(isA<TreeTransferException>()));
    });

    test('内嵌图片坏了只丢那一张，其他内容照旧', () async {
      final content =
          kNoteDocPrefix +
          jsonEncode({
            'b': [
              {'t': 'p', 'x': '文字还在'},
              {'t': 'i', 'd': '这不是base64!!', 'm': 'image/png'},
              {'t': 'p', 'x': '后面那句也在'},
            ],
          });
      final raw = jsonEncode({
        'schema': kTreeExportSchema,
        'version': kTreeExportVersion,
        'tree': {
          'name': '坏图树',
          'nodes': [
            {'id': 'n1', 'type': 'file', 'title': '便签', 'content': content},
          ],
        },
      });
      final result = await parseTreeImport(raw, saveImage: fakeSave);
      expect(result.stats.missingImages, 1);
      final doc = NoteDoc.fromContent(result.tree.nodes.single.content);
      expect(doc.blocks[0].text, '文字还在');
      expect(doc.blocks[1].isImage, isFalse);
      expect(doc.blocks[2].text, '后面那句也在');
    });
  });

  group('工具函数', () {
    test('文件名去掉斜杠和空格', () {
      final name = exportFileNameFor('我的/树 A');
      expect(name.contains('/'), isFalse);
      expect(name.contains(' '), isFalse);
      expect(name, startsWith('寻烬-'));
    });

    test('mime 与扩展名互换', () {
      expect(mimeTypeForPath('/a/b.png'), 'image/png');
      expect(mimeTypeForPath('/a/b.JPG'), 'image/jpeg');
      expect(extensionForMime('image/webp'), 'webp');
      expect(extensionForMime(null), 'jpg');
    });
  });
}
