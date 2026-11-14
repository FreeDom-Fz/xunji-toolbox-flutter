import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/pages/cognition_tree_page.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/pages/mine_page.dart';
import 'package:studyapp/theme/seed_store.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/glass_tab_bar.dart';

Future<void> openMine(WidgetTester tester) async {
  await tester.tap(find.text('我的'));
  await tester.pumpAndSettle();
}

Color mineSurface(WidgetTester tester) {
  final box = tester
      .widgetList<ColoredBox>(find.descendant(of: find.byType(MinePage), matching: find.byType(ColoredBox)))
      .first;
  return box.color;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
    SeedStore.instance.seed.value = SeedStore.options.first.color;
  });

  testWidgets('我的页按提示词排布：标题、外观三档、色板、通知列表、主按钮', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    expect(find.text('我的工作台'), findsOneWidget);
    expect(find.text('外观与主题'), findsOneWidget);
    expect(find.text('系统默认'), findsOneWidget);
    expect(find.text('浅色'), findsOneWidget);
    expect(find.text('深色'), findsOneWidget);
    expect(find.text('选择你喜欢的主题色'), findsOneWidget);
    expect(find.text('点一下，整页跟着换'), findsOneWidget);
    for (final option in SeedStore.options) {
      expect(find.text(option.name), findsOneWidget);
    }
    expect(find.text('通知与同步'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('应用这套配色'), 120, scrollable: find.byType(Scrollable).first);
    expect(find.text('应用这套配色'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切「深色」：档位写进 ThemeStore，整页底色换成深色 token', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(ThemeStore.instance.mode.value, ThemeMode.dark);
    final expected = ColorScheme.fromSeed(
      seedColor: SeedStore.instance.seed.value,
      brightness: Brightness.dark,
    ).surface;
    expect(mineSurface(tester), expected, reason: '整页底色要跟着换成深色表面色');
    expect(tester.takeException(), isNull);
  });

  testWidgets('点一颗新种子：整页配色跟着换，而不是只换按钮', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    final beforeCard = ColorScheme.fromSeed(
      seedColor: SeedStore.instance.seed.value,
      brightness: Brightness.light,
    ).surfaceContainer;

    final green = SeedStore.options[1];
    await tester.tap(find.text(green.name));
    await tester.pumpAndSettle();

    expect(SeedStore.instance.seed.value.toARGB32(), green.color.toARGB32());

    // 选中态要跟着走：绿色标签用 primary，原来那颗退回次要文字色
    Color labelColor(String name) {
      final animated = tester.widget<AnimatedDefaultTextStyle>(
        find.ancestor(of: find.text(name), matching: find.byType(AnimatedDefaultTextStyle)).first,
      );
      return animated.style.color!;
    }

    final scheme = ColorScheme.fromSeed(seedColor: green.color, brightness: Brightness.light);
    expect(labelColor(green.name), scheme.primary);
    expect(labelColor(SeedStore.options.first.name), scheme.onSurfaceVariant);

    final afterCard = ColorScheme.fromSeed(seedColor: green.color, brightness: Brightness.light).surfaceContainer;
    expect(afterCard, isNot(beforeCard));

    // 卡片实际用的就是新种子的 surfaceContainer，说明这层 token 真的铺到了组件上
    final cards = tester.widgetList<Container>(find.byType(Container)).where((c) {
      final decoration = c.decoration;
      return decoration is BoxDecoration && decoration.borderRadius == BorderRadius.circular(18);
    }).toList();
    expect(cards, isNotEmpty);
    final firstCard = cards.first.decoration! as BoxDecoration;
    expect(firstCard.color, afterCard);
    expect(tester.takeException(), isNull);
  });

  testWidgets('换种子色整站跟着换：主页主题、玻璃栏、认知树一起走', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final Color blue = SeedStore.options.first.color;
    final Color green = SeedStore.options[1].color;

    // 起始：整站强调色 = 蓝种子
    expect(Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary, blue);
    expect(tester.widget<GlassTabBar>(find.byType(GlassTabBar)).palette.brandBlue, blue);

    // 到「我的」页点绿色
    await openMine(tester);
    await tester.tap(find.text('绿色'));
    await tester.pumpAndSettle();

    // 回到主页：主题、玻璃栏、认知树入口卡的强调色都换成了绿种子
    await tester.tap(find.text('主页'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary, green);
    expect(tester.widget<GlassTabBar>(find.byType(GlassTabBar)).palette.brandBlue, green);

    // 认知树页也吃同一颗种子
    await tester.tap(find.text('认知树'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(CognitionTreePage))).colorScheme.primary, green);
    expect(tester.takeException(), isNull);
  });

  testWidgets('「系统默认」真的跟随系统亮度', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    ThemeStore.instance.mode.value = ThemeMode.system;
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await openMine(tester);

    final expected = ColorScheme.fromSeed(
      seedColor: SeedStore.instance.seed.value,
      brightness: Brightness.dark,
    ).surface;
    expect(mineSurface(tester), expected);

    // 系统切到浅色，页面自己跟着变，不需要再点一次
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    final expectedLight = ColorScheme.fromSeed(
      seedColor: SeedStore.instance.seed.value,
      brightness: Brightness.light,
    ).surface;
    expect(mineSurface(tester), expectedLight);
    expect(tester.takeException(), isNull);
  });
}
