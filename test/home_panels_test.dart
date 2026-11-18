import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/checkin/models/checkin_models.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/engine/memo_engine.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/pages/home_panels.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MemoStore.instance.resetForTest();
    await CheckInStore.instance.load(force: true);
  });

  Widget app(Widget child) => MaterialApp(
    theme: buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    ),
    home: child,
  );

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app(const Scaffold(body: HomePage())));
    await tester.pumpAndSettle();
  }

  testWidgets('首页出现便签三格、打卡卡与今日卡', (WidgetTester tester) async {
    await boot(tester);

    for (final String key in <String>[
      'home_memo_quick',
      'home_memo_todo',
      'home_memo_diary',
      'home_swipe_card',
      'home_today_card',
      'home_swipe_dots',
      'home_today_diary',
    ]) {
      expect(
        find.byKey(ValueKey<String>(key), skipOffstage: false),
        findsOneWidget,
        reason: '缺少 $key',
      );
    }
    expect(find.text('随手记'), findsOneWidget);
    expect(find.text('今日'), findsOneWidget);
  });

  testWidgets('两张卡按 1:1 排布且等宽', (WidgetTester tester) async {
    await boot(tester);

    final Size swipe = tester.getSize(
      find.byKey(const ValueKey<String>('home_swipe_card')),
    );
    final Size today = tester.getSize(
      find.byKey(const ValueKey<String>('home_today_card')),
    );
    expect((swipe.width - swipe.height).abs() < 1.5, isTrue);
    expect((today.width - today.height).abs() < 1.5, isTrue);
    expect((swipe.width - today.width).abs() < 1.0, isTrue);

    final Offset left = tester.getTopLeft(
      find.byKey(const ValueKey<String>('home_swipe_card')),
    );
    final Offset right = tester.getTopLeft(
      find.byKey(const ValueKey<String>('home_today_card')),
    );
    expect(left.dy, closeTo(right.dy, 0.5));
    expect(right.dx, greaterThan(left.dx));
  });

  testWidgets('打卡为空时显示空态，右卡统计为零', (WidgetTester tester) async {
    await boot(tester);

    expect(find.text('还没有打卡项'), findsOneWidget);
    expect(find.text('0 分钟'), findsOneWidget);
    expect(find.text('今天还没写日记'), findsOneWidget);
  });

  testWidgets('打卡行点击即勾选当天', (WidgetTester tester) async {
    await CheckInStore.instance.addHabit(name: '早起', icon: 'check');
    await boot(tester);

    await tester.tap(find.text('早起'));
    await tester.pumpAndSettle();

    final CheckInHabit habit = CheckInStore.instance.habits.first;
    expect(habit.checkedOn(DateTime.now()), isTrue);
  });

  testWidgets('左卡横滑一页切到待办，勾选后移出列表', (WidgetTester tester) async {
    await MemoStore.instance.load();
    final DateTime now = DateTime.now();
    await MemoStore.instance.upsert(
      MemoItem(
        id: MemoEngine.newId(),
        kind: MemoKind.todo,
        text: '交话费',
        createdAt: now,
        updatedAt: now,
      ),
      touch: false,
    );
    await boot(tester);

    await tester.drag(
      find.byKey(const ValueKey<String>('home_swipe_pages')),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('home_swipe_todos')), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('home_swipe_todos')),
        matching: find.text('交话费'),
      ),
    );
    await tester.pumpAndSettle();

    expect(MemoStore.instance.todos.first.done, isTrue);
    expect(find.text('待办都清空了'), findsOneWidget);
  });

  testWidgets('左卡页码跨场景共享：一套翻页另一套跟着换，重建也不回弹', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppPalette palette = AppPalette.fromSeed(
      const Color(0xFF4A7DFF),
      Brightness.light,
    );
    // 换肤时同时存在新旧两套场景，页码必须由外层同一个值持有
    final ValueNotifier<int> page = ValueNotifier<int>(0);
    addTearDown(page.dispose);

    Widget scene(String tag) => SizedBox(
      key: ValueKey<String>(tag),
      width: 180,
      height: 180,
      child: HomeSwipeCard(palette: palette, page: page),
    );

    Future<void> pumpBoth() async {
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Center(
              child: Row(
                children: <Widget>[
                  scene('scene_base'),
                  const SizedBox(width: 8),
                  scene('scene_target'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpBoth();
    expect(page.value, 0);
    for (final String tag in <String>['scene_base', 'scene_target']) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey<String>(tag)),
          matching: find.text('打卡'),
        ),
        findsOneWidget,
        reason: '$tag 初始页不是打卡',
      );
    }

    // 只滑可见的那一份
    await tester.drag(
      find.descendant(
        of: find.byKey(const ValueKey<String>('scene_base')),
        matching: find.byKey(const ValueKey<String>('home_swipe_pages')),
      ),
      const Offset(-200, 0),
    );
    await tester.pumpAndSettle();

    expect(page.value, 1);
    for (final String tag in <String>['scene_base', 'scene_target']) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey<String>(tag)),
          matching: find.text('待办'),
        ),
        findsOneWidget,
        reason: '$tag 没跟上共享页码',
      );
    }

    // 扩散铺满后撤掉一层，剩下的一层是全新 State：首帧就得落在待办页
    await tester.pumpWidget(
      app(
        Scaffold(body: Center(child: scene('scene_rebuilt'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('scene_rebuilt')),
        matching: find.text('待办'),
      ),
      findsOneWidget,
      reason: '重建后回弹到打卡页',
    );
  });
}
