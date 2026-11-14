import 'dart:convert';

import 'package:flutter/services.dart';

/// 倒计时的原生能力（Android）：通知 + 桌面小组件
///
/// 通道 `com.example.studyapp/countdown` 由 MainActivity 实现：
/// - `hasNotificationPermission` / `requestNotificationPermission`：Android 13+ 的
///   通知运行时权限；低于该版本时直接返回 true
/// - `schedule`：用 AlarmManager 设一个精确闹钟，到点由 `CountdownAlarmReceiver`
///   发通知（`id` 是事件 id 的稳定哈希，重排不会错位）
/// - `cancel` / `syncAlarms`：删除单个闹钟 / 用一份完整清单重建（开机、改数据后调用）
/// - `updateWidgets`：把一份快照 JSON 交给原生，写入原生 SharedPreferences
///   并立即刷新三种尺寸的小组件
///
/// 所有方法都能在「没有原生实现」的环境（单元测试、桌面版）里安全失败：
/// 捕获 `MissingPluginException` 后按「没做成」返回，不影响页面渲染。
class CountdownNative {
  CountdownNative._();

  static const MethodChannel channel = MethodChannel('com.example.studyapp/countdown');

  static Future<bool> hasNotificationPermission() async {
    try {
      final bool? v = await channel.invokeMethod<bool>('hasNotificationPermission');
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    try {
      final bool? v = await channel.invokeMethod<bool>('requestNotificationPermission');
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    try {
      final bool? v = await channel.invokeMethod<bool>('schedule', <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
        'at': at.millisecondsSinceEpoch,
      });
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> cancel(int id) async {
    try {
      await channel.invokeMethod<void>('cancel', <String, Object?>{'id': id});
    } on MissingPluginException {
      // 没有原生实现时忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 用一份完整清单重建所有闹钟（开机 / 数据变更后调用）
  static Future<void> syncAlarms(List<Map<String, Object?>> alarms) async {
    try {
      await channel.invokeMethod<void>('syncAlarms', <String, Object?>{'alarms': alarms});
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 推送桌面小组件快照
  static Future<void> updateWidgets(String json) async {
    try {
      await channel.invokeMethod<void>('updateWidgets', <String, Object?>{'json': json});
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 打开系统的通知设置页（用户拒绝过权限时给一条退路）
  static Future<void> openNotificationSettings() async {
    try {
      await channel.invokeMethod<void>('openNotificationSettings');
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 提醒自检：通知权限 / 通道设置 / 精确闹钟权限 / 已排闹钟
  ///
  /// 返回 null 表示拿不到（没有原生实现，或读取失败），页面按「未知」处理。
  static Future<Map<String, Object?>?> diagnose() async {
    try {
      final String? raw = await channel.invokeMethod<String>('diagnose');
      if (raw == null || raw.isEmpty) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) return decoded.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v));
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// 打开「闹钟与提醒」权限页（精确闹钟被关时用）
  static Future<void> openExactAlarmSettings() async {
    try {
      await channel.invokeMethod<void>('openExactAlarmSettings');
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 打开该机型的「自启动 / 后台运行」设置页；返回 false 表示没找到对应页面（已退到应用详情）
  static Future<bool> openAutoStartSettings() async {
    try {
      final bool? v = await channel.invokeMethod<bool>('openAutoStartSettings');
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// 请求把本应用排除在电池优化之外（划掉后台后仍能被闹钟拉起）
  static Future<void> openBatterySettings() async {
    try {
      await channel.invokeMethod<void>('openBatterySettings');
    } on MissingPluginException {
      // 忽略
    } on PlatformException {
      // 忽略
    }
  }

  /// 自检探针：15 秒后走一遍真实的「闹钟 → 接收器 → 通知」链路
  static Future<bool> testAlarm({required String title, required String body}) async {
    try {
      final bool? v = await channel.invokeMethod<bool>('testAlarm', <String, Object?>{'title': title, 'body': body});
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
