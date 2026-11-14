import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/pages/salary_page.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  Widget wrap() {
    final AppPalette palette = AppPalette.fromSeed(AppPalette.defaultSeed, Brightness.light);
    return MaterialApp(theme: buildAppTheme(palette, Brightness.light), home: const SalaryPage());
  }

  Finder fieldOf(String key) =>
      find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(TextField));

  testWidgets('默认 20000 月薪，到手 16,155.00', (WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('工资到手'), findsOneWidget);
    expect(find.textContaining('16,155.00'), findsWidgets);
  });

  testWidgets('专项附加 2000 后到手 16,215.00', (WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    final Finder f = fieldOf('salary_field_additional');
    await tester.ensureVisible(f);
    await tester.enterText(f, '2000');
    await tester.pumpAndSettle();
    expect(find.textContaining('16,215.00'), findsWidgets);
  });

  testWidgets('切到第 12 个月，本月个税变多、到手下降', (WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    final Finder f = fieldOf('salary_field_monthIndex');
    await tester.ensureVisible(f);
    await tester.enterText(f, '12');
    await tester.pumpAndSettle();
    expect(find.textContaining('15,350.00'), findsWidgets);
  });

  testWidgets('点月薪 8,000 预设，三个基数同步改成 8000，到手 6,552.00', (WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('salary_preset_8000')));
    await tester.pumpAndSettle();
    expect(find.textContaining('6,552.00'), findsWidgets);
  });

  testWidgets('填年终奖后出现对比卡，默认单独计税更省', (WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    final Finder f = fieldOf('salary_field_bonus');
    await tester.ensureVisible(f);
    await tester.enterText(f, '36000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('salary_bonus_result')), findsOneWidget);
    expect(find.text('单独计税'), findsWidgets);
  });
}
