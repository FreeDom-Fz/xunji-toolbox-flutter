import 'dart:io';

import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';

/// 错题本原生桥：图片裁剪压缩、剪贴板取图、zip 备份、复习提醒
///
/// 图片目录由原生给一次（`filesDir/mistake_images`），之后 Dart 侧只拿文件名拼路径。
/// 原生不可用时全部降级：图片存不下就返回 null，提醒静默失败，不影响文字错题。
class MistakeNative {
  MistakeNative._();

  static const MethodChannel _channel = MethodChannel('com.example.studyapp/mistake');

  static String? _imagesDir;

  static Future<String?> imagesDir({bool force = false}) async {
    if (!force && _imagesDir != null) return _imagesDir;
    try {
      final String? dir = await _channel.invokeMethod<String>('imagesDir');
      if (dir != null && dir.isNotEmpty) _imagesDir = dir;
      return _imagesDir;
    } catch (_) {
      return _imagesDir;
    }
  }

  /// 文件名 → 绝对路径；目录还没拿到时返回 null
  static Future<String?> pathOf(String name) async {
    if (name.isEmpty) return null;
    final String? dir = await imagesDir();
    if (dir == null) return null;
    final String path = '$dir${Platform.pathSeparator}$name';
    return path;
  }

  /// 按比例裁剪 + 长边压到 [maxSide] + JPEG 质量 [quality]，落盘后返回文件名
  static Future<String?> processImage({
    required String sourcePath,
    required String outName,
    double left = 0,
    double top = 0,
    double right = 1,
    double bottom = 1,
    int maxSide = 1600,
    int quality = 80,
    bool deleteSource = true,
  }) async {
    try {
      final String? name = await _channel.invokeMethod<String>('processImage', <String, Object?>{
        'sourcePath': sourcePath,
        'outName': outName,
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
        'maxSide': maxSide,
        'quality': quality,
        'deleteSource': deleteSource,
      });
      return (name == null || name.isEmpty) ? null : name;
    } on PlatformException catch (error) {
      throw StateError(
        error.message ?? (LanguageStore.instance.isEnglish ? 'Image processing failed' : '图片处理失败'),
      );
    } catch (_) {
      return null;
    }
  }

  /// 剪贴板里如果有图片，落成临时文件并返回路径；没有返回 null
  static Future<String?> readClipboardImage() async {
    try {
      final String? path = await _channel.invokeMethod<String>('readClipboardImage');
      return (path == null || path.isEmpty) ? null : path;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasNotificationPermission() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('hasNotificationPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> syncAlarms(List<Map<String, Object?>> alarms) async {
    try {
      await _channel.invokeMethod<void>('syncAlarms', <String, Object?>{'alarms': alarms});
    } catch (_) {
      // 提醒降级，题目本身不受影响
    }
  }

  static Future<void> testAlarm({required String title, required String body}) async {
    try {
      await _channel.invokeMethod<void>('testAlarm', <String, Object?>{'title': title, 'body': body});
    } catch (_) {}
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  /// 打包 zip：JSON + 图片文件名列表，返回 zip 的绝对路径
  static Future<String?> exportZip({
    required String json,
    required List<String> images,
    required String fileName,
  }) async {
    try {
      final String? path = await _channel.invokeMethod<String>('exportZip', <String, Object?>{
        'json': json,
        'images': images,
        'fileName': fileName,
      });
      return (path == null || path.isEmpty) ? null : path;
    } catch (_) {
      return null;
    }
  }

  /// 选一个 zip 并解出 JSON 与图片；返回 `{name, json}`，取消返回 null
  static Future<Map<String, String>?> importZip() async {
    try {
      final Map<String, String>? map = await _channel.invokeMapMethod<String, String>('importZip');
      return map;
    } catch (_) {
      return null;
    }
  }

  /// 已排的复习提醒数（设置页展示）
  static Future<int> alarmCount() async {
    try {
      final int? count = await _channel.invokeMethod<int>('alarmCount');
      return count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// 运行中收到「点通知进复习」的回调
  static void listenOpen(void Function() onOpen) {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'openMistake') {
        onOpen();
      }
      return null;
    });
  }

  /// 冷启动带进来的「点通知进复习」标记，取一次就清
  static Future<bool> takePendingOpen() async {
    try {
      final bool? pending = await _channel.invokeMethod<bool>('takePendingOpen');
      return pending ?? false;
    } catch (_) {
      return false;
    }
  }
}
