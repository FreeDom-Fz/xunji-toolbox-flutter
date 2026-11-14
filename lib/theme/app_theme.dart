import 'package:flutter/material.dart';

/// 全站配色：与原生版 values / values-night 一一对应
class AppPalette {
  final Color brandBlue;
  final Color brandBlueDark;
  final Color surface;
  final Color surfaceContainer;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color cardStroke;
  final Color searchBarBg;
  final Color iconTileBg;
  final Color sheetBg;
  final Color danger;

  final Color glassFillTop;
  final Color glassFillBottom;
  final Color glassBorderTop;
  final Color glassBorderBottom;
  final Color glassRim;
  final Color glassInnerShadow;
  final Color glassSpecular;
  final Color glassCapsuleTop;
  final Color glassCapsuleBottom;
  final Color glassCapsuleStroke;
  final Color glassTabActive;
  final Color glassTabInactive;

  const AppPalette({
    required this.brandBlue,
    required this.brandBlueDark,
    required this.surface,
    required this.surfaceContainer,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.cardStroke,
    required this.searchBarBg,
    required this.iconTileBg,
    required this.sheetBg,
    required this.danger,
    required this.glassFillTop,
    required this.glassFillBottom,
    required this.glassBorderTop,
    required this.glassBorderBottom,
    required this.glassRim,
    required this.glassInnerShadow,
    required this.glassSpecular,
    required this.glassCapsuleTop,
    required this.glassCapsuleBottom,
    required this.glassCapsuleStroke,
    required this.glassTabActive,
    required this.glassTabInactive,
  });

  /// 种子色 → 整套角色色 → 全站 palette。
  /// Material 3 的 `ColorScheme.fromSeed` 走 HCT，自带文字对比度保证；
  /// 强调色（brandBlue）保留种子本身，深浅两档只是同一颗种子的两端（同一色相、换 tone）。
  static AppPalette fromSeed(Color seed, Brightness brightness) {
    final String key = '${seed.toARGB32()}-${brightness.index}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final bool dark = brightness == Brightness.dark;
    final s = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    final tile = Color.alphaBlend(seed.withValues(alpha: dark ? 0.20 : 0.14), s.surface);

    final p = AppPalette(
      brandBlue: seed,
      brandBlueDark: _shift(seed, dark ? 0.16 : -0.14),
      surface: s.surface,
      surfaceContainer: s.surfaceContainer,
      textPrimary: s.onSurface,
      textSecondary: s.onSurfaceVariant,
      textTertiary: s.outline,
      cardStroke: s.outlineVariant,
      searchBarBg: s.surfaceContainerHigh,
      iconTileBg: tile,
      sheetBg: s.surfaceContainerLow,
      danger: s.error,
      // 液态玻璃：底色从表面色派生，胶囊和反光跟着种子色的色相
      glassFillTop: s.surfaceContainer.withValues(alpha: dark ? 0.88 : 0.90),
      glassFillBottom: Color.alphaBlend(
        seed.withValues(alpha: dark ? 0.12 : 0.10),
        s.surfaceContainer,
      ).withValues(alpha: dark ? 0.62 : 0.60),
      glassBorderTop: Colors.white.withValues(alpha: dark ? 0.38 : 0.78),
      glassBorderBottom: (dark ? Colors.white : const Color(0xFF455A75)).withValues(alpha: dark ? 0.10 : 0.18),
      glassRim: Colors.white.withValues(alpha: dark ? 0.30 : 0.88),
      glassInnerShadow: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
      glassSpecular: Colors.white.withValues(alpha: dark ? 0.10 : 0.18),
      glassCapsuleTop: seed.withValues(alpha: dark ? 0.30 : 0.28),
      glassCapsuleBottom: seed.withValues(alpha: dark ? 0.16 : 0.14),
      glassCapsuleStroke: Colors.white.withValues(alpha: dark ? 0.36 : 0.46),
      glassTabActive: _shift(seed, dark ? 0.18 : -0.14),
      glassTabInactive: s.onSurfaceVariant,
    );
    if (_cache.length > 24) _cache.clear();
    _cache[key] = p;
    return p;
  }

  static final Map<String, AppPalette> _cache = <String, AppPalette>{};

