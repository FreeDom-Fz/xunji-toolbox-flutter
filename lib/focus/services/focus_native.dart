import 'package:flutter/services.dart';

/// 专注原生桥：一轮结束的原生闹钟 + 通知（channel `com.example.studyapp/focus`）
///
/// 排的是「绝对结束时刻」，到点由原生 `FocusAlarmReceiver` 直接弹通知，
/// 不依赖 Flutter 进程活着；暂停 / 提前结束 / 换预设就撤掉。
class FocusNative {
  FocusNative._();

  static const MethodChannel _channel = MethodChannel('com.example.studyapp/focus');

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

  static Future<void> schedule({
    required int endAtMs,
    required String title,
    required String body,
    bool? vibrateOnly,
  }) async {
    try {
      await _channel.invokeMethod<void>('schedule', <String, Object?>{
        'endAt': endAtMs,
        'title': title,
        'body': body,
        'vibrateOnly': vibrateOnly ?? false,
      });
    } catch (_) {
      // 原生不可用就只是少了提醒，计时本身照走
    }
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {
      // 同上
    }
  }

  /// 自检：立刻发一条和到点时一模一样的通知
  static Future<bool> testReminder({required String title, required String body, bool? vibrateOnly}) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('testReminder', <String, Object?>{
        'title': title,
        'body': body,
        'vibrateOnly': vibrateOnly ?? false,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 点提醒进应用：冷启动时取一次「是不是点通知进来的」
  static Future<bool> takePendingOpen() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('takePendingOpen');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 应用已经在跑时再点提醒：原生主动推一条 openFocus 过来
  static void listenOpenFocus(void Function() onOpen) {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'openFocus') onOpen();
      return null;
    });
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {
      // 打不开就算了
    }
  }
}

typedef FocusScheduleCall = Future<void> Function({
  required int endAtMs,
  required String title,
  required String body,
  bool? vibrateOnly,
});

typedef FocusTestReminderCall = Future<bool> Function({required String title, required String body, bool? vibrateOnly});

/// 可替换入口：widget 测试里整体换掉，避免真去碰平台通道
class FocusNativeBridge {
  FocusNativeBridge._();

  static FocusScheduleCall schedule = FocusNative.schedule;
  static Future<void> Function() cancel = FocusNative.cancel;
  static FocusTestReminderCall testReminder = FocusNative.testReminder;

  static void reset() {
    schedule = FocusNative.schedule;
    cancel = FocusNative.cancel;
    testReminder = FocusNative.testReminder;
  }
}
