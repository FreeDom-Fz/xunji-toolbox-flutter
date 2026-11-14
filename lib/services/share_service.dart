import 'package:flutter/services.dart';

/// 调安卓系统分享面板（不引第三方包，走 MainActivity 里的一条 MethodChannel）。
class ShareService {
  static const MethodChannel _channel = MethodChannel('com.example.studyapp/share');

  /// 把一段纯文本交给系统分享面板。返回 false 表示没调起来（无可用面板 / 通道缺失）。
  static Future<bool> shareText({required String title, required String text}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', <String, String>{'title': title, 'text': text});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// 把一张 PNG（字节）落到 App 的缓存目录后交给系统分享面板。
  /// 原生侧用 FileProvider 生成 content:// 再 ACTION_SEND image/png。
  static Future<bool> shareImage({required String title, required Uint8List bytes}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareImage', <String, Object>{'title': title, 'bytes': bytes});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
