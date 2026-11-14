import 'package:flutter/services.dart';

/// 便签里点链接 → 交给系统自带浏览器（同样不引第三方包）。
class LinkService {
  static const MethodChannel _channel = MethodChannel('com.example.studyapp/link');

  static Future<bool> openUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', <String, String>{'url': url});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
