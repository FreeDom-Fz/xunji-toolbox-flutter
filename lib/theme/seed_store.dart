import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// 一颗可选种子色
class SeedOption {
  const SeedOption(this.name, this.color, {this.mono = false});

  final String name;
  final Color color;

  /// 黑白是中性方案：存储值只是标记，真正的灰阶由 `ColorScheme.fromSeed` 派生。
  final bool mono;
}

/// 种子色：整页配色都由它派生（Material 3 走 HCT），只存这一个值
class SeedStore {
  SeedStore._();

  static final SeedStore instance = SeedStore._();

  static const String _prefKey = 'theme_seed';

  /// 第一颗是默认的黑白；其余彩色种子沿用原品牌色。
  /// 黑白不是某一个固定灰值，而是交给 Material 3 从灰种子推导明暗两档的中性强调色。
  static const List<SeedOption> options = [
    SeedOption('黑白', AppPalette.monoSeed, mono: true),
    SeedOption('蓝色', Color(0xFF1E88E5)),
    SeedOption('绿色', Color(0xFF2F855A)),
    SeedOption('橙色', Color(0xFFC4622D)),
    SeedOption('紫色', Color(0xFF7C5CD6)),
    SeedOption('青色', Color(0xFF12868C)),
    SeedOption('粉色', Color(0xFFC8497E)),
  ];

  /// 旧默认 #4A6CF7：读到时迁移成品牌蓝，避免老数据停在偏靛的那颗
  static const int _legacyDefault = 0xFF4A6CF7;

  /// 当前种子色（默认第一颗：黑白）
  final ValueNotifier<Color> seed = ValueNotifier<Color>(options.first.color);

  /// 当前是否选中黑白方案
  bool get isMono => seed.value.toARGB32() == AppPalette.monoSeed.toARGB32();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt(_prefKey);
    if (stored == null) {
      return;
    }
    if (stored == _legacyDefault) {
      seed.value = options[1].color;
      await prefs.setInt(_prefKey, options[1].color.toARGB32());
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
