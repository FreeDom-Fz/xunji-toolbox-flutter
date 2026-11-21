import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../i18n/app_language.dart';

/// 树文件的进出口：写文件交给系统分享面板、拉系统文件选择器读回文本。
/// 依旧走 MainActivity 里的一条 MethodChannel，不引第三方包。
class TransferService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.studyapp/transfer',
  );

  /// 系统选择器读回来的文件
  static const int maxPickBytes = 32 * 1024 * 1024;

  /// 把导出的 JSON 落到应用缓存目录（exports/），再交给系统分享面板。
  /// 返回落盘路径；用户没选分享目标或失败时返回 null。
  static Future<String?> shareTreeJson({
    required String json,
    required String fileName,
  }) async {
    try {
      final base = await _channel.invokeMethod<String>('cacheDir');
      if (base == null || base.isEmpty) {
        return null;
      }
      final dir = Directory('$base${Platform.pathSeparator}exports');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsString(json, flush: true);
      final ok = await _channel.invokeMethod<bool>(
        'shareFile',
        <String, String>{
          'path': file.path,
          'mime': 'application/json',
          'title': fileName,
        },
      );
      return ok == true ? file.path : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 应用缓存目录（分享前落临时文件用）
  static Future<String?> cacheDir() async {
    try {
      final String? dir = await _channel.invokeMethod<String>('cacheDir');
      return (dir == null || dir.isEmpty) ? null : dir;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 便签图片目录（`filesDir/note_images`）。全量备份按目录收图片，
  /// 不依赖正文里那些绝对路径是否还在。
  static Future<String?> noteImagesDir() async {
    try {
      final String? dir = await _channel.invokeMethod<String>('noteImagesDir');
      return (dir == null || dir.isEmpty) ? null : dir;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 全量备份的本机留档目录（`filesDir/backups`）。
  /// 与缓存不同，这里不会随系统清缓存消失，但卸载 App 会一起删掉。
  static Future<String?> backupsDir() async {
    try {
      final String? dir = await _channel.invokeMethod<String>('backupsDir');
      return (dir == null || dir.isEmpty) ? null : dir;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 拉起系统分享面板发一个已经落盘的文件（音频 / zip / 图片都用它）
  static Future<bool> shareFile({
    required String path,
    required String mime,
    required String title,
  }) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'shareFile',
        <String, String>{'path': path, 'mime': mime, 'title': title},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// 把缓存里的文件写进公共「下载」目录，返回系统给的显示路径。
  /// 分享面板不一定有「保存到本机」，所以这条通道单独存在。
  static Future<String?> saveToDownloads({
    required String path,
    required String name,
    String mime = 'application/octet-stream',
  }) async {
    try {
      final String? saved = await _channel.invokeMethod<String>(
        'saveToDownloads',
        <String, String>{'path': path, 'name': name, 'mime': mime},
      );
      return (saved == null || saved.isEmpty) ? null : saved;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 把一段二进制落到缓存目录的 `exports/` 下，返回绝对路径。
  /// 年度卡片这类内存里渲染出来的 PNG 用它，先落盘再决定分享还是存进下载目录。
  static Future<String?> writeCacheBytes({
    required Uint8List bytes,
    required String fileName,
    String subdir = 'exports',
  }) async {
    try {
      final String? base = await cacheDir();
      if (base == null || base.isEmpty) {
        return null;
      }
      final Directory dir = Directory('$base${Platform.pathSeparator}$subdir');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 拉起系统文件选择器读一个文本文件。返回 `{name, content}`，用户取消返回 null。
  static Future<Map<String, String>?> pickTreeFile() async {
    try {
      final map = await _channel.invokeMapMethod<String, String>('pickFile');
      if (map == null) {
        return null;
      }
      return map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 拉起系统文件选择器选一个表格文件（xlsx / csv），复制到缓存后返回 `{name, path}`；
  /// 与 [pickTreeFile] 的区别是不按文本读，二进制原样落盘，交给表格解析器处理。
  /// [anyFile] 为真时不限 MIME，备份的 `.xbk` 也能出现在选择器里。
  static Future<Map<String, String>?> pickDocument({
    bool anyFile = false,
  }) async {
    try {
      final map = await _channel.invokeMapMethod<String, String>(
        'pickDocument',
        <String, Object?>{'anyFile': anyFile},
      );
      if (map == null) {
        return null;
      }
      return map;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 把导入时内嵌的图片字节落回本机 note_images/，返回新的绝对路径
  static Future<String> saveImportedImage(Uint8List bytes, String ext) async {
    try {
      final path = await _channel.invokeMethod<String>(
        'saveImage',
        <String, Object>{'bytes': bytes, 'ext': ext},
      );
      if (path == null || path.isEmpty) {
        throw StateError(LanguageStore.instance.isEnglish ? 'The image was not saved' : '图片没存下来');
      }
      return path;
    } catch (error) {
      debugPrint('[transfer] saveImage 失败：$error');
      rethrow;
    }
  }
}
