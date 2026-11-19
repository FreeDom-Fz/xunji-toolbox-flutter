import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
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

  /// 黑白配色：不取任何彩色种子，用 Material 中性灰推导整套角色色。
  final bool mono;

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
    this.mono = false,
  });

  /// 黑白选项的存储标记。它不是最终强调色，只用来让 `SeedStore` 记住
  /// “用户选的是中性方案”；真正的明暗强调色由 `ColorScheme.fromSeed` 派生。
  static const Color monoSeed = Color(0xFF757575);

  /// 压在某个实心底色上的墨色（勾这类实心前景）。
  ///
  /// 勾原来一律用 `Colors.white`：彩色方案下强调色是中深调没问题，但黑白方案里
  /// 深色的 `brandBlueDark` 是 `#EDEDED`，白勾落在近白圆上等于看不见（用户实拍
  /// 反馈的正是这个）。按底色亮度反过来取墨色，任何配色下都保证对比。
  static Color inkOn(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? Colors.white
      : const Color(0xFF141414);

  /// 种子色 → 整套角色色 → 全站 palette。
  /// Material 3 的 `ColorScheme.fromSeed` 走 HCT，自带文字对比度保证；
  /// 彩色种子保留种子本身作强调色，深浅两档只是同一颗种子的两端（同一色相、换 tone）。
  /// 黑白种子则取 `fromSeed` 派生出的中性 primary，避免用纯灰做强调色时明暗两档都发灰。
  static AppPalette fromSeed(
    Color seed,
    Brightness brightness, {
    bool mono = false,
  }) {
    final bool isMono = mono || seed.toARGB32() == monoSeed.toARGB32();
    final String key =
        '${isMono ? 'mono' : seed.toARGB32()}-${brightness.index}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final bool dark = brightness == Brightness.dark;
    final s = ColorScheme.fromSeed(
      seedColor: isMono ? monoSeed : seed,
      brightness: brightness,
    );
    // `fromSeed` 对低饱和灰种子仍可能带出一点色相；黑白方案直接指定中性墨色，
    // 浅色用近黑、深色用近白，保证“黑白”是真的黑白。
    final Color monoInk = dark
        ? const Color(0xFFEDEDED)
        : const Color(0xFF1A1A1A);
    final Color accent = isMono ? monoInk : seed;
    final Color accentStrong = isMono
        ? monoInk
        : _shift(seed, dark ? 0.16 : -0.14);
    final Color tile = isMono
        ? (dark ? const Color(0xFF262626) : const Color(0xFFECECEC))
        : Color.alphaBlend(
            seed.withValues(alpha: dark ? 0.20 : 0.14),
            s.surface,
          );

    final Color surface = isMono
        ? (dark ? const Color(0xFF0F0F0F) : const Color(0xFFFFFFFF))
        : s.surface;
    final Color surfaceContainer = isMono
        ? (dark ? const Color(0xFF1A1A1A) : const Color(0xFFF2F2F2))
        : s.surfaceContainer;
    final Color textPrimary = isMono
        ? (dark ? const Color(0xFFF0F0F0) : const Color(0xFF141414))
        : s.onSurface;
    final Color textSecondary = isMono
        ? (dark ? const Color(0xFFB3B3B3) : const Color(0xFF4D4D4D))
        : s.onSurfaceVariant;
    final Color textTertiary = isMono
        ? (dark ? const Color(0xFF8C8C8C) : const Color(0xFF737373))
        : s.outline;
    final Color cardStroke = isMono
        ? (dark ? const Color(0xFF2E2E2E) : const Color(0xFFE6E6E6))
        : s.outlineVariant;
    final Color searchBarBg = isMono
        ? (dark ? const Color(0xFF232323) : const Color(0xFFF5F5F5))
        : s.surfaceContainerHigh;
    final Color sheetBg = isMono
        ? (dark ? const Color(0xFF161616) : const Color(0xFFFAFAFA))
        : s.surfaceContainerLow;

    final p = AppPalette(
      brandBlue: accent,
      brandBlueDark: accentStrong,
      surface: surface,
      surfaceContainer: surfaceContainer,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textTertiary: textTertiary,
      cardStroke: cardStroke,
      searchBarBg: searchBarBg,
      iconTileBg: tile,
      sheetBg: sheetBg,
      danger: s.error,
      mono: isMono,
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

  /// 默认种子：黑白（与「我的」页第一颗色点一致），Theme 上没有扩展时用它兜底
  static const Color defaultSeed = monoSeed;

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
  );
}

/// 主题切换按钮的专用色（两套主题各自固定，不参与调色）
class ToggleColors {
  static const buttonLightTheme = Color(0xFFFFFFFF); // 浅色主题：白底 + 月亮
  static const buttonDarkTheme = Color(0xFF0F1319); // 深色主题：黑底 + 太阳
  static const sun = Color(0xFFFFB302);
  static const moon = Color(0xFF4A7DFF);

  // 黑白配色下按钮也走中性墨色，不留下蓝月亮 / 金太阳。
  static const monoButtonDark = Color(0xFF0F0F0F);
  static const monoIconLight = Color(0xFF1A1A1A);
  static const monoIconDark = Color(0xFFEDEDED);
}

/// 当前种子色挂在 Theme 上：所有页面都从它派生 palette，换种子整站跟着换。
/// 用 ThemeExtension 而不是全局单例，是为了让「我的」页自己那层 `AnimatedTheme`
/// 也能把种子一起插值，切种子时颜色是渐变过去的，不是硬切。
class AppSeedColor extends ThemeExtension<AppSeedColor> {
  const AppSeedColor({required this.seed, this.mono = false});

  final Color seed;
  final bool mono;

  static AppSeedColor? maybeOf(BuildContext context) =>
      Theme.of(context).extension<AppSeedColor>();

  static Color of(BuildContext context) =>
      maybeOf(context)?.seed ?? AppPalette.defaultSeed;

  @override
  AppSeedColor copyWith({Color? seed, bool? mono}) =>
      AppSeedColor(seed: seed ?? this.seed, mono: mono ?? this.mono);

  @override
  AppSeedColor lerp(ThemeExtension<AppSeedColor>? other, double t) {
    if (other is! AppSeedColor) return this;
    return AppSeedColor(
      seed: Color.lerp(seed, other.seed, t) ?? seed,
      mono: t < 0.5 ? mono : other.mono,
    );
  }
}

/// 全站取色入口：种子色 + 当前亮度 → 一整套角色色。
/// 页面只读 `paletteOf(context)` 拿到的东西，不自己写死颜色。
AppPalette paletteOf(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  final AppSeedColor? ext = AppSeedColor.maybeOf(context);
  return AppPalette.fromSeed(
    ext?.seed ?? AppPalette.defaultSeed,
    brightness,
    mono: ext?.mono ?? false,
  );
}

/// 弹窗操作按钮：比默认更紧凑，保证三个中文按钮能在一行内排开
ButtonStyle dialogActionStyle(AppPalette p, {Color? color}) =>
    TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size(0, 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      foregroundColor: color ?? p.brandBlueDark,
    );

/// 弹窗标题 / 正文统一字号（对齐原生版的视觉层级）
TextStyle dialogTitleStyle(AppPalette p) =>
    TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.textPrimary);

