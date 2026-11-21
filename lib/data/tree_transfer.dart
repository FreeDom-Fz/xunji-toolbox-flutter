import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../i18n/app_language.dart';
import 'note_doc.dart';
import 'tree_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 单棵树的导入 / 导出。
///
/// 落盘格式就是 `TreeItem.toJson` 那一套（与 SharedPreferences 里存的一模一样），
/// 外面只多包一层描述头：`schema / version / app / exportedAt`。
/// 这样以后升级能靠 `version` 判断，别人拿到文件也知道这是什么。
///
/// 图片是这套东西里唯一的麻烦：便签里的图片存的是「应用私有目录的绝对路径」，
/// 换台设备这个路径必然失效，所以导出时要跟着走一趟：
///   - 导出：图片块 `p` → `d`（base64）+ `m`（mime），原路径去掉；
///   - 导入：`d` 解码 + 逐张落回本机目录，`p` 换成新路径，`d` 去掉。
/// 没带图片的文件（`p` 还在）也能导入，只是那些图在那台设备上本来就看不见。
const String kTreeExportSchema = 'xunji-tree';
const int kTreeExportVersion = 2;

/// 导出时图片原图字节的上限：超了就建议改成「只导文字」，免得生成几百 MB 的 JSON
const int kMaxExportImageBytes = 25 * 1024 * 1024;

/// 导入时的结构上限，挡掉损坏 / 恶意文件（正常人的树远到不了这个量级）
const int kMaxImportNodes = 20000;
const int kMaxImportDepth = 200;

/// 导入 / 导出里可预期的失败（消息直接给用户看，不做堆栈）
class TreeTransferException implements Exception {
  TreeTransferException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 这次导出 / 导入里数出来的东西，用来给用户一句「共几个文件夹几个便签几张图」
class TreeTransferStats {
  int folders = 0;
  int files = 0;
  int images = 0;
  int missingImages = 0;
  int imageBytes = 0;

  int get totalNodes => folders + files;

  void countNode(TreeNode node) {
    if (node.isFolder) {
      folders++;
    } else {
      files++;
    }
  }

  String describe() {
    final parts = <String>[
      if (folders > 0) _en ? (folders == 1 ? '1 folder' : '$folders folders') : '$folders 个文件夹',
      if (files > 0) _en ? (files == 1 ? '1 note' : '$files notes') : '$files 个便签',
    ];
    if (parts.isEmpty) {
      return _s('空树', 'Empty tree');
    }
    return parts.join(' · ');
  }

  String describeImages() {
    if (images == 0) {
      return _s('没有图片', 'No images');
    }
    final megabytes = (imageBytes / 1024 / 1024).toStringAsFixed(1);
    if (_en) {
      return '${images == 1 ? '1 image' : '$images images'} ($megabytes MB)';
    }
    return '$images 张图（${megabytes}MB）';
  }
}

class TreeExportResult {
  TreeExportResult({required this.json, required this.fileName, required this.stats});

  final String json;
  final String fileName;
  final TreeTransferStats stats;

  int get byteLength => utf8.encode(json).length;
}

class TreeImportResult {
  TreeImportResult({required this.tree, required this.stats});

