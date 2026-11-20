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

  /// 目前只开放黑白一套，后续补充配色时在这张表里加即可，页面按表渲染。
  /// 黑白不是某一个固定灰值，而是交给 Material 3 从灰种子推导明暗两档的中性强调色。
  static const List<SeedOption> options = [
    SeedOption('黑白', AppPalette.monoSeed, mono: true),
  ];

  /// 当前种子色（默认第一颗：黑白）
  final ValueNotifier<Color> seed = ValueNotifier<Color>(options.first.color);

  /// 当前是否选中黑白方案
  bool get isMono => seed.value.toARGB32() == AppPalette.monoSeed.toARGB32();

  /// 读到已下线配色的存储值时静默回落到默认，并写回，避免下次启动又走一遍
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt(_prefKey);
    if (stored == null) {
      return;
    }
    final color = Color(stored);
    for (final option in options) {
      if (option.color.toARGB32() == color.toARGB32()) {
        seed.value = color;
        return;
      }
    }
    await prefs.setInt(_prefKey, seed.value.toARGB32());
  }

  Future<void> setSeed(Color color) async {
    seed.value = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, color.toARGB32());
  }
}
