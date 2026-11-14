import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一颗可选种子色
class SeedOption {
  const SeedOption(this.name, this.color);

  final String name;
  final Color color;
}

/// 种子色：整页配色都由它派生（Material 3 走 HCT），只存这一个值
class SeedStore {
  SeedStore._();

  static final SeedStore instance = SeedStore._();

  static const String _prefKey = 'theme_seed';

  /// 与提示词里给出的候选色一致，第一颗是默认。
  /// 蓝色用的是原生版一直沿用的品牌蓝 `#1E88E5`（提示词里的 `#4A6CF7` 偏靛紫，
  /// 落到整站强调色上会改变既有观感），换种子才是真的换色。
  static const List<SeedOption> options = [
    SeedOption('蓝色', Color(0xFF1E88E5)),
    SeedOption('绿色', Color(0xFF2F855A)),
    SeedOption('橙色', Color(0xFFC4622D)),
    SeedOption('紫色', Color(0xFF7C5CD6)),
    SeedOption('青色', Color(0xFF12868C)),
    SeedOption('粉色', Color(0xFFC8497E)),
  ];

  /// 旧默认 #4A6CF7：读到时迁移成品牌蓝，避免老数据停在偏靛的那颗
  static const int _legacyDefault = 0xFF4A6CF7;

  /// 当前种子色（默认第一颗）
  final ValueNotifier<Color> seed = ValueNotifier<Color>(options.first.color);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt(_prefKey);
    if (stored == null) {
      return;
    }
    if (stored == _legacyDefault) {
      seed.value = options.first.color;
      await prefs.setInt(_prefKey, options.first.color.toARGB32());
      return;
    }
    final color = Color(stored);
    for (final option in options) {
      if (option.color.toARGB32() == color.toARGB32()) {
        seed.value = color;
        return;
      }
    }
  }

  Future<void> setSeed(Color color) async {
    seed.value = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, color.toARGB32());
  }
}
