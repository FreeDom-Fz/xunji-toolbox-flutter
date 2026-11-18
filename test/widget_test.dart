import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_models.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/circle_reveal.dart';
import 'package:studyapp/theme/theme_store.dart';
import 'package:studyapp/widgets/app_tab_bar.dart';
import 'package:studyapp/widgets/theme_button.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    await FocusStore.instance.load(force: true);
    // ThemeStore 是单例，上一个用例切到深色会漏到下一个用例
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  test('仓库初始化后至少有一棵内置树', () {
    expect(TreeRepository.instance.trees, isNotEmpty);
    expect(TreeRepository.instance.trees.first.builtin, isTrue);
    expect(TreeRepository.instance.defaultTreeId, isNotEmpty);
  });

  testWidgets('启动后显示软件名、入口卡片与底栏', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('寻烬工具箱'), findsOneWidget);
    expect(find.text('认知树'), findsOneWidget);
    // 底栏三格：卡片里也有「记录」等字，所以限定在底栏内查找
    for (final String label in <String>['主页', '记录', '我的']) {
      expect(
        find.descendant(
          of: find.byType(AppTabBar),
          matching: find.text(label),
        ),
        findsOneWidget,
        reason: '底栏缺少 $label',
      );
    }
    // 静止态只有一份场景、一个按钮
    expect(find.byType(ThemeButton), findsOneWidget);
  });

  testWidgets('点主题按钮，900ms 扩散走完后才提交主题', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();

    // 扩散中途：还是浅色主题
    await tester.pump(const Duration(milliseconds: 400));
    final midContext = tester.element(find.byType(ThemeButton));
    expect(Theme.of(midContext).brightness, Brightness.light);
    await tester.pump(const Duration(milliseconds: 480));
    expect(
      Theme.of(tester.element(find.byType(ThemeButton))).brightness,
      Brightness.light,
      reason: '880ms 时扩散还没铺满，主题不能提前提交',
    );

    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('寻烬工具箱'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('扩散中是两套同构内容叠放 + 圆形裁剪，按钮只有一个且浮在上面', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 两套内容叠放：软件名和「主页」各出现两次
    expect(find.text('寻烬工具箱'), findsNWidgets(2));
    expect(find.text('主页'), findsNWidgets(2));

    // 只有一层圆形裁剪，且半径已经长出去了
    final clipPaths = tester
        .widgetList<ClipPath>(find.byType(ClipPath))
        .where((w) => w.clipper is CircleRevealClipper)
        .toList();
    expect(clipPaths.length, 1);
    final clipper = clipPaths.single.clipper as CircleRevealClipper;
    expect(clipper.radius, greaterThan(0));

    // 按钮只有一份，且是 Stack 的最后一个子级（在裁剪层之上）
    expect(find.byType(ThemeButton), findsOneWidget);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('日月只有旋转、没有淡入淡出：逐帧只存在一个图元', (tester) async {
    const sunKey = Key('theme-icon-sun');
    const moonKey = Key('theme-icon-moon');

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    // 浅色态：只有月亮
    expect(find.byKey(sunKey), findsNothing);
    expect(find.byKey(moonKey), findsOneWidget);

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();

    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      final sun = find.byKey(sunKey).evaluate().length;
      final moon = find.byKey(moonKey).evaluate().length;
      // 判据：同一帧两个图元数量之和恒为 1（一个都不多、一个都不少）
      expect(
        sun + moon,
        1,
        reason: '第 ${(i + 1) * 60}ms 帧应只有一个图元（太阳 $sun / 月亮 $moon）',
      );
      // 也不应该有任何透明度过渡
      expect(
        find.descendant(
          of: find.byType(ThemeButton),
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: '第 ${(i + 1) * 60}ms 帧不应出现透明度动画',
      );
    }

    await tester.pumpAndSettle();
    // 深色态：只有太阳
    expect(find.byKey(sunKey), findsOneWidget);
    expect(find.byKey(moonKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('扩散进行中连点，只提交一次主题、不会叠第二层', (tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byType(ThemeButton));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byType(ThemeButton));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('寻烬工具箱'));
    expect(
      Theme.of(context).brightness,
      Brightness.dark,
      reason: '连点后仍然只翻了这一次',
    );
    final clipPaths = tester
        .widgetList<ClipPath>(find.byType(ClipPath))
        .where((w) => w.clipper is CircleRevealClipper);
    expect(clipPaths, isEmpty, reason: '动画结束后上层应当撤掉');
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页滚到底再换肤，扩散层不会从顶部起跳', (tester) async {
    tester.view.physicalSize = const Size(1080, 800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final DateTime now = DateTime.now();
    for (var i = 0; i < 3; i++) {
      await FocusStore.instance.addSession(
        startedAt: now.subtract(Duration(minutes: i * 30)),
        minutes: 25,
        note: '滚动测试 $i',
      );
    }

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final finder = find.byKey(
      const ValueKey<String>('home_scroll'),
      skipOffstage: false,
    );
    // 静止态只挂基础场景；目标场景在扩散半径 > 0 时才真正进入树
    expect(finder, findsOneWidget);
    final ScrollController base = tester
        .widget<SingleChildScrollView>(finder)
        .controller!;

    base.jumpTo(base.position.maxScrollExtent);
    await tester.pump();
    expect(base.offset, greaterThan(0));

    await tester.tap(find.byType(ThemeButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final List<ScrollController> mid = tester
        .widgetList<SingleChildScrollView>(finder)
        .map((w) => w.controller!)
        .toList();
    expect(mid, hasLength(2), reason: '扩散时两层都应挂载');
    for (final ScrollController c in mid) {
      expect(c.offset, closeTo(base.offset, 0.5), reason: '扩散中两层都不能回到顶部');
    }

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    final List<ScrollController> end = tester
        .widgetList<SingleChildScrollView>(finder)
        .map((w) => w.controller!)
        .toList();
    expect(end, isNotEmpty);
    for (final ScrollController c in end) {
      expect(c.offset, greaterThan(0), reason: '主题提交后仍应停在底部');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('认知树主页能看到根层节点，并可进入文件夹', (tester) async {
    final repo = TreeRepository.instance;
    final treeId = repo.defaultTreeId;
    await repo.addNode(treeId, null, TreeNode.typeFolder, 'Math');

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('认知树').first);
    await tester.pumpAndSettle();

    expect(find.text('Math'), findsOneWidget);
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('这里还是空的'), findsOneWidget);
  });
}