  final TreeItem tree;
  final TreeTransferStats stats;
}

/// 把一棵树打包成一个可以直接分享出去的 JSON 字符串。
///
/// [includeImages] 为 false 时正文原样带走（连路径都不动），文件会小很多；
/// 为 true 时会把正文里引用到的图片读出来内嵌成 base64。
/// [readImage] 只为测试留的注入点，运行时读真实文件。
Future<TreeExportResult> buildTreeExport(
  TreeItem tree, {
  bool includeImages = true,
  Future<Uint8List?> Function(String path)? readImage,
  String? nameOverride,
}) async {
  final stats = TreeTransferStats();
  final reader = readImage ?? _readFileBytes;
  final treeName = nameOverride ?? tree.name;
  final nodes = <Map<String, dynamic>>[];
  for (final node in tree.nodes) {
    nodes.add(await _exportNode(node, stats, reader, includeImages));
  }
  if (stats.imageBytes > kMaxExportImageBytes) {
    final megabytes = (stats.imageBytes / 1024 / 1024).toStringAsFixed(1);
    throw TreeTransferException(
      _en
          ? 'These images total $megabytes MB and would make a very large file. '
              'Choose "Text only" instead.'
          : '这次图片合计 $megabytes MB，'
              '打包成一个文件会很大，建议改成「只导文字」。',
    );
  }
  final payload = <String, dynamic>{
    'schema': kTreeExportSchema,
    'version': kTreeExportVersion,
    'app': '寻烬工具箱',
    'exportedAt': DateTime.now().toIso8601String(),
    'tree': <String, dynamic>{'id': tree.id, 'name': treeName, 'createdAt': tree.createdAt, 'nodes': nodes},
  };
  final json = const JsonEncoder.withIndent('  ').convert(payload);
  return TreeExportResult(json: json, fileName: exportFileNameFor(treeName), stats: stats);
}

/// 导出文件名：寻烬-树名-20261112-1030.json（去掉文件系统不认的字符）
String exportFileNameFor(String treeName) {
  final clean = treeName
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll('\u0000', '');
  final safe = clean.isEmpty ? (_en ? 'tree' : '认知树') : clean;
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${now.year}${two(now.month)}${two(now.day)}-'
      '${two(now.hour)}${two(now.minute)}';
  return '${_en ? 'Xunji' : '寻烬'}-$safe-$stamp.json';
}

Future<Map<String, dynamic>> _exportNode(
  TreeNode node,
  TreeTransferStats stats,
  Future<Uint8List?> Function(String path) readImage,
  bool includeImages,
) async {
  stats.countNode(node);
  final content = node.isFolder ? node.content : await _embedImages(node.content, stats, readImage, includeImages);
  final children = <Map<String, dynamic>>[];
  for (final child in node.children) {
    children.add(await _exportNode(child, stats, readImage, includeImages));
  }
  return <String, dynamic>{
    'id': node.id,
    'type': node.type,
    'title': node.title,
    'content': content,
    'created': node.createdAt,
    'updated': node.updatedAt,
    'children': children,
  };
}

/// 只动 `#xunji:doc:2:` 的图片块，段落与样式一个字节都不碰
Future<String> _embedImages(
  String content,
  TreeTransferStats stats,
  Future<Uint8List?> Function(String path) readImage,
  bool includeImages,
) async {
  if (!includeImages || content.isEmpty) {
    return content;
  }
  if (!content.startsWith(kNoteDocPrefix)) {
    return content;
  }
  Object? decoded;
  try {
    decoded = jsonDecode(content.substring(kNoteDocPrefix.length));
  } catch (_) {
    return content;
  }
  if (decoded is! Map<String, dynamic>) {
    return content;
  }
  final blocks = decoded['b'];
  if (blocks is! List) {
    return content;
  }
  var changed = false;
  for (final raw in blocks) {
    if (raw is! Map<String, dynamic> || raw['t'] != 'i') {
      continue;
    }
    final path = raw['p'] as String? ?? '';
    if (path.isEmpty) {
      continue;
    }
    stats.images++;
    final bytes = await readImage(path);
    if (bytes == null || bytes.isEmpty) {
      stats.missingImages++;
      continue;
    }
    stats.imageBytes += bytes.length;
    raw['d'] = base64Encode(bytes);
    raw['m'] = mimeTypeForPath(path);
    raw.remove('p');
    changed = true;
  }
  if (!changed) {
    return content;
  }
  return kNoteDocPrefix + const JsonEncoder.withIndent(null).convert(decoded);
}

/// 解析一份树文件，节点 id 全部重排（导入两次不会互相覆盖），
/// [saveImage] 把内嵌的图片落回本机并返回新路径。
Future<TreeImportResult> parseTreeImport(
  String raw, {
  required Future<String> Function(Uint8List bytes, String ext) saveImage,
}) async {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw TreeTransferException(
      _s(
        '这个文件读不出结构，可能不是树文件，也可能被改坏了。',
        'This file has no readable structure. It may not be a tree file, or it may be damaged.',
      ),
    );
  }

  Map<String, dynamic>? treeMap;
  List<dynamic>? rawNodes;
  String name = '';
  int createdAt = 0;

  if (decoded is Map<String, dynamic>) {
    final schema = decoded['schema'];
    if (schema != null) {
      if (schema != kTreeExportSchema) {
        throw TreeTransferException(
          _s(
            '这不是「寻烬工具箱」导出的树文件。',
            'This file was not exported by Xunji Toolbox.',
          ),
        );
      }
      final version = (decoded['version'] as num?)?.toInt() ?? 0;
      if (version > kTreeExportVersion) {
        throw TreeTransferException(
          _en
              ? 'This file is newer than this version (v$version). Update the app before importing it.'
              : '这个文件的版本比当前版本新（v$version），先升级再用。',
        );
      }
    }
    final tree = decoded['tree'];
    if (tree is Map<String, dynamic>) {
      treeMap = tree;
    } else if (decoded['nodes'] is List) {
      // 没有描述头、顶层就是一棵树（早前手动拼出来的文件）
      treeMap = decoded;
    } else if (decoded['children'] is List) {
      // 顶层是一个节点：当成只有一条节点的树
      treeMap = <String, dynamic>{
        'nodes': <dynamic>[decoded],
      };
      name = decoded['title'] as String? ?? '';
    }
    if (treeMap != null) {
      rawNodes = treeMap['nodes'] as List?;
      name = (treeMap['name'] as String? ?? treeMap['title'] as String? ?? '').trim();
      createdAt = (treeMap['createdAt'] as num?)?.toInt() ?? (treeMap['created'] as num?)?.toInt() ?? 0;
    }
  } else if (decoded is List) {
    // 顶层就是一串节点
    rawNodes = decoded;
  }

