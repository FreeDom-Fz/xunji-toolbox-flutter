import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 界面语言。目前开放两种，切换后整站文案与系统组件一起走
enum AppLanguage { zh, en }

extension AppLanguageX on AppLanguage {
  Locale get locale => switch (this) {
    AppLanguage.zh => const Locale('zh', 'CN'),
    AppLanguage.en => const Locale('en', 'US'),
  };

  /// 语言选择页上显示的写法：各语言用自己的名字，不随界面语言改写
  String get label => switch (this) {
    AppLanguage.zh => '简体中文',
    AppLanguage.en => 'English',
  };
}

/// 语言存储：只存一个值，`load()` 在冷启动时读一次
class LanguageStore {
  LanguageStore._();

  static final LanguageStore instance = LanguageStore._();

  static const String _prefKey = 'app_language';

  final ValueNotifier<AppLanguage> language = ValueNotifier<AppLanguage>(
    AppLanguage.zh,
  );

  bool get isEnglish => language.value == AppLanguage.en;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_prefKey);
    if (stored == 'en') {
      language.value = AppLanguage.en;
    }
  }

  Future<void> setLanguage(AppLanguage value) async {
    language.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, value == AppLanguage.en ? 'en' : 'zh');
  }
}
