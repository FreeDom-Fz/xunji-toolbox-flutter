import 'dart:io';

import '../models/mistake_models.dart';
import 'mistake_native.dart';

/// 错题图片的占用统计与清理
///
/// 图片都在 `filesDir/mistake_images`，文件名由题目 id 派生；删题时顺手删图，
/// 避免「题目删了、图还占着」这种最常见的存储泄漏。
class MistakeStorage {
  MistakeStorage._();

  static Future<int> usedBytes(Iterable<MistakeItem> items) async {
    final String? dir = await MistakeNative.imagesDir();
    if (dir == null) return 0;
    int total = 0;
    for (final MistakeItem item in items) {
      for (final String name in <String>[item.promptImage, item.answerImage]) {
        if (name.isEmpty) continue;
        final File file = File('$dir${Platform.pathSeparator}$name');
        if (file.existsSync()) total += file.lengthSync();
      }
    }
    return total;
  }

  static Future<void> deleteNames(Iterable<String> names) async {
    final String? dir = await MistakeNative.imagesDir();
    if (dir == null) return;
    for (final String name in names) {
      if (name.isEmpty) continue;
      final File file = File('$dir${Platform.pathSeparator}$name');
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {
          // 删不掉不影响数据，最多占一点空间
        }
      }
    }
  }

  /// 清理没有被任何题目引用的图片（恢复备份后旧图会留在目录里）
  static Future<int> cleanupUnused(Iterable<MistakeItem> items) async {
    final String? dir = await MistakeNative.imagesDir();
    if (dir == null) return 0;
    final Directory folder = Directory(dir);
    if (!folder.existsSync()) return 0;
    final Set<String> keep = <String>{};
    for (final MistakeItem item in items) {
      if (item.promptImage.isNotEmpty) keep.add(item.promptImage);
      if (item.answerImage.isNotEmpty) keep.add(item.answerImage);
    }
    int removed = 0;
    for (final FileSystemEntity entity in folder.listSync()) {
      if (entity is! File) continue;
      final String name = entity.uri.pathSegments.last;
      if (keep.contains(name)) continue;
      try {
        entity.deleteSync();
        removed++;
      } catch (_) {}
    }
    return removed;
  }

  static String humanBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