TextStyle dialogBodyStyle(AppPalette p) =>
    TextStyle(fontSize: 15, height: 1.5, color: p.textSecondary);

/// 底部提示条：没配主题时 Material 取 `inverseSurface`，深色主题会翻成
/// 浅底深字，在这套深灰界面里像贴了张白纸条。这里两个主题都钉成深灰底白字，
/// 靠一行细描边和背景分层，全站的 SnackBar 共用这一套。
SnackBarThemeData appSnackBarTheme(AppPalette p, Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  return SnackBarThemeData(
    backgroundColor: dark ? const Color(0xFF2C2C2E) : const Color(0xFF24272E),
    contentTextStyle: TextStyle(
      color: dark ? const Color(0xFFF2F2F7) : const Color(0xFFF4F5F7),
      fontSize: 13.5,
      height: 1.35,
    ),
    actionTextColor: Color.lerp(p.brandBlue, Colors.white, dark ? 0.5 : 0.35)!,
    elevation: dark ? 0 : 6,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: dark ? const Color(0xFF3A3A3C) : const Color(0xFF373B44),
      ),
    ),
  );
}

ThemeData buildAppTheme(AppPalette p, Brightness brightness) {
  ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: p.brandBlue,
        brightness: brightness,
      ).copyWith(
        primary: p.brandBlue,
        onPrimary:
            ThemeData.estimateBrightnessForColor(p.brandBlue) == Brightness.dark
            ? Colors.white
            : Colors.black,
        secondary: p.brandBlueDark,
        surface: p.surface,
        onSurface: p.textPrimary,
        error: p.danger,
      );

  // 黑白方案不能只换 primary：`fromSeed` 对灰种子仍给出一套带冷色的 container。
  // 这里把会被 Material 组件和页面直接读取的容器/描边/文字角色全部钉成中性色。
  if (p.mono) {
    scheme = scheme.copyWith(
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.sheetBg,
      surfaceContainer: p.surfaceContainer,
      surfaceContainerHigh: p.searchBarBg,
      surfaceContainerHighest: p.iconTileBg,
      onSurfaceVariant: p.textSecondary,
      outline: p.textTertiary,
      outlineVariant: p.cardStroke,
      primaryContainer: p.surfaceContainer,
      onPrimaryContainer: p.textPrimary,
      secondaryContainer: p.surfaceContainer,
      onSecondaryContainer: p.textPrimary,
      tertiary: p.brandBlueDark,
      onTertiary: scheme.onPrimary,
      surfaceTint: p.brandBlue,
      inverseSurface: p.textPrimary,
      onInverseSurface: p.surface,
      inversePrimary: p.textPrimary,
    );
  }

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.surface,
    // 种子色随 Theme 下发，paletteOf(context) 在全站拿到同一套推导结果
    extensions: <ThemeExtension<dynamic>>[
      AppSeedColor(seed: p.brandBlue, mono: p.mono),
    ],
    fontFamilyFallback: const [
      'PingFang SC',
      'Microsoft YaHei',
      'Noto Sans CJK SC',
    ],
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.brandBlue,
      selectionColor: p.brandBlue.withValues(alpha: 0.25),
      selectionHandleColor: p.brandBlue,
    ),
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    // 二级页转场改成 iOS 的横向 push：新页从右滑入，旧页往左退一小段并压暗。
    // Material 默认是纵向抬起 + 淡入，两种手感差得很远，用户在进第一个详情页时
    // 就能分辨。原样保留 iOS/macOS 平台的 builder，避免在别的平台上反向覆盖。
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
      },
    ),
    snackBarTheme: appSnackBarTheme(p, brightness),
  );
}
