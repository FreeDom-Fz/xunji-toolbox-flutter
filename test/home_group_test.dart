import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/pages/all_records_page.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  Widget app(Widget child) => MaterialApp(
    theme: buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    ),
    home: child,
  );

  testWidgets('首页保留主入口、四个快捷入口和底部工具行', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();

    for (final String key in <String>[
      'home_primary_cognition',
      'home_all_records',
      'home_ledger',
      'home_checkin',
      'home_focus',
      'home_memo',
      'home_tools',
      'home_tool_calc',
      'home_vault',
      'home_hash',
    ]) {
      expect(
        find.byKey(ValueKey<String>(key), skipOffstage: false),
        findsOneWidget,
        reason: '缺少入口 $key',
      );
    }

    expect(find.text('记录与回看'), findsOneWidget);
    expect(find.text('全部记录'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);
  });

  testWidgets('全部记录页保留九个记录模块', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(const AllRecordsPage()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(
        const ValueKey<String>('all_records_grid'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    for (final String key in <String>[
      'all_record_cognition',
      'all_record_ledger',
      'all_record_work',
      'all_record_focus',
      'all_record_fit',
      'all_record_mistake',
      'all_record_countdown',
      'all_record_memo',
      'all_record_checkin',
    ]) {
      expect(
        find.byKey(ValueKey<String>(key), skipOffstage: false),
        findsOneWidget,
        reason: '缺少模块 $key',
      );
    }
  });

  testWidgets('首页可以进入全部记录并看到错题本', (WidgetTester tester) async {
    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('home_all_records')));
    await tester.pumpAndSettle();

    expect(find.byType(AllRecordsPage), findsOneWidget);
    expect(find.text('错题本'), findsOneWidget);
    expect(find.text('倒计时与纪念日'), findsOneWidget);
  });
}
