import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  testWidgets('首页分成记录与回看和工具两组，工具入口保留', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
          Brightness.light,
        ),
        home: const Scaffold(body: HomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(
        const ValueKey<String>('home_section_record'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey<String>('home_section_tools'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(find.text('记录与回看'), findsOneWidget);
    expect(find.text('工具', skipOffstage: false), findsOneWidget);

    expect(
      find.byKey(const ValueKey<String>('home_tools'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home_tool_calc'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home_vault'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home_hash'), skipOffstage: false),
      findsOneWidget,
    );
  });
}
