import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';

/// 记账模块的原生能力：指纹/面容解锁、桌面快捷方式入口
///
/// 通道 `com.example.studyapp/ledger` 由 MainActivity 实现：
/// - isBiometricAvailable：设备是否有可用的生物识别（未录入指纹时为 false）
/// - authenticate：弹系统生物识别，成功返回 true；用户取消/失败返回 false
/// - pendingShortcut：启动时带上来的快捷方式（expense / income / month），取一次即清空
/// - 元素级回调 `shortcut`：应用已在运行时再次点快捷方式
class LedgerNative {
  static const MethodChannel channel = MethodChannel('com.example.studyapp/ledger');

  static Future<bool> isBiometricAvailable() async {
    try {
      final bool? v = await channel.invokeMethod<bool>('isBiometricAvailable');
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> authenticate({required String title, required String subtitle}) async {
    try {
      final bool? v = await channel.invokeMethod<bool>('authenticate', <String, String>{
        'title': title,
        'subtitle': subtitle,
        'cancel': LanguageStore.instance.isEnglish ? 'Cancel' : '取消',
      });
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// 取启动快捷方式（取完清空，避免重复进入）
  static Future<String?> takePendingShortcut() async {
    try {
      final String? v = await channel.invokeMethod<String>('pendingShortcut');
      return (v == null || v.isEmpty) ? null : v;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 应用运行中再次点快捷方式时触发（MainActivity 的 onNewIntent 转发）
  static void listenShortcut(void Function(String shortcut) onShortcut) {
    channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'shortcut') {
        final Object? arg = call.arguments;
        final String value = arg is String ? arg : '$arg';
        if (value.isNotEmpty) onShortcut(value);
      }
      return null;
    });
  }

  /// 系统通知权限（13+ 是运行时权限，也可能被系统设置整体关掉）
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

  /// 申请通知权限（走 MainActivity 里那套统一的权限请求）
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

  /// 把固定支出的每月提醒整表推给原生（先撤旧再挂新），返回实际挂上的条数
  static Future<int> syncFixedAlarms(List<Map<String, Object>> alarms) async {
    try {
      final int? v = await channel.invokeMethod<int>('syncAlarms', <String, Object>{'alarms': alarms});
      return v ?? 0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  /// 自检：15 秒后弹一条测试通知，验完整链路
  static Future<bool> testAlarm({required String title, required String body}) async {
    try {
      final bool? v = await channel.invokeMethod<bool>('testAlarm', <String, String>{'title': title, 'body': body});
      return v ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