  /// 同一色相上提亮 / 压暗，用来做 `brandBlueDark` 这类「同色不同 tone」的角色色
  static Color _shift(Color c, double delta) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
  }

  /// 默认种子（与「我的」页第一颗色点一致），Theme 上没有扩展时用它兜底
  static const Color defaultSeed = Color(0xFF1E88E5);

  static const light = AppPalette(
    brandBlue: Color(0xFF1E88E5),
    brandBlueDark: Color(0xFF1565C0),
    surface: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFF3F6F9),
    textPrimary: Color(0xFF16181D),
    textSecondary: Color(0xFF6B7280),
    textTertiary: Color(0xFF9AA1AC),
    cardStroke: Color(0xFFE6EAF0),
    searchBarBg: Color(0xFFF2F4F7),
    iconTileBg: Color(0xFFE3F0FD),
    sheetBg: Color(0xFFFFFFFF),
    danger: Color(0xFFE5484D),
    glassFillTop: Color(0xE0FFFFFF),
    glassFillBottom: Color(0xA6E4EDF9),
    glassBorderTop: Color(0xCCFFFFFF),
    glassBorderBottom: Color(0x2E455A75),
    glassRim: Color(0xE6FFFFFF),
    glassInnerShadow: Color(0x1A2B4058),
    glassSpecular: Color(0x2EFFFFFF),
    glassCapsuleTop: Color(0x4D1E88E5),
    glassCapsuleBottom: Color(0x241E88E5),
    glassCapsuleStroke: Color(0x80FFFFFF),
    glassTabActive: Color(0xFF1565C0),
    glassTabInactive: Color(0xFF59616D),
  );

  static const dark = AppPalette(
    brandBlue: Color(0xFF1E88E5),
    brandBlueDark: Color(0xFF64B5F6),
    surface: Color(0xFF0F1319),
    surfaceContainer: Color(0xFF161B24),
    textPrimary: Color(0xFFF2F4F8),
    textSecondary: Color(0xFFA9B0BD),
    textTertiary: Color(0xFF7A828F),
    cardStroke: Color(0xFF2A3140),
    searchBarBg: Color(0xFF1E2431),
    iconTileBg: Color(0xFF1B2A3D),
    sheetBg: Color(0xFF1B2230),
    danger: Color(0xFFFF6B70),
    glassFillTop: Color(0xD91E2431),
    glassFillBottom: Color(0x99151A24),
    glassBorderTop: Color(0x66FFFFFF),
    glassBorderBottom: Color(0x1AFFFFFF),
    glassRim: Color(0x4DFFFFFF),
    glassInnerShadow: Color(0x33000000),
    glassSpecular: Color(0x1AFFFFFF),
    glassCapsuleTop: Color(0x4D64B5F6),
    glassCapsuleBottom: Color(0x2664B5F6),
    glassCapsuleStroke: Color(0x66FFFFFF),
    glassTabActive: Color(0xFF90CAF9),
    glassTabInactive: Color(0xFFA6AFBD),
  );
}

/// 主题切换按钮的专用色（两套主题各自固定，不参与调色）
class ToggleColors {
  static const buttonLightTheme = Color(0xFF16181D); // 浅色主题下的深圆底
  static const buttonDarkTheme = Color(0xFFF5F7FB); // 深色主题下的浅圆底
  static const sun = Color(0xFFFFB302);
  static const moon = Color(0xFF4A7DFF);
}

/// 当前种子色挂在 Theme 上：所有页面都从它派生 palette，换种子整站跟着换。
/// 用 ThemeExtension 而不是全局单例，是为了让「我的」页自己那层 `AnimatedTheme`
/// 也能把种子一起插值，切种子时颜色是渐变过去的，不是硬切。
class AppSeedColor extends ThemeExtension<AppSeedColor> {
  const AppSeedColor({required this.seed});

  final Color seed;

  static Color of(BuildContext context) => Theme.of(context).extension<AppSeedColor>()?.seed ?? AppPalette.defaultSeed;

  @override
  AppSeedColor copyWith({Color? seed}) => AppSeedColor(seed: seed ?? this.seed);

  @override
  AppSeedColor lerp(ThemeExtension<AppSeedColor>? other, double t) {
    if (other is! AppSeedColor) return this;
    return AppSeedColor(seed: Color.lerp(seed, other.seed, t) ?? seed);
  }
}

/// 全站取色入口：种子色 + 当前亮度 → 一整套角色色。
/// 页面只读 `paletteOf(context)` 拿到的东西，不自己写死颜色。
AppPalette paletteOf(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  return AppPalette.fromSeed(AppSeedColor.of(context), brightness);
}

/// 弹窗操作按钮：比默认更紧凑，保证三个中文按钮能在一行内排开
ButtonStyle dialogActionStyle(AppPalette p, {Color? color}) => TextButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 8),
  minimumSize: const Size(0, 40),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
  foregroundColor: color ?? p.brandBlueDark,
);

/// 弹窗标题 / 正文统一字号（对齐原生版的视觉层级）
TextStyle dialogTitleStyle(AppPalette p) => TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.textPrimary);

TextStyle dialogBodyStyle(AppPalette p) => TextStyle(fontSize: 15, height: 1.5, color: p.textSecondary);

ThemeData buildAppTheme(AppPalette p, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: p.brandBlue, brightness: brightness).copyWith(
    primary: p.brandBlue,
    onPrimary: Colors.white,
    secondary: p.brandBlueDark,
    surface: p.surface,
    onSurface: p.textPrimary,
    error: p.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.surface,
    // 种子色随 Theme 下发，paletteOf(context) 在全站拿到同一套推导结果
    extensions: <ThemeExtension<dynamic>>[AppSeedColor(seed: p.brandBlue)],
    fontFamilyFallback: const ['PingFang SC', 'Microsoft YaHei', 'Noto Sans CJK SC'],
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.brandBlue,
      selectionColor: p.brandBlue.withValues(alpha: 0.25),
      selectionHandleColor: p.brandBlue,
    ),
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
  );
}
