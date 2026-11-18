import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/countdown/models/countdown_models.dart';
import 'package:studyapp/countdown/pages/countdown_detail_page.dart';
import 'package:studyapp/countdown/pages/countdown_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CountdownStore.instance.resetForTest();
  });

  testWidgets('空列表 → 新建 → 详情 → 列表出现条目', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: CountdownPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有条目'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('cd_add')));
    await tester.pumpAndSettle();
    expect(find.text('新建条目'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('cd_field_title')),
      '妈妈的生日',
    );
    // 重复改成下拉胶囊，先点开再在底部选择里选「每年」
    await tester.tap(find.byKey(const ValueKey<String>('cd_repeat_open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('cd_repeat_everyYear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('cd_save')));
    await tester.pumpAndSettle();

    // 新建保存后直接进详情
    expect(find.byKey(const ValueKey<String>('cd_exact_text')), findsOneWidget);
    expect(find.text('妈妈的生日'), findsWidgets);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('妈妈的生日'), findsOneWidget);
    expect(find.text('每年'), findsWidgets);
  });

  testWidgets('分类筛选只留下对应条目', (WidgetTester tester) async {
    final CountdownStore store = CountdownStore.instance;
    await store.load();
    await store.upsert(
      CountdownEvent(
        id: 'a',
        title: '交房租',
        target: DateTime.now().add(const Duration(days: 5)),
        categoryId: 'work',
      ),
    );
    await store.upsert(
      CountdownEvent(
        id: 'b',
        title: '生日',
        target: DateTime.now().add(const Duration(days: 9)),
        categoryId: 'birthday',
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: CountdownPage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cd_card_a')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('cd_card_b')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('cd_filter_open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('cd_filter_birthday')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cd_card_a')), findsNothing);
    expect(find.byKey(const ValueKey<String>('cd_card_b')), findsOneWidget);
  });

  testWidgets('详情页切换周 / 月 / 年单位', (WidgetTester tester) async {
    final CountdownStore store = CountdownStore.instance;
    await store.load();
    await store.upsert(
      CountdownEvent(
        id: 'a',
        title: '考试',
        target: DateTime.now().add(const Duration(days: 30)),
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: CountdownDetailPage(eventId: 'a')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('还剩'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('cd_unit_week')));
    await tester.pumpAndSettle();
    expect(find.text('周'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('cd_unit_month')));
    await tester.pumpAndSettle();
    expect(find.text('个月'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('cd_unit_year')));
    await tester.pumpAndSettle();
    expect(find.text('年'), findsWidgets);
  });

  testWidgets('倒计时填了过去的日期：列表与详情都说「已过」，不说「还有」', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final CountdownStore store = CountdownStore.instance;
    await store.load();
    final DateTime past = DateTime.now().subtract(const Duration(days: 31));
    await store.upsert(
      CountdownEvent(
        id: 'birth',
        title: '我的生日',
        target: DateTime(past.year, past.month, past.day),
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: CountdownPage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('cd_card_birth')), findsOneWidget);
    expect(find.textContaining('已过 31 天'), findsOneWidget);
    expect(find.textContaining('还有'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('cd_card_birth')));
    await tester.pumpAndSettle();
    expect(find.textContaining('已过'), findsWidgets);
    expect(find.textContaining('还有'), findsNothing);
    expect(find.textContaining('还剩'), findsNothing);
  });

  testWidgets('当天提醒时刻已过：详情页写清下一次，不让人以为今天会响', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final CountdownStore store = CountdownStore.instance;
    await store.load();
    final DateTime now = DateTime.now();
    // 每年重复、目标就是今天、当天提醒 00:00（肯定已经过去）
    await store.upsert(
      CountdownEvent(
        id: 'd',
        title: '弟弟的生日',
        target: DateTime(now.year, now.month, now.day),
        repeat: CountdownRepeat.everyYear,
        remindOnDay: true,
        remindHour: 0,
        remindMinute: 0,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: CountdownDetailPage(eventId: 'd')),
    );
    await tester.pumpAndSettle();
    expect(find.text('下一次提醒'), findsOneWidget);
    expect(find.textContaining('今天不会再响'), findsWidgets);
    expect(find.textContaining('${now.year + 1}-'), findsWidgets);
  });
}
