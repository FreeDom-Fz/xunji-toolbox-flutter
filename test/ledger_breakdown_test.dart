import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/ledger_breakdown.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/ledger/pages/ledger_page.dart';
import 'package:studyapp/ledger/pages/ledger_stats_page.dart';
import 'package:studyapp/util/app_clock.dart';

LedgerEntry entry({
  required String id,
  required EntryType type,
  required int cents,
  required DateTime time,
  String categoryId = 'cat_food',
  String note = '',
  List<String> tags = const <String>[],
  bool refunded = false,
}) {
  return LedgerEntry(
    id: id,
    bookId: LedgerStore.defaultBookId,
    type: type,
    amountCents: cents,
    categoryId: categoryId,
    accountId: 'acc_cash',
    time: time,
    note: note,
    tags: tags,
    refunded: refunded,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 把「现在」钉在夹具所在的那一天：区间默认值、近 N 个月起止、「较 X 月」同环比、
  // 记账页只列当月、记录页的本周/本月，全从 appNow() 取。不钉死就会随真实日期漂移，
  // 跑测试那天一过夹具月份，断言集体失配，和被改的代码没关系。
  debugNowOverride = () => DateTime(2026, 11, 20, 10);
  tearDownAll(() => debugNowOverride = null);
  final DateTime from = DateTime(2026, 11, 1);
  final DateTime to = DateTime(2026, 12, 1);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LedgerStore.instance.load(force: true);
  });

  Future<void> seed(List<LedgerEntry> items) async {
    await LedgerStore.instance.addEntries(items);
  }

  group('四口径', () {
    test('人情与退款原单从真实消费里剔掉，资金搬运单独计', () async {
      await seed(<LedgerEntry>[
        entry(id: 'e1', type: EntryType.expense, cents: 300, time: DateTime(2026, 11, 13, 8), note: '莲洁超市 · 面包'),
        entry(
          id: 'e2',
          type: EntryType.expense,
          cents: 1000,
          time: DateTime(2026, 11, 12, 12),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '发给妈 (黄)',
        ),
        entry(
          id: 'e3',
          type: EntryType.expense,
          cents: 800,
          time: DateTime(2026, 11, 10, 9),
          categoryId: 'cat_shop',
          refunded: true,
          note: '拼多多 · 数据线',
        ),
        entry(id: 't1', type: EntryType.transfer, cents: 2000, time: DateTime(2026, 11, 9, 10)),
        entry(
          id: 'i1',
          type: EntryType.income,
          cents: 500,
          time: DateTime(2026, 11, 8, 8),
          categoryId: 'cat_redpacket',
          note: '老弟 · 红包',
        ),
        entry(
          id: 'i2',
          type: EntryType.income,
          cents: 800,
          time: DateTime(2026, 11, 7, 8),
          categoryId: 'cat_other_in',
          tags: const <String>['退款'],
          note: '拼多多平台商户 · 退款',
        ),
        entry(id: 'o1', type: EntryType.expense, cents: 900, time: DateTime(2026, 10, 31, 8)),
      ]);
      final LedgerBreakdown s = LedgerBreakdown.of(LedgerStore.instance, from: from, to: to);

      expect(s.expenseCents, 2100, reason: '300 + 1000 + 800，10-31 那笔不在区间');
      expect(s.incomeCents, 1300);
      expect(s.socialExpenseCents, 1000);
      expect(s.socialExpenseCount, 1);
      expect(s.socialIncomeCents, 500);
      expect(s.socialIncomeCount, 1);
      expect(s.consumptionCents, 300, reason: '2100 − 人情 1000 − 退款原单 800');
      expect(s.consumptionCount, 1);
      expect(s.transferCents, 2000);
      expect(s.transferCount, 1);
      expect(s.refundedExpenseCents, 800);
      expect(s.refundedExpenseCount, 1);
      expect(s.refundIncomeCents, 800);
      expect(s.refundIncomeCount, 1);
    });

    test('碎笔只算 5 元以下，按备注首段归商户', () async {
      await seed(<LedgerEntry>[
        entry(id: 'm1', type: EntryType.expense, cents: 360, time: DateTime(2026, 11, 13, 8), note: '吉水县莲洁超市 · PCD主扫'),
        entry(id: 'm2', type: EntryType.expense, cents: 285, time: DateTime(2026, 11, 12, 8), note: '吉水县莲洁超市 · 水'),
        entry(id: 'm3', type: EntryType.expense, cents: 499, time: DateTime(2026, 11, 11, 8), note: '食堂收款 · 早饭'),
        entry(id: 'm4', type: EntryType.expense, cents: 500, time: DateTime(2026, 11, 10, 8), note: '食堂收款 · 午饭'),
        entry(
          id: 'm5',
          type: EntryType.expense,
          cents: 1000,
          time: DateTime(2026, 11, 9, 8),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '发给老弟',
        ),
      ]);
      final LedgerBreakdown s = LedgerBreakdown.of(LedgerStore.instance, from: from, to: to);
      expect(s.microCount, 3, reason: '500 分不算碎笔，转账也不算');
      expect(s.microCents, 360 + 285 + 499);
      expect(s.microMerchants.first.name, '莲洁超市', reason: '行政区前缀被归一掉');
      expect(s.microMerchants.first.count, 2);
      expect(s.consumptionCents, 360 + 285 + 499 + 500);
      expect(s.topMerchants.first.name, '食堂收款');
      expect(s.topMerchants.first.cents, 499 + 500);
      expect(s.topMerchants.first.count, 2);
    });
  });

  group('备份', () {
    test('备份带上统计视图偏好，恢复后还是那个跨度', () async {
      await LedgerStore.instance.setStatsView(mode: 'year', span: 5);
      final String json = LedgerStore.instance.backupJson();
      expect(json.contains('"statsSpan":5'), isTrue);
      expect(json.contains('"statsMode":"year"'), isTrue);

      await LedgerStore.instance.setStatsView(mode: 'month', span: 1);
      final String msg = await LedgerStore.instance.restoreFromJson(json);
      expect(msg, contains('已恢复'));
      expect(LedgerStore.instance.statsMode, 'year');
      expect(LedgerStore.instance.statsSpan, 5);
    });
  });

  group('统计页', () {
    testWidgets('渲染口径拆分 / Top 商户 / 碎笔，按按钮可展开', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'a', type: EntryType.expense, cents: 37085, time: DateTime(2026, 11, 13, 8), note: '吉水县莲洁超市 · 面包'),
        entry(
          id: 'b',
          type: EntryType.expense,
          cents: 255162,
          time: DateTime(2026, 11, 12, 8),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '嘉杰(花欲有情)',
        ),
        entry(id: 'c', type: EntryType.expense, cents: 360, time: DateTime(2026, 11, 11, 8), note: '莲洁超市 · 水'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerStatsPage()));
      await tester.pumpAndSettle();

      expect(find.text('真实消费'), findsOneWidget);
      expect(find.text('人情往来'), findsOneWidget);
      expect(find.text('资金搬运'), findsOneWidget);
      expect(find.text('退款冲抵'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('支出 Top 商户'), 260);
      await tester.pumpAndSettle();
      expect(find.text('支出 Top 商户'), findsOneWidget);

      await tester.scrollUntilVisible(find.textContaining('碎笔（单笔 < ¥5）'), 260);
      await tester.pumpAndSettle();
      expect(find.textContaining('碎笔（单笔 < ¥5）'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_micro_toggle')));
      await tester.pumpAndSettle();
      expect(find.text('收起'), findsOneWidget);
    });

    testWidgets('点分类行 / 商户行只看这个区间里的流水', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(
          id: 'd1',
          type: EntryType.expense,
          cents: 300,
          time: DateTime(now.year, now.month, 2, 8),
          note: '莲洁超市 · 面包',
        ),
        entry(
          id: 'd2',
          type: EntryType.expense,
          cents: 700,
          time: DateTime(now.year, now.month, 2, 9),
          note: '莲洁超市 · 牛奶',
        ),
        entry(
          id: 'd3',
          type: EntryType.expense,
          cents: 950,
          time: DateTime(now.year, now.month, 3, 8),
          categoryId: 'cat_shop',
          note: '拼多多 · 数据线',
        ),
        entry(
          id: 'd4',
          type: EntryType.expense,
          cents: 500,
          time: DateTime(now.year, now.month - 1, 20, 8),
          note: '莲洁超市 · 上月的面包',
        ),
      ]);
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, now.month, 1))));
      await tester.pumpAndSettle();

      // 分类排行（餐饮）：点开只列这个分类、这个月的流水
      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_drill_cat_cat_food')), 260);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_cat_cat_food')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_drill_title')), findsOneWidget);
      expect(find.textContaining('2 笔 · 合计 ¥10.00'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey<String>('ledger_drill_list')), matching: find.text('莲洁超市')),
        findsNWidgets(2),
        reason: '两笔都是莲洁超市',
      );
      expect(find.text('面包'), findsOneWidget, reason: '备注第二段作为副标题');
      expect(find.text('牛奶'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey<String>('ledger_drill_list')), matching: find.text('拼多多')),
        findsNothing,
        reason: '别的分类不进来',
      );
      expect(find.text('上月的面包'), findsNothing, reason: '区间外不进来');

      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_close')));
      await tester.pumpAndSettle();

      // Top 商户（莲洁超市）：点开还是这些流水
      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_drill_merchant_0')), 260);
      await tester.pumpAndSettle();
      expect(find.text('莲洁超市'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_merchant_0')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 笔 · 合计 ¥10.00'), findsOneWidget);
      expect(find.text('牛奶'), findsOneWidget);
    });
  });

  group('流水列表跟着区间', () {
    testWidgets('带区间进来只列区间内，且沿用分类与商户条件', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'l1', type: EntryType.expense, cents: 300, time: DateTime(2026, 3, 5, 8), note: '莲洁超市 · 面包'),
        entry(id: 'l2', type: EntryType.expense, cents: 700, time: DateTime(2026, 9, 20, 8), note: '莲洁超市 · 牛奶'),
        entry(id: 'l3', type: EntryType.expense, cents: 500, time: DateTime(2026, 5, 8, 8), note: '食堂收款 · 午饭'),
        entry(id: 'l4', type: EntryType.expense, cents: 900, time: DateTime(2026, 10, 8, 8), note: '莲洁超市 · 饮料'),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: LedgerPage(
            initialFrom: DateTime(2026, 3, 1),
            initialTo: DateTime(2026, 10, 1),
            initialCategoryId: 'cat_food',
            initialMerchant: '莲洁超市',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Text title = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_range_title')));
      expect(title.data, '2026 年 3 月 – 9 月');
      expect(find.byKey(const ValueKey<String>('ledger_row_l1')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_row_l2')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_row_l3')), findsNothing, reason: '食堂不是这个商户');
      expect(find.byKey(const ValueKey<String>('ledger_row_l4')), findsNothing, reason: '10 月在区间外');

      // 概览合计跟着筛选走，和列表一致
      final Text total = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_total_expense')));
      expect(total.data, '¥10.00');

      // 箭头整段平移一个月
      await tester.tap(find.byKey(const ValueKey<String>('ledger_prev_month')));
      await tester.pumpAndSettle();
      final Text shifted = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_range_title')));
      expect(shifted.data, '2026 年 2 月 – 8 月');
      expect(find.byKey(const ValueKey<String>('ledger_row_l2')), findsNothing, reason: '9 月被移出窗口');
      expect(find.byKey(const ValueKey<String>('ledger_row_l1')), findsOneWidget, reason: '3 月仍在 2–8 月窗口里');
    });

    testWidgets('从统计页下钻能进到同一区间的流水列表', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(
          id: 'n1',
          type: EntryType.expense,
          cents: 300,
          time: DateTime(now.year, now.month, 2, 8),
          note: '莲洁超市 · 面包',
        ),
        entry(
          id: 'o1',
          type: EntryType.expense,
          cents: 900,
          time: DateTime(now.year, now.month - 1, 8, 8),
          note: '莲洁超市 · 上月的饮料',
        ),
      ]);
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, now.month, 1))));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_drill_cat_cat_food')), 260);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_cat_cat_food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_open')));
      await tester.pumpAndSettle();

      final Text title = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_range_title')));
      expect(title.data, '${now.year} 年 ${now.month} 月');
      expect(find.byKey(const ValueKey<String>('ledger_row_n1')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_row_o1')), findsNothing, reason: '区间外那条不进列表');
    });
  });

  group('月视图 / 年视图', () {
    testWidgets('区间筛选作用于整页，年视图按整年汇总', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(id: 'y1', type: EntryType.expense, cents: 1200, time: DateTime(now.year, 1, 10, 8), note: '一月'),
        entry(id: 'y2', type: EntryType.expense, cents: 800, time: DateTime(now.year, 3, 10, 8), note: '三月'),
        entry(id: 'y4', type: EntryType.expense, cents: 300, time: DateTime(now.year, 9, 10, 8), note: '九月'),
        entry(id: 'y3', type: EntryType.expense, cents: 500, time: DateTime(now.year, 11, 10, 8), note: '十一月'),
      ]);
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, 11, 1))));
      await tester.pumpAndSettle();

      // 默认单月：只看 11 月
      expect(find.text('${now.year} 年 11 月'), findsOneWidget);
      expect(find.text('¥5.00'), findsNWidgets(2), reason: '概览支出与真实消费都只算 11 月');
      expect(find.text('${now.year} 年 11 月 – 11 月'), findsNothing, reason: '单月不显示区间明细');

      await tester.scrollUntilVisible(find.text('11 月趋势'), 300);
      await tester.pumpAndSettle();
      expect(find.text('11 月趋势'), findsOneWidget);
      expect(find.text('本月'), findsOneWidget, reason: '区间按钮在单月时显示「本月」');

      // 选近 3 个月：整页跟着变
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_span')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_quick_3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_apply')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('${now.year} 年 9 月 – 11 月'), -300);
      await tester.pumpAndSettle();
      expect(find.text('近 3 个月'), findsOneWidget, reason: '标题显示区间');
      expect(find.text('${now.year} 年 9 月 – 11 月'), findsOneWidget);
      expect(find.text('¥8.00'), findsNWidgets(2), reason: '概览支出与真实消费都变成 9 + 11 月');

      // 箭头平移整段窗口：9–11 月 → 8–10 月
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_prev')));
      await tester.pumpAndSettle();
      expect(find.text('${now.year} 年 8 月 – 10 月'), findsNWidgets(2), reason: '止月不在本月，标题与明细都写区间');
      expect(find.text('¥3.00'), findsNWidgets(2), reason: '8–10 月只剩 9 月的 300 分');
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_next')));
      await tester.pumpAndSettle();
      expect(find.text('${now.year} 年 9 月 – 11 月'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('近 3 个月趋势'), 300);
      await tester.pumpAndSettle();
      expect(find.text('近 3 个月趋势'), findsOneWidget);
      expect(find.text('3 个月'), findsOneWidget, reason: '区间按钮显示当前月数');

      await tester.scrollUntilVisible(find.textContaining('区间消费'), 300);
      await tester.pumpAndSettle();
      expect(find.text('区间消费（3 个月）'), findsOneWidget, reason: '区间跨 3 个月，标题带月数');
      expect(find.textContaining('月均 ¥2.66'), findsOneWidget, reason: '800 分 / 3 个月');

      // 年视图：整年 2800 分
      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_stats_mode_year')), -300);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_mode_year')));
      await tester.pumpAndSettle();

      expect(find.text('${now.year} 年'), findsOneWidget);
      expect(find.text('¥28.00'), findsNWidgets(2), reason: '整年 1200 + 800 + 300 + 500：概览与真实消费各一处');

      await tester.scrollUntilVisible(find.text('${now.year} 年 1–${now.month} 月趋势'), 300);
      await tester.pumpAndSettle();
      expect(find.text('${now.year} 年 1–${now.month} 月趋势'), findsOneWidget);
      expect(find.text('近 3 个月趋势'), findsNothing, reason: '年视图固定看整年');

      await tester.scrollUntilVisible(find.textContaining('年度消费'), 300);
      await tester.pumpAndSettle();
      expect(find.textContaining('年度消费'), findsOneWidget);
      expect(find.textContaining('月均'), findsOneWidget, reason: '没有预算时只给月均');
      expect(find.textContaining('还没有设置预算'), findsOneWidget);

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_stats_mode_month')), -300);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_mode_month')));
      await tester.pumpAndSettle();
      expect(find.text('近 3 个月'), findsOneWidget, reason: '切回月视图保留上次选的区间');
    });

    testWidgets('可以手选起止月，任意固定窗口也作用于整页', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(id: 'r1', type: EntryType.expense, cents: 800, time: DateTime(now.year, 3, 10, 8), note: '三月'),
        entry(id: 'r2', type: EntryType.expense, cents: 300, time: DateTime(now.year, 9, 10, 8), note: '九月'),
        entry(id: 'r3', type: EntryType.expense, cents: 500, time: DateTime(now.year, 11, 10, 8), note: '十一月'),
      ]);
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, 11, 1))));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('11 月趋势'), 300);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_span')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_from')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(ValueKey<String>('ledger_range_month_${now.year}-3')),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey<String>('ledger_range_month_${now.year}-3')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_to')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(ValueKey<String>('ledger_range_month_${now.year}-9')),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey<String>('ledger_range_month_${now.year}-9')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_apply')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_stats_range_detail')), -300);
      await tester.pumpAndSettle();
      expect(find.text('${now.year} 年 3 月 – 9 月'), findsNWidgets(2), reason: '标题与区间明细各一处');
      expect(find.text('¥11.00'), findsNWidgets(2), reason: '3 月 800 + 9 月 300：概览与真实消费');

      await tester.scrollUntilVisible(find.text('7 个月趋势'), 300);
      await tester.pumpAndSettle();
      expect(find.text('7 个月趋势'), findsOneWidget);
      expect(find.text('3–9 月'), findsOneWidget, reason: '区间按钮在固定窗口时显示起止月');
      expect(find.text('月均 ¥1.57 · 按 7 个月算'), findsOneWidget, reason: '1100 分 / 7 个月');
    });

    testWidgets('记住上次选的区间：重开统计页还是那个跨度', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(id: 'm1', type: EntryType.expense, cents: 800, time: DateTime(now.year, 9, 10, 8), note: '九月'),
        entry(id: 'm2', type: EntryType.expense, cents: 500, time: DateTime(now.year, 11, 10, 8), note: '十一月'),
      ]);
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, 11, 1))));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('11 月趋势'), 300);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats_span')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_quick_3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_range_apply')));
      await tester.pumpAndSettle();
      expect(find.text('近 3 个月'), findsOneWidget);

      // 重开页面（相当于退出再进）：沿用近 3 个月
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(MaterialApp(home: LedgerStatsPage(initialMonth: DateTime(now.year, 11, 1))));
      await tester.pumpAndSettle();
      expect(find.text('近 3 个月'), findsOneWidget, reason: '跨度记在本机');
      expect(find.text('¥13.00'), findsNWidgets(2), reason: '9 月 800 + 11 月 500');
    });
  });

  group('区间预算按月累计', () {
    testWidgets('跨 3 个月时上限是月预算 × 3，逐项给已用、剩余与月均', (WidgetTester tester) async {
      final DateTime now = appNow();
      await seed(<LedgerEntry>[
        entry(
          id: 'b1',
          type: EntryType.expense,
          cents: 300,
          time: DateTime(now.year, now.month, 5, 8),
          note: '莲洁超市 · 面包',
        ),
        entry(
          id: 'b2',
          type: EntryType.expense,
          cents: 500,
          time: DateTime(now.year, now.month, 20, 8),
          note: '食堂收款 · 午饭',
        ),
      ]);
      await LedgerStore.instance.setBudgetTotal(100000);

      await tester.pumpWidget(
        MaterialApp(
          home: LedgerPage(
            initialFrom: DateTime(now.year, now.month - 2, 1),
            initialTo: DateTime(now.year, now.month + 1, 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_span_budget_used')), 300);
      await tester.pumpAndSettle();
      final Text used = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_span_budget_used')));
      expect(used.data, startsWith('8 / 3,000'), reason: '月预算 1,000 × 3 个月');
      final Text left = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_span_budget_left')));
      expect(left.data, contains('还剩'), reason: '没超上限');
      expect(left.data, contains('2,992'));
      expect(left.data, contains('月均'));
    });
  });

  group('主页预算', () {
    testWidgets('预算只按真实消费算，人情与退款原单不占额度', (WidgetTester tester) async {
      final DateTime month = DateTime(appNow().year, appNow().month, 1);
      await seed(<LedgerEntry>[
        entry(
          id: 'p1',
          type: EntryType.expense,
          cents: 300,
          time: month.add(const Duration(days: 1, hours: 8)),
          note: '莲洁超市 · 面包',
        ),
        entry(
          id: 'p2',
          type: EntryType.expense,
          cents: 1000,
          time: month.add(const Duration(days: 2, hours: 12)),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '发给妈',
        ),
        entry(
          id: 'p3',
          type: EntryType.expense,
          cents: 800,
          time: month.add(const Duration(days: 3, hours: 9)),
          categoryId: 'cat_shop',
          refunded: true,
          note: '拼多多 · 数据线',
        ),
      ]);
      await LedgerStore.instance.setBudgetTotal(100000);

      await tester.pumpWidget(const MaterialApp(home: LedgerPage()));
      await tester.pumpAndSettle();

      expect(find.text('预算只算消费，不含人情往来与退款原单'), findsOneWidget);
      expect(find.text('本月预算 ¥1,000.00，还剩 ¥997.00'), findsOneWidget);
      expect(find.textContaining('已超预算'), findsNothing);
    });
  });
}
