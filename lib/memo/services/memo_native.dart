import 'package:flutter/services.dart';

/// 便签原生桥：通知权限 + 待办到期闹钟（channel `com.example.studyapp/memo`）
class MemoNative {
  MemoNative._();

  static const MethodChannel _channel = MethodChannel(
    'com.example.studyapp/memo',
  );

  static Future<bool> hasNotificationPermission() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'hasNotificationPermission',
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 整表替换待办闹钟
  static Future<void> syncAlarms(List<Map<String, Object?>> alarms) async {
    try {
      await _channel.invokeMethod<void>('syncAlarms', <String, Object?>{
        'alarms': alarms,
      });
    } catch (_) {
      // 原生侧不可用时静默：记录还在，提醒这一项降级
    }
  }

  static Future<void> cancel(int id) async {
    try {
      await _channel.invokeMethod<void>('cancel', <String, Object?>{'id': id});
    } catch (_) {
      // 同上
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {
      // 打不开就算了，不拦用户
    }
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {
      // 同上
    }
  }
}

/// 提醒同步的可替换入口：测试里整体换掉，避免真去碰平台通道
class MemoNativeBridge {
  MemoNativeBridge._();

  static Future<void> Function(List<Map<String, Object?>> alarms) syncAlarms =
      _defaultSync;

  static Future<void> _defaultSync(List<Map<String, Object?>> alarms) =>
      MemoNative.syncAlarms(alarms);
}
