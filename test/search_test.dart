import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'package:studyapp/search/search_history_store.dart';
import 'package:studyapp/search/search_models.dart';
import 'package:studyapp/search/search_page.dart';
import 'package:studyapp/search/search_service.dart';
import 'package:studyapp/search/today_page.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/work/data/work_store.dart';
import 'package:studyapp/util/app_clock.dart';

/// build33：全局搜索与今日复盘
///
/// 这里把八个模块各塞一条「今天」的记录，再验证三件事：
/// 1. 索引覆盖到八个模块，标题与正文都能命中；
/// 2. 多关键词要同时满足，标题命中排在正文命中之前；
/// 3. 今日复盘只算当天，汇总值与模块口径一致（休息段不进统计这件事在专注测试里已锁）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 把「现在」钉在夹具所在的那一天：区间默认值、近 N 个月起止、「较 X 月」同环比、
  // 记账页只列当月、记录页的本周/本月，全从 appNow() 取。不钉死就会随真实日期漂移，
  // 跑测试那天一过夹具月份，断言集体失配，和被改的代码没关系。
  debugNowOverride = () => DateTime(2026, 11, 20, 21);
  tearDownAll(() => debugNowOverride = null);
  final DateTime day = DateTime(2026, 11, 14, 12);
  final DateTime other = DateTime(2026, 11, 13, 21, 30);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MemoStore.instance.load();
    await LedgerStore.instance.load(force: true);
    await FocusStore.instance.load(force: true);
    await WorkStore.instance.load(force: true);
    await FitStore.instance.load(force: true);
    await CountdownStore.instance.load();
    await TreeRepository.instance.init();

    // 便签：一条随手记 + 一条今天完成的待办
    await MemoStore.instance.upsert(
      MemoItem(
        id: 's_memo_1',
        kind: MemoKind.quick,
        text: '今天复习了 Flutter 状态管理\n顺手把搜索页的画法想了一遍',
        createdAt: DateTime(2026, 11, 14, 9, 10),
        updatedAt: DateTime(2026, 11, 14, 9, 10),
      ),
    );
    await MemoStore.instance.upsert(
      MemoItem(
        id: 's_todo_1',
        kind: MemoKind.todo,
        text: '交作业',
        createdAt: DateTime(2026, 11, 14, 8, 0),
        updatedAt: DateTime(2026, 11, 20, 20),
        done: true,
        doneAt: DateTime(2026, 11, 14, 20, 0),
      ),
    );

    // 认知树：一篇正文里带「搜索」「八个模块」的笔记
    final String treeId = TreeRepository.instance.defaultTreeId;
    final TreeNode node = await TreeRepository.instance.addNode(
      treeId,
      null,
      TreeNode.typeFile,
      '搜索索引笔记',
    );
    await TreeRepository.instance.updateFile(
      treeId,
      node.id,
      '搜索索引笔记',
      '搜索要覆盖八个模块，标题与正文都进索引。',
    );

    // 记账：一笔支出 + 一笔收入，同一本账
    final LedgerStore ledger = LedgerStore.instance;
    final String accountId = ledger.allAccounts.first.id;
    final String foodId = ledger.categories
        .firstWhere(
          (LedgerCategory c) => c.name == '餐饮',
          orElse: () => ledger.categories.first,
        )
        .id;
    await ledger.addEntry(
      type: EntryType.expense,
      amountCents: 1250,
      accountId: accountId,
      categoryId: foodId,
      time: DateTime(2026, 11, 14, 12, 30),
      note: '食堂午饭',
    );
    await ledger.addEntry(
      type: EntryType.income,
      amountCents: 10000,
      accountId: accountId,
      time: DateTime(2026, 11, 14, 18, 10),
      note: '周末兼职',
    );

    // 专注：今天一轮，另加一轮昨天的（用来验证今日只算当天）
    await FocusStore.instance.addSession(
      startedAt: DateTime(2026, 11, 14, 9, 30),
      minutes: 25,
      subject: FocusSubject.code,
      note: '写搜索页',
    );
    await FocusStore.instance.addSession(
      startedAt: other,
      minutes: 30,
      subject: FocusSubject.math,
      note: '昨天的数学',
    );

    // 工时：今天一个白班
    await WorkStore.instance.addShift(
      day: DateTime(2026, 11, 14),
      normalMinutes: 9 * 60,
      note: '白班',
    );

    // 体重与训练
    await FitStore.instance.addWeight(
      day: DateTime(2026, 11, 14),
      tenthKg: 604,
      note: '早起称',
    );
    await FitStore.instance.addWorkout(
      day: DateTime(2026, 11, 14),
      name: '卧推',
      sets: 4,
      reps: 10,
      weightTenthKg: 400,
    );

    // 倒计时：今天正好到点
    await CountdownStore.instance.upsert(
      CountdownEvent(
        id: 'c_demo',
        title: '校赛答辩',
        target: DateTime(2026, 11, 14, 9),
        hasTime: true,
        note: '带上笔记本',
      ),
    );
  });

  group('搜索索引', () {
    test('八个模块的内容都进索引', () async {
      final List<SearchDoc> docs = await SearchService.collect();
      Set<SearchModule> modules = docs.map((SearchDoc d) => d.module).toSet();
      expect(modules.contains(SearchModule.memo), isTrue);
      expect(modules.contains(SearchModule.cognition), isTrue);
      expect(modules.contains(SearchModule.ledger), isTrue);
      expect(modules.contains(SearchModule.focus), isTrue);
      expect(modules.contains(SearchModule.work), isTrue);
      expect(modules.contains(SearchModule.fit), isTrue);
      expect(modules.contains(SearchModule.countdown), isTrue);

      // 认知树的正文按纯文本抽出来，不是原始序列化串
      final SearchDoc note = docs.firstWhere(
        (SearchDoc d) => d.title == '搜索索引笔记',
      );
      expect(note.body.contains('标题与正文都进索引'), isTrue);
      expect(note.body.contains('#xunji:doc:'), isFalse);
    });

    test('每条索引都带条目 id，能直达而不是只跳模块首页', () async {
      final List<SearchDoc> docs = await SearchService.collect();
      for (final SearchDoc doc in docs) {
        expect(
          doc.entryId,
          isNotEmpty,
          reason: '${doc.module.label}「${doc.title}」没有条目 id',
        );
      }
      final SearchDoc note = docs.firstWhere(
        (SearchDoc d) => d.title == '搜索索引笔记',
      );
      expect(note.parentId, TreeRepository.instance.defaultTreeId);
      expect(note.entryKind, 'note');
      final SearchDoc ledgerDoc = docs.firstWhere(
        (SearchDoc d) => d.title == '食堂午饭',
      );
      expect(ledgerDoc.entryId.isNotEmpty, isTrue);
      final SearchDoc countdownDoc = docs.firstWhere(
        (SearchDoc d) => d.title == '校赛答辩',
      );
      expect(countdownDoc.entryId, 'c_demo');
    });

    test('标题命中排在正文命中之前', () async {
      final List<SearchDoc> docs = await SearchService.collect();
      final List<SearchDoc> hits = SearchService.search(docs, '搜索');
      expect(hits.length >= 2, isTrue);
      // 标题含「搜索」的笔记应排在前
      expect(hits.first.title.contains('搜索'), isTrue);
    });

    test('空格分词：每个词都要命中', () async {
      final List<SearchDoc> docs = await SearchService.collect();
      final List<SearchDoc> hits = SearchService.search(docs, '搜索 八个模块');
      expect(hits.length, 1);
      expect(hits.single.title, '搜索索引笔记');
      expect(SearchService.search(docs, '搜索 不存在的词').isEmpty, isTrue);
    });

    test('空关键词不返回结果，大小写不敏感', () async {
      final List<SearchDoc> docs = await SearchService.collect();
      expect(SearchService.search(docs, '   ').isEmpty, isTrue);
      expect(SearchService.search(docs, 'FLUTTER').isNotEmpty, isTrue);
    });
  });

  group('今日复盘', () {
    test('汇总与各模块口径一致', () {
      final TodaySnapshot snap = SearchService.today(day: day);
      expect(snap.focusMinutes, 25);
      expect(snap.expenseCents, 1250);
      expect(snap.incomeCents, 10000);
      expect(snap.workMinutes, 540);
      expect(snap.workPayCents > 0, isTrue);
      expect(snap.workoutSets, 4);
      expect(snap.weightText, '60.4 kg');
      expect(snap.todoDone, 1);
    });

    test('只收当天的记录，时间线按时间正序', () {
      final TodaySnapshot snap = SearchService.today(day: day);
      expect(
        snap.entries.any((TodayEntry e) => e.text.contains('昨天的数学')),
        isFalse,
      );

      final List<DateTime?> times = snap.entries
          .map((TodayEntry e) => e.time)
          .toList();
      for (int i = 1; i < times.length; i++) {
        final DateTime? a = times[i - 1];
        final DateTime? b = times[i];
        if (a == null || b == null) continue;
        expect(a.isAfter(b), isFalse);
      }

      expect(
        snap.entries.any((TodayEntry e) => e.text.contains('食堂午饭')),
        isTrue,
      );
      expect(
        snap.entries.any((TodayEntry e) => e.text.contains('校赛答辩')),
        isTrue,
      );
      expect(
        snap.entries.any(
          (TodayEntry e) =>
              e.text.contains('交作业') && e.meta.contains('待办 · 已完成'),
        ),
        isTrue,
      );
    });

    test('没有记录的一天是空复盘', () {
      final TodaySnapshot snap = SearchService.today(day: DateTime(2020, 1, 1));
      expect(snap.isEmpty, isTrue);
      expect(snap.focusMinutes, 0);
      expect(snap.expenseCents, 0);
    });

    test('首页最近记录只收随手记、日记、认知树笔记', () {
      final List<TodayEntry> recent = SearchService.recentEntries(day: day);
      expect(recent.isNotEmpty, isTrue);
      for (final TodayEntry e in recent) {
        expect(
          e.tag,
          anyOf(equals('quick'), equals('diary'), equals('note')),
          reason: '${e.module.name} / ${e.meta} 不该出现在首页最近记录',
        );
      }
      // 输入数据里同时存在打卡、账目、专注、待办、错题，这些一条都不能漏进来。
      expect(
        recent.any((TodayEntry e) => e.module == SearchModule.checkin),
        isFalse,
      );
      expect(
        recent.any((TodayEntry e) => e.module == SearchModule.ledger),
        isFalse,
      );
      expect(
        recent.any((TodayEntry e) => e.module == SearchModule.focus),
        isFalse,
      );
      expect(recent.any((TodayEntry e) => e.tag == 'todo'), isFalse);

      // 从新到旧，且最多 3 条
      expect(recent.length <= 3, isTrue);
      for (int i = 1; i < recent.length; i++) {
        final DateTime? a = recent[i - 1].time;
        final DateTime? b = recent[i].time;
        if (a == null || b == null) continue;
        expect(a.isBefore(b), isFalse);
      }
    });

    test('周/月区间复用同一套汇总口径', () {
      final TodaySnapshot week = SearchService.today(
        day: DateTime(2026, 11, 9),
        end: DateTime(2026, 11, 16),
      );
      expect(week.focusMinutes, 55);
      expect(week.expenseCents, 1250);
      expect(week.incomeCents, 10000);
      expect(week.workMinutes, 540);
      expect(week.workoutSets, 4);
      expect(week.todoDone, 1);
      expect(
        week.entries.any((TodayEntry e) => e.meta.contains('昨天的数学')),
        isTrue,
      );

      final TodaySnapshot month = SearchService.today(
        day: DateTime(2026, 11, 1),
        end: DateTime(2026, 12, 1),
      );
      expect(month.focusMinutes, 55);
      expect(month.expenseCents, 1250);
      expect(
        month.entries.any((TodayEntry e) => e.meta.contains('昨天的数学')),
        isTrue,
      );
    });
  });

  group('历史搜索', () {
    test('去重、置顶、最多 8 条', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SearchHistoryStore.clear();
      for (int i = 0; i < 10; i++) {
        await SearchHistoryStore.add('词$i');
      }
      List<String> history = await SearchHistoryStore.load();
      expect(history.length, 8);
      expect(history.first, '词9');

      history = await SearchHistoryStore.add('词5');
      expect(history.first, '词5');
      expect(history.where((String e) => e == '词5').length, 1);
      expect(history.length, 8);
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

    testWidgets('搜索页输入关键词后直达对应条目', (WidgetTester tester) async {
      await tester.pumpWidget(app(const SearchPage()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('global_search_input')),
        '食堂',
      );
      await tester.pumpAndSettle();

      expect(find.text('食堂午饭'), findsOneWidget);
      expect(find.textContaining('找到 1 条'), findsOneWidget);

      // 点结果应直接落到这一笔账，不再先弹「打开这一条」的中间层
      await tester.tap(find.text('食堂午饭'));
      await tester.pumpAndSettle();
      expect(find.text('打开这一条'), findsNothing);
      expect(find.textContaining('2026-11-14 12:30'), findsOneWidget);
    });

    testWidgets('空态只显示历史搜索，点历史直接出结果', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SearchHistoryStore.clear();
      await SearchHistoryStore.add('食堂');
      await SearchHistoryStore.add('专注');

      await tester.pumpWidget(app(const SearchPage()));
      await tester.pumpAndSettle();

      expect(find.text('最近搜索'), findsOneWidget);
      expect(find.text('专注'), findsOneWidget);
      expect(find.text('食堂'), findsOneWidget);
      expect(find.textContaining('已索引'), findsNothing);

      await tester.tap(find.text('专注'));
      await tester.pumpAndSettle();
      expect(find.textContaining('找到'), findsOneWidget);
      final List<String> history = await SearchHistoryStore.load();
      expect(history.first, '专注');
    });

    testWidgets('清空历史后回到无历史提示', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SearchHistoryStore.add('食堂');

      await tester.pumpWidget(app(const SearchPage()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('search_history_clear')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('search_history_empty')),
        findsOneWidget,
      );
      expect(await SearchHistoryStore.load(), isEmpty);
    });

    testWidgets('记录页右上角日历图标可切换查看日期', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('today_calendar')));
      await tester.pumpAndSettle();
      expect(find.text('选择记录日期'), findsOneWidget);

      await tester.tap(find.text('13'));
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.textContaining('11 月 13 日'), findsOneWidget);
    });

    testWidgets('今日复盘页显示汇总与流水', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      expect(find.text('记录'), findsWidgets);
      expect(find.textContaining('11 月 14 日'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('today_calendar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('today_summary_records')),
        findsOneWidget,
      );
      expect(find.text('专注'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('today_summary_balance')),
        findsOneWidget,
      );
      expect(find.text('+¥87.50'), findsOneWidget);
      expect(find.textContaining('食堂午饭'), findsWidgets);
    });

    testWidgets('当前区间记录很少时给出补记入口', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: appNow())));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('today_quick_add')),
        findsOneWidget,
      );
      expect(find.text('记支出'), findsOneWidget);
      expect(find.text('写便签'), findsOneWidget);
      expect(find.text('去打卡'), findsOneWidget);
    });

    testWidgets('大金额结余单行显示，长标题截断为一行', (WidgetTester tester) async {
      const String longTitle = '中国电信 · 为190****9254充值30.0元，谨防诈骗';
      final LedgerStore store = LedgerStore.instance;
      final DateTime now = appNow();
      final LedgerEntry income = await store.addEntry(
        type: EntryType.income,
        amountCents: 24030,
        accountId: store.accounts.first.id,
        time: now,
        note: '大额收入',
      );
      final LedgerEntry expense = await store.addEntry(
        type: EntryType.expense,
        amountCents: 19524,
        accountId: store.accounts.first.id,
        time: now,
        note: longTitle,
      );
      addTearDown(() => store.deleteEntries(<String>[income.id, expense.id]));

      await tester.pumpWidget(app(TodayPage(day: now)));
      await tester.pumpAndSettle();

      final Text balance = tester.widget<Text>(
        find.textContaining('支 ¥195.24'),
      );
      expect(balance.maxLines, 1, reason: '收支副标必须保持单行，不能换行撑高卡片');
      expect(find.textContaining('收 ¥240.30'), findsOneWidget);
      expect(find.text(longTitle), findsOneWidget);

      final Text title = tester.widget<Text>(find.text(longTitle));
      expect(title.maxLines, 1, reason: '时间线标题超过一行要省略，保证行高一致');
      expect(title.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });

    testWidgets('记录页切到本周和本月，汇总与时间线按区间重算', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('record_range_switch')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('record_range_week')));
      await tester.pumpAndSettle();
      expect(find.textContaining('11 月 9 日 – 11 月 15 日'), findsOneWidget);
      expect(find.text('55 分钟'), findsOneWidget);
      expect(find.text('数学'), findsOneWidget);
      expect(find.text('11 月 14 日 · 周六'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('record_range_month')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('today_date_label')),
        findsNothing,
        reason: '当前月份由 Tab 表达，头部不再重复「2026 年 11 月 · 本月」',
      );
      expect(find.text('55 分钟'), findsOneWidget);
      expect(find.text('11 月 14 日 · 周六'), findsWidgets);
    });

    testWidgets('记录页按类型筛选时间线，概览口径不变', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      // 同一天有账目、便签、专注等多种来源，筛选条应该出现
      expect(
        find.byKey(const ValueKey<String>('today_type_filter')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('today_filter_ledger')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('食堂午饭'), findsOneWidget);
      expect(
        find.textContaining('交作业'),
        findsNothing,
        reason: '筛到账目后，别的类型不该留在时间线里',
      );
      // 概览仍是整段区间的口径，不跟着筛选重算
      expect(
        find.byKey(const ValueKey<String>('today_summary')),
        findsOneWidget,
      );
      expect(find.text('+¥87.50'), findsOneWidget);

      // 待办单独成一档：只剩那条已完成的待办
      await tester.tap(find.byKey(const ValueKey<String>('today_filter_todo')));
      await tester.pumpAndSettle();
      expect(find.textContaining('交作业'), findsOneWidget);
      expect(find.textContaining('食堂午饭'), findsNothing);

      // 「记录」只收文字类（随手记 / 认知树 / 错题），账目、专注、待办都不进来
      await tester.tap(find.byKey(const ValueKey<String>('today_filter_note')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Flutter 状态管理'), findsOneWidget);
      expect(find.textContaining('食堂午饭'), findsNothing);
      expect(find.textContaining('交作业'), findsNothing);
      expect(find.text('数学'), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('today_filter_all')));
      await tester.pumpAndSettle();
      expect(find.textContaining('交作业'), findsWidgets);
    });

    testWidgets('点没有内容的档位停在空态，再点一次回全部', (WidgetTester tester) async {
      // 11/13 只有一轮专注，没有账目
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 13, 12))));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('today_filter_ledger')),
      );
      await tester.pumpAndSettle();

      expect(find.text('这一天没有账单记录'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('today_empty_note')),
        findsOneWidget,
        reason: '空档位要说明别的类型在「全部」里，否则看着像数据丢了',
      );
      expect(find.text('数学'), findsNothing, reason: '空档位不能静默退回「全部」，否则点了像没反应');

      // 再点同一个图标＝取消筛选
      await tester.tap(
        find.byKey(const ValueKey<String>('today_filter_ledger')),
      );
      await tester.pumpAndSettle();
      expect(find.text('数学'), findsOneWidget);
    });

    testWidgets('换区间不丢筛选：周/月切换后仍停在选中的那一档', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      // 先筛到账目：时间线只剩食堂午饭
      await tester.tap(
        find.byKey(const ValueKey<String>('today_filter_ledger')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('食堂午饭'), findsOneWidget);
      expect(find.textContaining('交作业'), findsNothing);

      // 切到本周：筛选不该被踢回「全部」
      await tester.tap(find.byKey(const ValueKey<String>('record_range_week')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('食堂午饭'),
        findsOneWidget,
        reason: '换区间后仍按账目筛，实机反馈过这里会跳回全部',
      );
      expect(find.textContaining('交作业'), findsNothing);

      // 再切到本月：还是账目
      await tester.tap(
        find.byKey(const ValueKey<String>('record_range_month')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('食堂午饭'), findsOneWidget);
      expect(find.textContaining('交作业'), findsNothing);

      // 点「全部」才回到整段时间线
      await tester.tap(find.byKey(const ValueKey<String>('today_filter_all')));
      await tester.pumpAndSettle();
      expect(find.textContaining('交作业'), findsWidgets);
    });

    testWidgets('未勾选的待办计入待处理，并出现在时间线里', (WidgetTester tester) async {
      const String todoId = 's_todo_open';
      await MemoStore.instance.upsert(
        MemoItem(
          id: todoId,
          kind: MemoKind.todo,
          text: '复习错题',
          createdAt: DateTime(2026, 11, 14, 9, 5),
          updatedAt: DateTime(2026, 11, 14, 9, 5),
        ),
      );
      addTearDown(() => MemoStore.instance.purge(todoId));

      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      // 没有截止日期的待办以前被漏掉，待处理恒为 0
      expect(find.text('待处理 1 项'), findsOneWidget);
      expect(find.textContaining('待办 · 待处理'), findsOneWidget);
    });

    testWidgets('概览第一格用「条目」，不再和页名「记录」重复', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      expect(find.text('条目'), findsOneWidget);
      // 页名仍是「记录」，且只剩这一处是裸「记录」二字
      expect(find.text('记录'), findsOneWidget);
    });

    testWidgets('概览四格可点：点「条目」把筛选复位回全部', (WidgetTester tester) async {
      await tester.pumpWidget(app(TodayPage(day: DateTime(2026, 11, 14, 12))));
      await tester.pumpAndSettle();

      // 先筛到文字类，时间线上只剩随手记
      await tester.tap(find.byKey(const ValueKey<String>('today_filter_note')));
      await tester.pumpAndSettle();
      expect(find.textContaining('食堂午饭'), findsNothing);

      // 点「条目」这一格＝我要看整段时间线，筛选回到「全部」
      await tester.tap(
        find.byKey(const ValueKey<String>('today_summary_records')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('食堂午饭'), findsOneWidget);
      expect(find.textContaining('交作业'), findsWidgets);

      // 四格都挂了点击：其它三格各自进专注 / 便签 / 记账
      for (final String key in <String>[
        'today_summary_focus',
        'today_summary_todo',
        'today_summary_balance',
      ]) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey<String>(key)),
            matching: find.byType(InkWell),
          ),
          findsOneWidget,
          reason: '$key 应该可点',
        );
      }
    });
  });

  group('时间线排序', () {
    test('全天记录排在当天组首，不依赖时刻恰好是零点', () {
      final List<TodayEntry> entries = <TodayEntry>[
        TodayEntry(
          module: SearchModule.ledger,
          text: '午饭',
          time: DateTime(2026, 11, 14, 9),
        ),
        TodayEntry(
          module: SearchModule.checkin,
          text: '打卡',
          time: DateTime(2026, 11, 14, 18),
          allDay: true,
        ),
        TodayEntry(
          module: SearchModule.ledger,
          text: '晚饭',
          time: DateTime(2026, 11, 14, 20),
        ),
      ];

      entries.sort(compareTimelineEntries);

      expect(entries.map((TodayEntry e) => e.text).toList(), <String>[
        '打卡',
        '午饭',
        '晚饭',
      ]);
    });

    test('跨日期先按天排，全天条目不会跨组抢位', () {
      final List<TodayEntry> entries = <TodayEntry>[
        TodayEntry(
          module: SearchModule.memo,
          text: '今天的待办',
          time: DateTime(2026, 11, 17, 9, 5),
          allDay: true,
        ),
        TodayEntry(
          module: SearchModule.ledger,
          text: '昨天支出',
          time: DateTime(2026, 11, 16, 15, 16),
        ),
        TodayEntry(
          module: SearchModule.ledger,
          text: '今天支出',
          time: DateTime(2026, 11, 17, 1, 22),
        ),
      ];

      entries.sort(compareTimelineEntries);

      expect(entries.map((TodayEntry e) => e.text).toList(), <String>[
        '昨天支出',
        '今天的待办',
        '今天支出',
      ]);
    });
  });
}
