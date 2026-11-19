import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/app_tab_bar.dart';
import 'package:studyapp/widgets/glass_surface.dart';
import 'package:studyapp/widgets/theme_button.dart';

/// 换肤不闪：底栏是「整屏铺满那一帧」一次性换到新配色，
/// 不能在这之后再由 AnimatedContainer 慢慢补间（那一下就是肉眼看到的闪）。
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  // 换肤时页面上下叠了两套场景，取最上面那套（正在显示）的底栏。
  AppPalette paletteNow(WidgetTester tester) =>
      paletteOf(tester.element(find.byType(AppTabBar).first));

  /// 底栏染色层的实际底色：玻璃可用时取 GlassSurface 的 fill，
  /// 测试环境（非 Impeller）走模糊降级，取那一层 DecoratedBox 的底色。
  Color? barColor(WidgetTester tester) {
    final Finder finder = find.byKey(AppTabBar.fillKey);
    if (finder.evaluate().isEmpty) return null;
    final Widget w = tester.widget<Widget>(finder.first);
    if (w is GlassSurface) return w.fill;
    if (w is DecoratedBox) {
      final Decoration d = w.decoration;
      if (d is BoxDecoration) return d.color;
    }
    return null;
  }

  /// 选中态整项胶囊的颜色（浅色白 0.70、深色白 0.12）。
  /// 底栏三个 item 的 AnimatedContainer 都铺满项目、圆角统一 28，
  /// 未选中那两颗是透明，取到有色的那颗就是当前选中项。
  Color? discColor(WidgetTester tester) {
    final Finder capsules = find.descendant(
      of: find.byType(AppTabBar).first,
      matching: find.byType(AnimatedContainer),
    );
    for (final AnimatedContainer c in tester.widgetList<AnimatedContainer>(
      capsules,
    )) {
      final Decoration? d = c.decoration;
      if (d is BoxDecoration && d.color != Colors.transparent) return d.color;
    }
    return null;
  }

  testWidgets('铺满那一帧底栏就落在新配色，不留在旧色上补间', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final AppPalette lightPalette = paletteNow(tester);
    expect(
      barColor(tester),
      Colors.white.withValues(alpha: AppTabBar.lightFillAlpha),
    );
    expect(
      discColor(tester),
      Colors.white.withValues(alpha: AppTabBar.selectedWhiteAlphaLight),
    );

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 400ms：扩散还没铺满，底栏仍是整套浅色（不能提前混进深色）
    await tester.pump(const Duration(milliseconds: 380));
    expect(
      barColor(tester),
      Colors.white.withValues(alpha: AppTabBar.lightFillAlpha),
    );
    expect(
      discColor(tester),
      Colors.white.withValues(alpha: AppTabBar.selectedWhiteAlphaLight),
    );

    // 880ms：还差一点，主题仍未提交，底栏也还该是浅色
    await tester.pump(const Duration(milliseconds: 480));
    expect(
      barColor(tester),
      Colors.white.withValues(alpha: AppTabBar.lightFillAlpha),
    );

    // 900ms：铺满、主题提交，底栏同一帧就是新配色
    await tester.pump(const Duration(milliseconds: 40));
    final AppPalette darkPalette = paletteNow(tester);
    expect(darkPalette.surfaceContainer, isNot(lightPalette.surfaceContainer));
    expect(
      barColor(tester),
      darkPalette.surfaceContainer.withValues(alpha: AppTabBar.darkFillAlpha),
    );
    expect(
      discColor(tester),
      Colors.white.withValues(alpha: AppTabBar.selectedWhiteAlphaDark),
    );

    // 再等一轮：颜色必须原地不动，不能自己再淡一遍
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      barColor(tester),
      darkPalette.surfaceContainer.withValues(alpha: AppTabBar.darkFillAlpha),
    );
    expect(
      discColor(tester),
      Colors.white.withValues(alpha: AppTabBar.selectedWhiteAlphaDark),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('从「我的」改外观，首页主题按钮跟着变，不留上一轮动画的底色', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    // 首页点一次：浅色 -> 深色
    await tester.tap(find.byType(ThemeButton));
    await tester.pumpAndSettle();
    expect(tester.widget<ThemeButton>(find.byType(ThemeButton)).dark, isTrue);
    expect(find.byKey(const Key('theme-icon-sun')), findsOneWidget);

    // 「我的」页的外观档位不走首页那个按钮，直接改 ThemeStore
    ThemeStore.instance.setMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(tester.widget<ThemeButton>(find.byType(ThemeButton)).dark, isFalse);
    expect(find.byKey(const Key('theme-icon-moon')), findsOneWidget);
    expect(
      (tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: find.byKey(const Key('theme-button-disc')),
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration)
          .color,
      ToggleColors.buttonLightTheme,
    );
  });
}
