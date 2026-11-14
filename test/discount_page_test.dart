import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/pages/discount_page.dart';
import 'package:studyapp/theme/app_theme.dart';

Finder field(String key) => find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(TextField));

Future<void> pumpPage(WidgetTester tester) async {
  final AppPalette palette = AppPalette.fromSeed(AppPalette.defaultSeed, Brightness.light);
  await tester.pumpWidget(MaterialApp(theme: buildAppTheme(palette, Brightness.light), home: const DiscountPage()));
  await tester.pump();
}

void main() {
  testWidgets('默认直接打折 85% → 实付 84.15', (WidgetTester tester) async {
    await pumpPage(tester);
    expect(find.text('¥84.15'), findsWidgets);
    expect(find.textContaining('14.85'), findsWidgets);
  });

  testWidgets('切到第二件半价，两件按 1.5 件算', (WidgetTester tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey<String>('discount_mode_secondHalf')));
    await tester.pumpAndSettle();
    expect(find.text('¥148.50'), findsWidgets);
    expect(find.text('买几件'), findsOneWidget);
  });

  testWidgets('切到满减，门槛不够时给出提示', (WidgetTester tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey<String>('discount_mode_threshold')));
    await tester.pumpAndSettle();

    await tester.enterText(field('discount_field_price'), '150');
    await tester.pump();
    expect(find.textContaining('还差'), findsOneWidget);

    await tester.enterText(field('discount_field_price'), '220');
    await tester.pump();
    expect(find.text('¥190.00'), findsWidgets);
  });

  testWidgets('比单位价：A 每克更便宜', (WidgetTester tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey<String>('discount_page_mode_compare')));
    await tester.pumpAndSettle();

    expect(find.text('更低的每克单价'), findsOneWidget);
    expect(find.textContaining('A 更划算'), findsOneWidget);
  });
}
