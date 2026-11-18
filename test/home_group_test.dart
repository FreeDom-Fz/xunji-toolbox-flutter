import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/pages/more_page.dart';
import 'package:studyapp/pages/quick_access_store.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuickAccessStore.instance.load();
  });

  Widget app(Widget child) => MaterialApp(
    theme: buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    ),
    home: child,
  );

  testWidgets('首页是五个默认快捷入口加固定更多', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();

    expect(find.text('寻烬工具箱'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home_search')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('home_quick_rail')),
      findsOneWidget,
    );
    for (final String key in <String>[
      'home_quick_cognition',
      'home_quick_ledger',
      'home_quick_checkin',
      'home_quick_focus',
      'home_quick_memo',
      'home_more',
    ]) {
      expect(
        find.byKey(ValueKey<String>(key), skipOffstage: false),
        findsOneWidget,
        reason: '缺少快捷入口 $key',
      );
    }
    expect(find.text('认知树'), findsOneWidget);
    expect(find.text('最近记录'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('home_tools'), skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('更多页按日常与工具分组，工具不再占首页', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(const MorePage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('more_page')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('more_daily_grid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('more_tools_grid')),
      findsOneWidget,
    );
    expect(find.text('日常'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);

    for (final String key in <String>[
      'cognition',
      'ledger',
      'checkin',
      'focus',
      'memo',
      'work',
      'fit',
      'mistake',
      'countdown',
    ]) {
      expect(
        find.byKey(ValueKey<String>('more_module_$key'), skipOffstage: false),
        findsOneWidget,
        reason: '缺少日常模块 $key',
      );
    }
    for (final String key in <String>['calc', 'vault', 'hash']) {
      expect(
        find.byKey(ValueKey<String>('more_module_$key'), skipOffstage: false),
        findsOneWidget,
        reason: '缺少工具模块 $key',
      );
    }
  });

  testWidgets('首页可以从更多进入全量模块页', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('home_more')));
    await tester.pumpAndSettle();

    expect(find.byType(MorePage), findsOneWidget);
    expect(find.text('日常'), findsOneWidget);
    expect(find.text('工具'), findsOneWidget);
  });

  testWidgets('更多页快捷栏六项一屏排开，模块网格为三列', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await QuickAccessStore.instance.add('work');
    await tester.pumpWidget(app(const MorePage()));
    await tester.pumpAndSettle();

    final double screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    for (final String key in <String>[
      'cognition',
      'ledger',
      'checkin',
      'focus',
      'memo',
      'work',
    ]) {
      final Rect rect = tester.getRect(
        find.byKey(ValueKey<String>('more_quick_$key')),
      );
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(screenWidth));
      expect(rect.width, greaterThan(0));
    }

    final GridView daily = tester.widget<GridView>(
      find.byKey(const ValueKey<String>('more_daily_grid')),
    );
    final SliverGridDelegateWithFixedCrossAxisCount delegate =
        daily.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
  });

  testWidgets('快捷栏按格数平分，六个入口加更多都落在行内', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await QuickAccessStore.instance.add('work');
    addTearDown(() => QuickAccessStore.instance.reset());

    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();

    final Finder rail = find.byKey(const ValueKey<String>('home_quick_rail'));
    final Rect railRect = tester.getRect(rail);

    // 1080 / 2.625 = 411dp。上一版固定 52dp 的排法在这种机身上会空出半格，
    // 第 6 格还会被右侧预留裁掉；平分之后七格都必须完整落在行内。
    for (final String key in <String>[
      'home_quick_cognition',
      'home_quick_ledger',
      'home_quick_checkin',
      'home_quick_focus',
      'home_quick_memo',
      'home_quick_work',
      'home_more',
    ]) {
      final Rect rect = tester.getRect(find.byKey(ValueKey<String>(key)));
      expect(rect.left, greaterThanOrEqualTo(railRect.left - 0.5));
      expect(rect.right, lessThanOrEqualTo(railRect.right + 0.5));
      expect(rect.width, greaterThan(0));
      expect(rect.height, railRect.height);
    }

    expect(
      find.descendant(of: rail, matching: find.byType(Scrollable)),
      findsNothing,
      reason: '平分之后不再需要横向滚动',
    );
  });

  test('快捷栏默认五项，最多六项', () {
    expect(QuickAccessStore.instance.keys, QuickAccessStore.defaultKeys);
    expect(QuickAccessStore.maxKeys, 6);
  });

  test('快捷栏能添加、固定、移除，且最多六项', () async {
    final QuickAccessStore quick = QuickAccessStore.instance;
    await quick.add('work');
    expect(quick.keys.length, 6);
    expect(quick.contains('work'), isTrue);

    await quick.add('fit');
    expect(quick.contains('fit'), isFalse, reason: '超过上限不能再加');

    await quick.togglePin('work');
    expect(quick.isPinned('work'), isTrue);
    await quick.remove('work');
    expect(quick.contains('work'), isTrue, reason: '固定项不能被移除');

    await quick.togglePin('work');
    await quick.remove('work');
    expect(quick.contains('work'), isFalse);

    await quick.reset();
    expect(quick.keys, QuickAccessStore.defaultKeys);
    expect(quick.pinned, isEmpty);
  });

  test('快捷栏清空后重新加载仍是空，只保留更多入口', () async {
    final QuickAccessStore quick = QuickAccessStore.instance;
    for (final String key in quick.keys) {
      await quick.remove(key);
    }
    expect(quick.keys, isEmpty);

    await quick.load();
    expect(quick.keys, isEmpty, reason: '用户主动清空不应被恢复成默认五项');
  });
}
