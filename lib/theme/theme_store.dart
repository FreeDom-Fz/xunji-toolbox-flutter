import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 外观档位：浅色 / 深色 / 跟随系统。默认跟随系统。
class ThemeStore {
  ThemeStore._();

  static final ThemeStore instance = ThemeStore._();

  static const String _prefKey = 'theme_mode';

  final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw == 'dark') {
      mode.value = ThemeMode.dark;
    } else if (raw == 'light') {
      mode.value = ThemeMode.light;
    } else {
      mode.value = ThemeMode.system;
    }
  }

  /// 主页换肤动画铺满时提交，等价于显式指定深浅
  Future<void> setDark(bool dark) => setMode(dark ? ThemeMode.dark : ThemeMode.light);

  Future<void> setMode(ThemeMode value) async {
    mode.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, switch (value) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    });
  }
}
