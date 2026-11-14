import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/pages/calc_hub_page.dart';
import 'package:studyapp/calc/pages/loan_page.dart';
import 'package:studyapp/theme/app_theme.dart';

Finder field(String key) => find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(TextField));

Future<void> pumpPage(WidgetTester tester, Widget page) async {
  final AppPalette palette = AppPalette.fromSeed(AppPalette.defaultSeed, Brightness.light);
  await tester.pumpWidget(MaterialApp(theme: buildAppTheme(palette, Brightness.light), home: page));
  await tester.pump();
}

void main() {
  testWidgets('贷款页：改数即重算，零利率退化为本金均分', (WidgetTester tester) async {
    await pumpPage(tester, const LoanPage());

    await tester.enterText(field('loan_field_principal'), '120000');
    await tester.pump();
    await tester.enterText(field('loan_field_rate'), '0');
    await tester.pump();
    await tester.enterText(field('loan_field_years'), '5');
    await tester.pump();

    expect(find.text('每月月供'), findsWidgets);
    expect(find.text('¥2,000.00'), findsWidgets);
    expect(find.textContaining('总利息 ¥0.00'), findsOneWidget);
    expect(find.textContaining('已显示前 12 期'), findsOneWidget);
  });

  testWidgets('贷款页：打开提前还款后出现金额与时点字段并给出对比', (WidgetTester tester) async {
    await pumpPage(tester, const LoanPage());

    expect(find.text('提前还款金额'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey<String>('loan_prepay_switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('loan_prepay_switch')));
    await tester.pumpAndSettle();

    expect(find.text('提前还款金额'), findsOneWidget);
    expect(find.text('第几期后提前还'), findsOneWidget);

    await tester.enterText(field('loan_field_prepay'), '200000');
    await tester.pump();

    expect(find.text('提前还款可省利息'), findsOneWidget);
    expect(find.textContaining('省利息'), findsWidgets);
  });

  testWidgets('贷款页：明细可以展开全部', (WidgetTester tester) async {
    await pumpPage(tester, const LoanPage());

    expect(find.text('已显示前 12 期，另有 348 期'), findsOneWidget);
    await tester.ensureVisible(find.text('展开全部'));
    await tester.tap(find.text('展开全部'));
    await tester.pump();

    expect(find.text('已显示前 12 期，另有 348 期'), findsNothing);
    expect(find.text('只看前 12 期'), findsOneWidget);
  });

  testWidgets('计算器首页：财税与贷款入口都在', (WidgetTester tester) async {
    await pumpPage(tester, const CalcHubPage());

    expect(find.byKey(const ValueKey<String>('calc_entry_tax')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calc_entry_loan')), findsOneWidget);
    expect(find.text('财税计算'), findsOneWidget);
    expect(find.text('贷款计算'), findsOneWidget);
  });
}
