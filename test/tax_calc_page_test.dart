import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/tax/pages/tax_calc_page.dart';
import 'package:studyapp/theme/app_theme.dart';

Finder field(String key) =>
    find.descendant(of: find.byKey(ValueKey<String>('tax_field_$key')), matching: find.byType(TextField));

Future<void> pumpCalc(WidgetTester tester, String calcId) async {
  final AppPalette palette = AppPalette.fromSeed(AppPalette.defaultSeed, Brightness.light);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(palette, Brightness.light),
      home: TaxCalcPage(calcId: calcId),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('改动输入即时重算，结果卡跟着变', (WidgetTester tester) async {
    await pumpCalc(tester, 'breakeven');

    expect(find.text('保本销量'), findsOneWidget);

    await tester.enterText(field('fixed'), '10000');
    await tester.pump();
    await tester.enterText(field('price'), '50');
    await tester.pump();
    await tester.enterText(field('variable'), '30');
    await tester.pump();

    // 固定 1 万 / 单位边际 20 → 保本 500 件；摘要条直接显示
    expect(find.text('500'), findsWidgets);

    // 明细层里能看到保本营收 25000
    await tester.tap(find.text('明细'));
    await tester.pumpAndSettle();
    expect(find.text('¥25,000.00'), findsOneWidget);
  });

  testWidgets('单位售价低于变动成本时给出显著警示', (WidgetTester tester) async {
    await pumpCalc(tester, 'breakeven');

    await tester.enterText(field('fixed'), '10000');
    await tester.pump();
    await tester.enterText(field('price'), '20');
    await tester.pump();
    await tester.enterText(field('variable'), '30');
    await tester.pump();

    expect(find.textContaining('不存在保本销量'), findsOneWidget);
  });

  testWidgets('切换单选会隐藏不再适用的字段', (WidgetTester tester) async {
    await pumpCalc(tester, 'vat');

    expect(
      find.descendant(of: find.byKey(const ValueKey<String>('tax_field_special')), matching: find.byType(TextField)),
      findsOneWidget,
    );
    // 切成一般纳税人后，小规模专属字段消失，进项字段出现
    await tester.ensureVisible(find.text('一般纳税人'));
    await tester.pump();
    await tester.tap(find.text('一般纳税人'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('tax_field_special')), findsNothing);
    expect(find.byKey(const ValueKey<String>('tax_field_purchase')), findsOneWidget);
  });
}
