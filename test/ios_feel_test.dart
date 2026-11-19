import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/search/search_page.dart';
import 'package:studyapp/theme/app_scroll_behavior.dart';
import 'package:studyapp/theme/theme_store.dart';

/// 全站的 iOS 手感由主题和 ScrollBehavior 两处参数决定，这两处是纯配置，
/// 没法靠截图判断（合成手势在模拟器上抓不到中间帧），所以直接断言配置本身。
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  testWidgets('二级页转场走 iOS 的横向 push', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final BuildContext ctx = tester.element(find.byType(Scaffold).first);
    final PageTransitionsTheme transitions = Theme.of(ctx).pageTransitionsTheme;

    // Android 是主战场：这里必须是 Cupertino 的 push，而不是 Material 的
    // 纵向抬起 + 淡入
    expect(
      transitions.builders[TargetPlatform.android],
      isA<CupertinoPageTransitionsBuilder>(),
    );
    expect(
      transitions.builders[TargetPlatform.iOS],
      isA<CupertinoPageTransitionsBuilder>(),
    );
  });

  testWidgets('滚动挂 iOS 的橡皮筋并关掉 Android 的拉伸辉光', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final ScrollBehavior behavior = ScrollConfiguration.of(
      tester.element(find.byType(Scaffold).first),
    );
    expect(behavior, isA<AppScrollBehavior>());

    final ScrollPhysics physics = behavior.getScrollPhysics(
      tester.element(find.byType(Scaffold).first),
    );
    expect(physics, isA<BouncingScrollPhysics>());
    // 内容不满一屏也要能拽出来，这是 iOS 列表的固有行为
    expect(physics.parent, isA<AlwaysScrollableScrollPhysics>());
  });

  testWidgets('首页的纵向滚动实际用的是这套 physics', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final Finder vertical = find.byWidgetPredicate(
      (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    expect(vertical, findsWidgets);

    final ScrollableState state = tester.state<ScrollableState>(vertical.last);
    expect(state.position.physics, isA<BouncingScrollPhysics>());
  });

  /// 这条是关键：`CupertinoPageTransitionsBuilder` 挂在 pageTransitionsTheme 上时，
  /// 即使 route 是 MaterialPageRoute，`CupertinoRouteTransitionMixin.buildPageTransitions`
  /// 也会把 `_CupertinoBackGestureDetector` 包进去——左边缘右滑能 pop。
  /// 只换动画不换手势是最容易漏的一处「抄了皮没抄骨」。
  testWidgets('二级页能从左边缘右滑返回', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('home_search')));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);

    // 先确认这条 route 允许边缘返回：为 false 说明是 route 被禁用，
    // 为 true 但拖不动则说明是手势识别的问题，两者修法完全不同
    final ModalRoute<dynamic>? route = ModalRoute.of(
      tester.element(find.byType(SearchPage)),
    );
    expect(route, isNotNull);
    expect(route!.popGestureEnabled, isTrue);

    // 分步拖动，更接近真实手指。总位移必须拖过屏宽一半——Cupertino 的
    // 返回手势在 0.5 处判定，没过半松手会回弹，不是手势没响应
    final TestGesture gesture = await tester.startGesture(
      const Offset(3, 300),
    );
    await tester.pump();
    for (final double dx in <double>[30, 200, 250, 200]) {
      await gesture.moveBy(Offset(dx, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(SearchPage), findsNothing);
  });
}
