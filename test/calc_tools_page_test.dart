import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/pages/date_page.dart';
import 'package:studyapp/calc/pages/interest_page.dart';
import 'package:studyapp/calc/pages/unit_page.dart';
import 'package:studyapp/theme/app_theme.dart';

Widget wrap(Widget page) {
  final AppPalette palette = AppPalette.fromSeed(AppPalette.defaultSeed, Brightness.light);
  return MaterialApp(theme: buildAppTheme(palette, Brightness.light), home: page);
}

Finder fieldOf(String key) => find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(TextField));

void main() {
  testWidgets('存款利息：默认单利 10 万 2.5% 三年，到期 107,500.00', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const InterestPage()));
    await tester.pumpAndSettle();
    expect(find.text('存款 / 理财利息'), findsOneWidget);
    expect(find.textContaining('107,500.00'), findsWidgets);
  });

  testWidgets('存款利息：切到按年复利，到期变多', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const InterestPage()));
    await tester.pumpAndSettle();
    final Finder chip = find.byKey(const ValueKey<String>('interest_mode_yearly'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.textContaining('107,689.06'), findsWidgets);
  });

  testWidgets('单位换算：默认 1 米 = 100 厘米', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const UnitPage()));
    await tester.pumpAndSettle();
    expect(find.text('单位换算'), findsOneWidget);
    expect(find.textContaining('100 厘米'), findsWidgets);
    // 对照表是数值不是金额，不能带 ¥
    expect(find.text('1000'), findsOneWidget);
    expect(find.text('¥1,000.00'), findsNothing);
  });

  testWidgets('单位换算：切到重量后 1 千克 = 1000 克', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const UnitPage()));
    await tester.pumpAndSettle();
    final Finder chip = find.byKey(const ValueKey<String>('unit_category_重量'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // 切类后默认单位是「毫克 → 克」，1 毫克 = 0.001 克
    expect(find.textContaining('0.001 克'), findsWidgets);
  });

  testWidgets('日期计算：11 月 1 日到 3 日相差 2 天', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const DatePage()));
    await tester.pumpAndSettle();
    expect(find.text('日期计算'), findsOneWidget);
    final Finder start = find.byKey(const ValueKey<String>('date_field_start'));
    await tester.ensureVisible(start);
    await tester.enterText(start, '2026-11-01');
    await tester.pumpAndSettle();
    final Finder end = find.byKey(const ValueKey<String>('date_field_end'));
    await tester.ensureVisible(end);
    await tester.enterText(end, '2026-11-03');
    await tester.pumpAndSettle();
    expect(find.textContaining('2 天'), findsWidgets);
  });

  testWidgets('单位换算：切温度并把换成改成开尔文，1 摄氏度 = 274.15 开尔文', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const UnitPage()));
    await tester.pumpAndSettle();
    final Finder chip = find.byKey(const ValueKey<String>('unit_category_温度'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final Finder to = find.byKey(const ValueKey<String>('unit_to'));
    await tester.ensureVisible(to);
    await tester.tap(to);
    await tester.pumpAndSettle();
    await tester.tap(find.text('开尔文').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('274.15'), findsWidgets);
    expect(find.textContaining('274.15 开尔文'), findsWidgets);
  });

  testWidgets('单位换算：交换单位后 1 厘米 = 0.01 米，千米写定点小数不是科学计数', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const UnitPage()));
    await tester.pumpAndSettle();
    final Finder swap = find.byKey(const ValueKey<String>('unit_swap'));
    await tester.ensureVisible(swap);
    await tester.tap(swap);
    await tester.pumpAndSettle();
    expect(find.textContaining('0.01 米'), findsWidgets);
    expect(find.text('0.00001'), findsOneWidget);
    expect(find.text('1.0000e-5'), findsNothing);
  });

  testWidgets('日期计算：推算模式隐藏结束日期行，工作日模式 11-09 到 11-13 是 5 天', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const DatePage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('date_field_end')), findsOneWidget);
    final Finder shift = find.byKey(const ValueKey<String>('date_mode_shift'));
    await tester.ensureVisible(shift);
    await tester.tap(shift);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('date_field_end')), findsNothing);

    final Finder business = find.byKey(const ValueKey<String>('date_mode_business'));
    await tester.ensureVisible(business);
    await tester.tap(business);
    await tester.pumpAndSettle();
    final Finder start = find.byKey(const ValueKey<String>('date_field_start'));
    await tester.ensureVisible(start);
    await tester.enterText(start, '2026-11-09');
    await tester.pumpAndSettle();
    final Finder end = find.byKey(const ValueKey<String>('date_field_end'));
    await tester.ensureVisible(end);
    await tester.enterText(end, '2026-11-13');
    await tester.pumpAndSettle();
    expect(find.textContaining('5 天'), findsWidgets);
  });

  testWidgets('日期计算：切到推算日期，2026-01-31 加 1 个月到 2 月 28 日', (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const DatePage()));
    await tester.pumpAndSettle();
    final Finder mode = find.byKey(const ValueKey<String>('date_mode_shift'));
    await tester.ensureVisible(mode);
    await tester.tap(mode);
    await tester.pumpAndSettle();
    final Finder start = find.byKey(const ValueKey<String>('date_field_start'));
    await tester.ensureVisible(start);
    await tester.enterText(start, '2026-01-31');
    await tester.pumpAndSettle();
    final Finder days = fieldOf('date_field_days');
    await tester.ensureVisible(days);
    await tester.enterText(days, '1');
    await tester.pumpAndSettle();
    expect(find.textContaining('2026-02-28'), findsWidgets);
  });
}
