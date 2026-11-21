import 'package:flutter/services.dart';

/// 四项系统授权的当前状态。取不到（非 Android / 通道异常）时整条为 null，
/// 页面会按「状态未知」处理，不会把「查不到」误报成「没开」。
class PermissionSnapshot {
  const PermissionSnapshot({
    required this.notifications,
    required this.exactAlarm,
    required this.batteryUnrestricted,
    required this.biometric,
  });

  final bool notifications;
  final bool exactAlarm;
  final bool batteryUnrestricted;
  final bool biometric;

  static PermissionSnapshot? fromMap(Object? raw) {
    if (raw is! Map) return null;
    bool read(String key) => raw[key] == true;
    return PermissionSnapshot(
      notifications: read('notifications'),
      exactAlarm: read('exactAlarm'),
      batteryUnrestricted: read('batteryUnrestricted'),
      biometric: read('biometric'),
    );
  }
}

/// 权限管理页的原生口子：读四项状态、按项跳系统设置。
class PermissionService {
  PermissionService._();

  static const MethodChannel _channel = MethodChannel(
    'com.example.studyapp/permissions',
  );

  static Future<PermissionSnapshot?> load() async {
    try {
      return PermissionSnapshot.fromMap(await _channel.invokeMethod<Object?>('snapshot'));
    } catch (_) {
      return null;
    }
  }

  /// [target] 取 notifications / exactAlarm / battery / biometric / other。
  /// 原生侧打不开对应页时会退到应用详情页，所以这里只要吞掉异常就够了。
  static Future<void> open(String target) async {
    try {
      await _channel.invokeMethod<bool>('open', <String, Object?>{'target': target});
    } catch (_) {
      // 跳转失败不打断页面，用户还能从状态栏里看出来没生效
    }
  }
}
