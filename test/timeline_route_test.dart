import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/memo/pages/memo_page.dart';
import 'package:studyapp/search/today_page.dart';
import 'package:studyapp/theme/app_theme.dart';

/// 记录页时间线改成「抽屉按钮按类型分流」之后的回归：
/// 便签要能定位到具体那条，抽屉按钮文案与去向要能分开。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MemoStore.instance.resetForTest();
    await MemoStore.instance.load();
    await CheckInStore.instance.load(force: true);
  });

  testWidgets('便签页把目标那条滚到屏幕中间', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final MemoStore store = MemoStore.instance;
    // 六十天各一条：只构建到视口附近的分组，目标那条一开始根本没建出来，
    // 正好压住「目标在屏幕外」这条最容易翻车的路径。
    for (int i = 0; i < 60; i++) {
      final DateTime day = DateTime(2026, 11, 19).subtract(
        Duration(days: i),
      );
      await store.upsert(
        MemoItem(
          id: 'm$i',
          kind: MemoKind.quick,
          text: '记录$i',
          createdAt: day.add(const Duration(hours: 9)),
          updatedAt: day.add(const Duration(hours: 9)),
        ),
        touch: false,
      );
    }

    final ThemeData theme = buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    );
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const MemoPage(focusId: 'm30')),
    );
    // 定位是「一帧一跳屏、跳到了再精确落位」，逐帧推进直到稳定
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    final Finder target = find.text('记录30');
    expect(target, findsOneWidget);
    final Offset center = tester.getCenter(target);
    // 屏幕高 1000，落在中间附近就算到位（卡片本身有高度，给足容差）
    expect(center.dy, greaterThan(360));
    expect(center.dy, lessThan(700));
  });

  testWidgets('时间线抽屉按钮按类型写清去向，点完抽屉收起', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final CheckInStore checkins = CheckInStore.instance;
    final DateTime now = DateTime.now();
    final habit = await checkins.addHabit(name: '晨读', icon: 'book');
    expect(habit, isNotNull);
    await checkins.toggleDay(habit!.id, now);

    final ThemeData theme = buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    );
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: Scaffold(body: TodayPage(day: now))),
    );
    await tester.pumpAndSettle();

    // 点时间线里那条打卡：抽屉出来，按钮写「打开打卡」而不是笼统的「打开XX」
    await tester.tap(find.textContaining('打卡 · 当天'));
    await tester.pumpAndSettle();
    final Finder openButton = find.byKey(
      const ValueKey<String>('search_open_module'),
    );
    expect(openButton, findsOneWidget);
    expect(find.text('打开打卡'), findsOneWidget);

    await tester.tap(openButton);
    await tester.pumpAndSettle();
    expect(openButton, findsNothing);
  });
}
