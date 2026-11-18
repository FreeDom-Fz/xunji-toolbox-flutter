import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/search/today_page.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/work/data/work_store.dart';

/// 二十三轮补：首启零数据时，记录页的概览四格必须还在。
///
/// 原来的规则是「区间里一条数据都没有就把首屏让给空态」。代价是刚装好的用户
/// 第一屏看不到专注、待办、结余这三格入口，连「待处理 N 项」也一起消失。
/// 这里锁住三件事：四格常驻、零值换词、筛选条仍然隐藏。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MemoStore.instance.load();
    await LedgerStore.instance.load(force: true);
    await FocusStore.instance.load(force: true);
    await WorkStore.instance.load(force: true);
    await FitStore.instance.load(force: true);
    await CountdownStore.instance.load();
    await TreeRepository.instance.init();
  });

  Widget app(Widget child) => MaterialApp(
    theme: buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    ),
    home: child,
  );

  testWidgets('一条记录都没有时：四格仍在，零值换词，筛选条不出现', (WidgetTester tester) async {
    await tester.pumpWidget(app(const TodayPage()));
    await tester.pumpAndSettle();

    for (final String key in <String>[
      'today_summary_records',
      'today_summary_focus',
      'today_summary_todo',
      'today_summary_balance',
    ]) {
      expect(
        find.byKey(ValueKey<String>(key)),
        findsOneWidget,
        reason: '$key 应该常驻，首启不能把入口藏起来',
      );
    }

    // 零条时不再写「0 天有记录」，读起来像坏数据。
    expect(find.text('还没有记录'), findsOneWidget);
    expect(find.text('今天还没有记录'), findsOneWidget);
    expect(find.text('暂无收支'), findsOneWidget);

    // 没有记录可筛，筛选条仍然不出现。
    expect(
      find.byKey(const ValueKey<String>('today_type_filter')),
      findsNothing,
    );
  });

  testWidgets('只有未完成待办时：四格留着「待处理」这条信息', (WidgetTester tester) async {
    const String todoId = 'e_todo_open_1';
    await MemoStore.instance.upsert(
      MemoItem(
        id: todoId,
        kind: MemoKind.todo,
        text: '把记录页首屏改完',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    addTearDown(() => MemoStore.instance.purge(todoId));

    await tester.pumpWidget(app(const TodayPage()));
    await tester.pumpAndSettle();

    expect(find.text('待处理 1 项'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('today_summary_todo')),
      findsOneWidget,
    );
  });
}