  if (rawNodes == null) {
    throw TreeTransferException(
      _s('这个文件里没有找到节点树。', 'No node tree was found in this file.'),
    );
  }

  final stats = TreeTransferStats();
  final seq = DateTime.now().millisecondsSinceEpoch;
  var counter = 0;
  final now = DateTime.now().millisecondsSinceEpoch;

  Future<List<TreeNode>> buildChildren(List<dynamic> list, int depth) async {
    if (depth > kMaxImportDepth) {
      throw TreeTransferException(
        _en
            ? 'Nesting is deeper than $kMaxImportDepth levels. This file does not look right.'
            : '层级太深（超过 $kMaxImportDepth 层），这个文件不太正常。',
      );
    }
    final out = <TreeNode>[];
    for (final item in list) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      if (stats.totalNodes >= kMaxImportNodes) {
        throw TreeTransferException(
          _en
              ? 'This file holds more than $kMaxImportNodes nodes. It does not look right.'
              : '节点太多（超过 $kMaxImportNodes 个），这个文件不太正常。',
        );
      }
      counter++;
      final type = _nodeTypeOf(item);
      final node = TreeNode(
        id: 'node_import_${seq}_$counter',
        type: type,
        title: _titleOf(item),
        createdAt: (item['created'] as num?)?.toInt() ?? now,
        updatedAt: (item['updated'] as num?)?.toInt() ?? (item['created'] as num?)?.toInt() ?? now,
      );
      final content = _contentOf(item);
      node.content = type == TreeNode.typeFolder ? content : await _restoreImages(content, stats, saveImage);
      final rawChildren = item['children'];
      if (rawChildren is List) {
        node.children.addAll(await buildChildren(rawChildren, depth + 1));
      }
      stats.countNode(node);
      out.add(node);
    }
    return out;
  }

  final nodes = await buildChildren(rawNodes, 1);

  final tree = TreeItem(
    id: 'tree_import_${seq}_${counter + 1}',
    name: name.isEmpty ? _s('导入的树', 'Imported tree') : name,
    builtin: false,
    createdAt: createdAt > 0 ? createdAt : now,
    nodes: nodes,
  );
  return TreeImportResult(tree: tree, stats: stats);
}

/// 把 `d`（base64）落回本机，`p` 换成新路径
Future<String> _restoreImages(
  String content,
  TreeTransferStats stats,
  Future<String> Function(Uint8List bytes, String ext) saveImage,
) async {
  if (content.isEmpty || !content.startsWith(kNoteDocPrefix)) {
    return content;
  }
  Object? decoded;
  try {
    decoded = jsonDecode(content.substring(kNoteDocPrefix.length));
  } catch (_) {
    return content;
  }
  if (decoded is! Map<String, dynamic>) {
    return content;
  }
  final blocks = decoded['b'];
  if (blocks is! List) {
    return content;
  }
  var changed = false;
  for (final raw in blocks) {
    if (raw is! Map<String, dynamic> || raw['t'] != 'i') {
      continue;
    }
    final data = raw['d'];
    if (data is! String || data.isEmpty) {
      continue;
    }
    changed = true;
    try {
      final bytes = base64Decode(data);
      final path = await saveImage(bytes, extensionForMime(raw['m'] as String?));
      raw['p'] = path;
    } catch (error) {
      // 单张图救不回来就丢掉这张，别把整篇便签一起废掉
      debugPrint('[tree-import] 图片没落盘：$error');
      raw['p'] = '';
      stats.missingImages++;
    }
    raw.remove('d');
    raw.remove('m');
  }
  if (!changed) {
    return content;
  }
  return kNoteDocPrefix + jsonEncode(decoded);
}

String _nodeTypeOf(Map<String, dynamic> json) {
  final raw = (json['type'] as String? ?? json['kind'] as String? ?? '').toLowerCase();
  if (raw == TreeNode.typeFolder || raw == 'dir' || raw == 'directory' || raw == 'folder') {
    return TreeNode.typeFolder;
  }
  if (json['children'] is List && raw.isEmpty) {
    return TreeNode.typeFolder;
  }
  return TreeNode.typeFile;
}

String _titleOf(Map<String, dynamic> json) {
  final title = json['title'] ?? json['name'];
  final text = title is String ? title.trim() : '';
  return text.isEmpty ? TreeNode.untitled : text;
}

String _contentOf(Map<String, dynamic> json) {
  final content = json['content'] ?? json['body'] ?? json['text'];
  return content is String ? content : '';
}

String mimeTypeForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.gif')) {
    return 'image/gif';
  }
  if (lower.endsWith('.heic')) {
    return 'image/heic';
  }
  return 'image/jpeg';
}

String extensionForMime(String? mime) {
  switch (mime) {
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    case 'image/gif':
      return 'gif';
    case 'image/heic':
      return 'heic';
    default:
      return 'jpg';
  }
}

Future<Uint8List?> _readFileBytes(String path) async {
  try {
    final file = File(path);
    if (!await file.exists()) {
      return null;
    }
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}
