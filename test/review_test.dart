import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/checkin/data/checkin_store.dart';
import 'package:studyapp/checkin/models/checkin_models.dart';
import 'package:studyapp/countdown/data/countdown_store.dart';
import 'package:studyapp/countdown/models/countdown_models.dart';
import 'package:studyapp/data/tree_models.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/fit/data/fit_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/focus/models/focus_models.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/review/review_models.dart';
import 'package:studyapp/review/review_service.dart';
import 'package:studyapp/review/year_review_page.dart';
import 'package:studyapp/search/search_models.dart';
import 'package:studyapp/search/search_service.dart';
import 'package:studyapp/search/today_page.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/work/data/work_store.dart';

/// 年视图用的固定数据：11 月 14 日集中记录，11 月 15 日只有一篇认知树笔记，
/// 10 月 1 日有一个纪念日。用它验证年/月/日三层口径能对上。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await CheckInStore.instance.load(force: true);
    await MemoStore.instance.load();
    await LedgerStore.instance.load(force: true);
    await FocusStore.instance.load(force: true);
    await WorkStore.instance.load(force: true);
    await FitStore.instance.load(force: true);
    await CountdownStore.instance.load();
    await TreeRepository.instance.init();

    await MemoStore.instance.upsert(
      MemoItem(
        id: 'r_memo_1',
        kind: MemoKind.quick,
        text: '今天把年视图想清楚了',
        createdAt: DateTime(2026, 11, 14, 9),
        updatedAt: DateTime(2026, 11, 14, 9),
      ),
    );

    final String treeId = TreeRepository.instance.defaultTreeId;
    final TreeNode node = await TreeRepository.instance.addNode(
      treeId,
      null,
      TreeNode.typeFile,
      '年视图笔记',
    );
    await TreeRepository.instance.updateFile(
      treeId,
      node.id,
      '年视图笔记',
      '年视图只做回看，不做评分。',
    );
    node.updatedAt = DateTime(2026, 11, 15, 10).millisecondsSinceEpoch;

    final LedgerStore ledger = LedgerStore.instance;
    await ledger.addEntry(
      type: EntryType.expense,
      amountCents: 1250,
      accountId: ledger.allAccounts.first.id,
      categoryId: ledger.categories.first.id,
      time: DateTime(2026, 11, 14, 12, 30),
      note: '午饭',
    );

    await FocusStore.instance.addSession(
      startedAt: DateTime(2026, 11, 14, 9, 30),
      minutes: 25,
      subject: FocusSubject.code,
      note: '写年视图',
    );
    await WorkStore.instance.addShift(
      day: DateTime(2026, 11, 14),
      normalMinutes: 540,
      note: '白班',
    );
    await FitStore.instance.addWorkout(
      day: DateTime(2026, 11, 14),
      name: '卧推',
      sets: 4,
      reps: 10,
      weightTenthKg: 0,
    );

    final CheckInHabit? habit = await CheckInStore.instance.addHabit(
      name: '阅读',
      icon: 'book',
    );
    expect(habit, isNotNull);
    await CheckInStore.instance.toggleDay(
      habit!.id,
      DateTime(2026, 11, 14),
      now: DateTime(2026, 11, 16),
    );
    await CheckInStore.instance.toggleDay(
      habit.id,
      DateTime(2026, 11, 15),
      now: DateTime(2026, 11, 16),
    );

    await CountdownStore.instance.upsert(
      CountdownEvent(
        id: 'r_event_1',
        title: '国庆',
        target: DateTime(2026, 10, 1),
        hasTime: false,
      ),
    );
  });

  group('年度汇总', () {
    test('年、月、日三层记录量和模块口径一致', () {
      final YearReview year = ReviewService.year(2026);
      expect(year.activeDays, 3);
      expect(year.records, 9);
      expect(year.focusMinutes, 25);
      expect(year.expenseCents, 1250);
      expect(year.workMinutes, 540);
      expect(year.checkins, 2);
      expect(year.notes, 2);
      expect(year.workoutSets, 4);

      final MonthReview november = year.months[10];
      expect(november.month, 11);
      expect(november.activeDays, 2);
      expect(november.records, 8);
      expect(november.days.length, 30);

      final MonthReview october = year.months[9];
      expect(october.activeDays, 1);
      expect(october.records, 1);

      final DayReview nov14 = november.days[13];
      expect(nov14.hasData, isTrue);
      expect(nov14.focusMinutes, 25);
      expect(nov14.checkins, 1);
      expect(nov14.notes, 1);
      expect(nov14.records, 6);

      final DayReview nov15 = november.days[14];
      expect(nov15.records, 2);
      expect(nov15.notes, 1);
    });

    test('闰年 2 月有 29 天', () {
      final YearReview leap = ReviewService.year(2024);
      expect(leap.months[1].days.length, 29);
      expect(leap.activeDays, 0);
    });

    test('认知树笔记进入当天回放', () {
      final TodaySnapshot snap = SearchService.today(
        day: DateTime(2026, 11, 15),
      );
      expect(snap.entries.any((TodayEntry e) => e.text == '年视图笔记'), isTrue);
      expect(
        snap.entries.any((TodayEntry e) => e.meta.contains('认知树')),
        isTrue,
      );
    });
  });

  group('页面', () {
    Widget app(Widget child) => MaterialApp(
      theme: buildAppTheme(
        AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
        Brightness.light,
      ),
      home: child,
    );

    test('时长与金额格式化口径统一', () {
      expect(reviewDuration(0), '0 分钟');
      expect(reviewDuration(45), '45 分钟');
      expect(reviewDuration(540), '9 小时');
      expect(reviewDuration(565), '9 小时 25 分');
      expect(reviewMoney(0), '¥0');
      expect(reviewMoney(1250), '¥12.50');
      expect(reviewMoney(4506), '¥45.06');
    });

    testWidgets('今日页有年视图入口，点开能看到月份格子', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('today_year_review')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey<String>('today_year_review')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('today_year_review')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('year_summary')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('year_month_11')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey<String>('year_month_11')),
        findsOneWidget,
      );
      expect(find.text('11 月'), findsOneWidget);
    });

    testWidgets('点年视图里的某一天进入当天回放', (WidgetTester tester) async {
      await tester.pumpWidget(app(const YearReviewPage(initialYear: 2026)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('year_day_2026-11-14')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('year_day_2026-11-14')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('year_day_2026-11-14')),
      );
      await tester.pumpAndSettle();

      expect(find.text('2026 年 11 月 14 日'), findsOneWidget);
      expect(find.textContaining('当天记录'), findsOneWidget);
      expect(find.textContaining('午饭'), findsWidgets);
    });

    testWidgets('年视图底部能进年度卡片，卡片带年份与 12 个月条', (WidgetTester tester) async {
      await tester.pumpWidget(app(const YearReviewPage(initialYear: 2026)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('year_card_entry')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey<String>('year_card_entry')));
      await tester.pumpAndSettle();

      expect(find.text('年度卡片'), findsOneWidget);
      expect(find.text('每月记录'), findsOneWidget);
      expect(find.text('寻烬工具箱'), findsOneWidget);
      expect(find.text('2026'), findsWidgets);
      // 3 天在记录：卡片副标按 review.activeDays 出字
      expect(find.textContaining('3 天在记录'), findsOneWidget);
      // 出图按钮：保存与分享都在，测试里不点（toImage 在测试环境不可用）
      expect(find.text('保存图片'), findsOneWidget);
      expect(find.text('分享'), findsOneWidget);
    });
  });
}
