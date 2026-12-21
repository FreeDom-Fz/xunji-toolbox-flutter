import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/ledger_breakdown.dart';
import 'package:studyapp/ledger/data/ledger_fixed.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/ledger/pages/ledger_page.dart';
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
  final DateTime now = DateTime(2026, 11, 13, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LedgerStore.instance.load(force: true);
  });

  Future<void> seed(List<LedgerEntry> items) async {
    await LedgerStore.instance.addEntries(items);
  }

  group('商户名归一', () {
    test('行政区前缀与公司后缀剥掉，动词根不动', () {
      expect(LedgerBreakdown.normalizeMerchant('吉水县莲洁超市'), '莲洁超市');
      expect(LedgerBreakdown.normalizeMerchant('深圳市美佳顺超市'), '美佳顺超市');
      expect(LedgerBreakdown.normalizeMerchant('某某科技有限公司'), '某某科技');
      expect(LedgerBreakdown.normalizeMerchant('A加游泳健身中心'), 'A加游泳健身中心');
      expect(LedgerBreakdown.normalizeMerchant('莲洁超市'), '莲洁超市');
    });

    test('包含关系把短名并进长名，4 字下限挡住通用词', () {
      final Map<String, String> map = LedgerBreakdown.canonicalMap(<String>['A加游泳健身', 'A加游泳健身中心', '超市', '食堂']);
      expect(map['A加游泳健身'], 'A加游泳健身中心');
      expect(map['A加游泳健身中心'], 'A加游泳健身中心');
      expect(map['超市'], '超市', reason: '两个字不合并');
      expect(map['食堂'], '食堂');
    });

    test('聚合把分裂的两个商户算成一条', () async {
      await seed(<LedgerEntry>[
        entry(id: 's1', type: EntryType.expense, cents: 300, time: DateTime(2026, 11, 3, 8), note: '莲洁超市 · 面包'),
        entry(id: 's2', type: EntryType.expense, cents: 700, time: DateTime(2026, 11, 5, 8), note: '吉水县莲洁超市 · 米'),
        entry(
          id: 's3',
          type: EntryType.expense,
          cents: 200,
          time: DateTime(2026, 11, 6, 8),
          categoryId: 'cat_sport',
          note: 'A加游泳健身 · 单次',
        ),
        entry(
          id: 's4',
          type: EntryType.expense,
          cents: 200,
          time: DateTime(2026, 11, 8, 8),
          categoryId: 'cat_sport',
          note: 'A加游泳健身中心 · 单次',
        ),
      ]);
      final LedgerBreakdown s = LedgerBreakdown.of(
        LedgerStore.instance,
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 12, 1),
      );
      expect(s.topMerchants.length, 2, reason: '两个商户各被拆成两条，归一后合并');
      expect(s.topMerchants.first.name, '莲洁超市');
      expect(s.topMerchants.first.cents, 1000);
      expect(s.topMerchants.first.count, 2);
      expect(s.topMerchants[1].name, 'A加游泳健身中心');
      expect(s.topMerchants[1].cents, 400);
    });

    test('列表按商户筛选认别名', () {
      final LedgerEntry e = entry(
        id: 'x',
        type: EntryType.expense,
        cents: 300,
        time: DateTime(2026, 11, 3, 8),
        note: '吉水县莲洁超市 · 面包',
      );
      expect(LedgerBreakdown.merchantMatches(e, '莲洁超市'), isTrue);
      expect(LedgerBreakdown.merchantMatches(e, '美佳顺超市'), isFalse);
      final LedgerEntry e2 = entry(
        id: 'y',
        type: EntryType.expense,
        cents: 200,
        time: DateTime(2026, 11, 3, 8),
        note: 'A加游泳健身中心 · 单次',
      );
      expect(LedgerBreakdown.merchantMatches(e2, 'A加游泳健身'), isTrue);
    });
  });

  group('同环比文案', () {
    test('涨跌 / 持平 / 新增 / 都没有', () {
      expect(LedgerBreakdown.deltaText(1124, 1000), '+12.4%');
      expect(LedgerBreakdown.deltaText(969, 1000), '−3.1%');
      expect(LedgerBreakdown.deltaText(1000, 1000), '持平');
      expect(LedgerBreakdown.deltaText(3999, 4000), '持平', reason: '0.025% 的噪声算持平');
      expect(LedgerBreakdown.deltaText(100, 0), '新增');
      expect(LedgerBreakdown.deltaText(0, 0), '—');
      expect(LedgerBreakdown.deltaText(3000, 1000), '+200%', reason: '整百分比不带小数');
    });
  });

  group('固定支出识别', () {
    test('连续 3 个月、金额稳定的电信被认出来', () async {
      await seed(<LedgerEntry>[
        entry(
          id: 't1',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 9, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 't2',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 10, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 't3',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 11, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
      ]);
      final List<FixedExpense> out = LedgerFixed.detect(LedgerStore.instance, now: now);
      expect(out.length, 1);
      expect(out.first.name, '中国电信');
      expect(out.first.monthlyCents, 2994);
      expect(out.first.months, 3);
      expect(out.first.count, 3);
      expect(out.first.manual, isFalse);
    });

    test('金额波动大、每月笔数多、太久没花的都不算', () async {
      await seed(<LedgerEntry>[
        entry(id: 'u1', type: EntryType.expense, cents: 1000, time: DateTime(2026, 9, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'u2', type: EntryType.expense, cents: 1500, time: DateTime(2026, 10, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'u3', type: EntryType.expense, cents: 2000, time: DateTime(2026, 11, 6, 8), note: '某维修店 · 修车'),
        for (int i = 0; i < 4; i++)
          entry(
            id: 'f${i}9',
            type: EntryType.expense,
            cents: 500,
            time: DateTime(2026, 9, 2 + i, 8),
            note: '食堂收款 · 午饭',
          ),
        for (int i = 0; i < 4; i++)
          entry(
            id: 'f${i}10',
            type: EntryType.expense,
            cents: 500,
            time: DateTime(2026, 10, 2 + i, 8),
            note: '食堂收款 · 午饭',
          ),
        for (int i = 0; i < 4; i++)
          entry(
            id: 'f${i}11',
            type: EntryType.expense,
            cents: 500,
            time: DateTime(2026, 11, 2 + i, 8),
            note: '食堂收款 · 午饭',
          ),
        entry(id: 'g1', type: EntryType.expense, cents: 1000, time: DateTime(2026, 4, 6, 8), note: '旧房租 · 房租'),
        entry(id: 'g2', type: EntryType.expense, cents: 1000, time: DateTime(2026, 5, 6, 8), note: '旧房租 · 房租'),
        entry(id: 'g3', type: EntryType.expense, cents: 1000, time: DateTime(2026, 6, 6, 8), note: '旧房租 · 房租'),
      ]);
      final List<FixedExpense> out = LedgerFixed.detect(LedgerStore.instance, now: now);
      expect(out, isEmpty);
    });

    test('人情往来与退款原单不进固定支出', () async {
      await seed(<LedgerEntry>[
        entry(
          id: 'r1',
          type: EntryType.expense,
          cents: 2000,
          time: DateTime(2026, 9, 6, 8),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '老弟 · 转账',
        ),
        entry(
          id: 'r2',
          type: EntryType.expense,
          cents: 2000,
          time: DateTime(2026, 10, 6, 8),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '老弟 · 转账',
        ),
        entry(
          id: 'r3',
          type: EntryType.expense,
          cents: 2000,
          time: DateTime(2026, 11, 6, 8),
          categoryId: 'cat_social',
          tags: const <String>['转账'],
          note: '老弟 · 转账',
        ),
      ]);
      expect(LedgerFixed.detect(LedgerStore.instance, now: now), isEmpty);
    });

    test('手动标记不受阈值限制，手动排除永不出现', () async {
      await seed(<LedgerEntry>[
        entry(
          id: 'm1',
          type: EntryType.expense,
          cents: 20000,
          time: DateTime(2026, 11, 2, 8),
          categoryId: 'cat_sport',
          note: '力健健身房 · 月卡',
        ),
      ]);
      expect(LedgerFixed.detect(LedgerStore.instance, now: now), isEmpty, reason: '只出现过一个月，自动识别不认');

      await LedgerStore.instance.setFixedMark('力健健身房', true);
      final List<FixedExpense> marked = LedgerFixed.detect(
        LedgerStore.instance,
        now: now,
        marks: LedgerStore.instance.fixedMarks,
      );
      expect(marked.length, 1);
      expect(marked.first.name, '力健健身房');
      expect(marked.first.manual, isTrue);
      expect(marked.first.monthlyCents, 20000);

      await LedgerStore.instance.setFixedMark('力健健身房', false);
      expect(LedgerStore.instance.fixedHides.contains('力健健身房'), isTrue);
      expect(
        LedgerFixed.detect(LedgerStore.instance, now: now, hides: LedgerStore.instance.fixedHides),
        isEmpty,
        reason: '手动排除优先',
      );
    });

    test('别名商户合并后再判断连续性', () async {
      await seed(<LedgerEntry>[
        entry(
          id: 'a1',
          type: EntryType.expense,
          cents: 20000,
          time: DateTime(2026, 9, 3, 8),
          categoryId: 'cat_sport',
          note: 'A加游泳健身 · 月卡',
        ),
        entry(
          id: 'a2',
          type: EntryType.expense,
          cents: 20000,
          time: DateTime(2026, 10, 3, 8),
          categoryId: 'cat_sport',
          note: 'A加游泳健身中心 · 月卡',
        ),
        entry(
          id: 'a3',
          type: EntryType.expense,
          cents: 20000,
          time: DateTime(2026, 11, 3, 8),
          categoryId: 'cat_sport',
          note: 'A加游泳健身 · 月卡',
        ),
      ]);
      final List<FixedExpense> out = LedgerFixed.detect(LedgerStore.instance, now: now);
      expect(out.length, 1);
      expect(out.first.name, 'A加游泳健身中心', reason: '落规范名');
      expect(out.first.months, 3);
    });
    test('识别条件可放宽：默认挡住的商户调宽后能认出来', () async {
      await seed(<LedgerEntry>[
        entry(id: 'w1', type: EntryType.expense, cents: 1000, time: DateTime(2026, 9, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'w2', type: EntryType.expense, cents: 1500, time: DateTime(2026, 10, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'w3', type: EntryType.expense, cents: 2000, time: DateTime(2026, 11, 6, 8), note: '某维修店 · 修车'),
      ]);
      expect(LedgerFixed.detect(LedgerStore.instance, now: now), isEmpty, reason: '波动 62.5% 超过默认 10%');
      final List<FixedExpense> relaxed = LedgerFixed.detect(
        LedgerStore.instance,
        now: now,
        rules: const FixedRules(maxDeviation: 1.0),
      );
      expect(relaxed.length, 1);
      expect(relaxed.first.name, '某维修店');
      expect(relaxed.first.monthlyCents, 1500);
    });

    test('识别条件可收紧：默认认得出的不认了', () async {
      await seed(<LedgerEntry>[
        entry(
          id: 'v1',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 9, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 'v2',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 10, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 'v3',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 11, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
      ]);
      expect(LedgerFixed.detect(LedgerStore.instance, now: now).length, 1);
      expect(
        LedgerFixed.detect(LedgerStore.instance, now: now, rules: const FixedRules(minMonths: 4)),
        isEmpty,
        reason: '只连续 3 个月，要求 4 个月就不认',
      );
    });

    test('识别条件落盘、能恢复默认', () async {
      expect(FixedRules.fromStore(LedgerStore.instance).isDefault, isTrue);
      expect(FixedRules.fromStore(LedgerStore.instance).summary, '连续 3 月 · 波动 ≤10% · 每月 ≤2.5 笔');

      await LedgerStore.instance.setFixedRules(
        minMonths: 2,
        deviationPct: 60,
        perMonthTenth: 40,
        lookbackMonths: 12,
        maxStaleMonths: 4,
      );
      await LedgerStore.instance.load(force: true);
      expect(LedgerStore.instance.fixedMinMonths, 2);
      expect(LedgerStore.instance.fixedDeviationPct, 60);
      expect(LedgerStore.instance.fixedPerMonthTenth, 40);
      expect(LedgerStore.instance.fixedLookbackMonths, 12);
      expect(LedgerStore.instance.fixedMaxStaleMonths, 4);
      expect(FixedRules.fromStore(LedgerStore.instance).isDefault, isFalse);

      await LedgerStore.instance.resetFixedRules();
      expect(FixedRules.fromStore(LedgerStore.instance).isDefault, isTrue);
      expect(LedgerStore.instance.fixedPerMonthTenth, 25);
    });

    test('备份带上识别条件，恢复后一致', () async {
      await LedgerStore.instance.setFixedRules(minMonths: 5, deviationPct: 80);
      final String json = LedgerStore.instance.backupJson();
      await LedgerStore.instance.resetFixedRules();
      await LedgerStore.instance.restoreFromJson(json);
      expect(LedgerStore.instance.fixedMinMonths, 5);
      expect(LedgerStore.instance.fixedDeviationPct, 80);
    });
  });

  group('固定支出提醒日期', () {
    test('当月已过就排下月，9 点触发', () {
      final List<DateTime> d = LedgerFixed.nextReminderDates(day: 15, count: 3, now: now);
      expect(d.length, 3);
      expect(d[0], DateTime(2026, 11, 15, 9));
      expect(d[1], DateTime(2026, 12, 15, 9));
      expect(d[2], DateTime(2027, 1, 15, 9));
    });

    test('当月当天还没到点就排当月', () {
      final List<DateTime> d = LedgerFixed.nextReminderDates(day: 20, count: 2, now: now);
      expect(d[0], DateTime(2026, 11, 20, 9));
    });

    test('提醒日锁在 1–28，避开月末', () {
      final List<DateTime> d = LedgerFixed.nextReminderDates(day: 31, count: 2, now: now);
      expect(d[0], DateTime(2026, 11, 28, 9));
    });
  });

  group('备份提醒', () {
    test('有流水且从没备份过就要提醒，备份后 30 天内不再提醒', () async {
      expect(LedgerStore.instance.backupDue, isFalse, reason: '没有流水不用提醒');
      await seed(<LedgerEntry>[
        entry(id: 'b1', type: EntryType.expense, cents: 300, time: DateTime(2026, 11, 3, 8), note: '莲洁超市 · 面包'),
      ]);
      expect(LedgerStore.instance.backupDue, isTrue);
      expect(LedgerStore.instance.daysSinceBackup, isNull);

      await LedgerStore.instance.markBackedUp();
      expect(LedgerStore.instance.backupDue, isFalse);
      expect(LedgerStore.instance.daysSinceBackup, 0);
      expect(LedgerStore.instance.backupJson(), contains('"lastBackup"'));
    });

    test('超过 30 天又要提醒', () async {
      await seed(<LedgerEntry>[
        entry(id: 'b2', type: EntryType.expense, cents: 300, time: DateTime(2026, 11, 3, 8), note: '莲洁超市 · 面包'),
      ]);
      await LedgerStore.instance.markBackedUp(at: appNow().subtract(const Duration(days: 31)));
      expect(LedgerStore.instance.backupDue, isTrue);
    });
  });

  group('统计页新块', () {
    testWidgets('概览下方给同环比，真实消费给上一区间的数', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'p1', type: EntryType.expense, cents: 300, time: DateTime(2026, 10, 8, 8), note: '莲洁超市 · 面包'),
        entry(id: 'p2', type: EntryType.expense, cents: 600, time: DateTime(2026, 11, 8, 8), note: '莲洁超市 · 面包'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage(initialFrom: null, initialTo: null)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      final Text prev = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_stats_prev_overview')));
      expect(prev.data, contains('较 2026 年 10 月'));
      expect(prev.data, contains('支出 +100%'));
      final Text consumption = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_stats_prev_consumption')));
      expect(consumption.data, contains('+100%'));
      expect(consumption.data, contains('→'));
    });

    testWidgets('固定支出卡列出每月金额，设置面板能勾选商户', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(
          id: 't1',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 9, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 't2',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 10, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
        entry(
          id: 't3',
          type: EntryType.expense,
          cents: 2994,
          time: DateTime(2026, 11, 6, 8),
          categoryId: 'cat_telecom',
          note: '中国电信 · 话费',
        ),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage(initialFrom: null, initialTo: null)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_fixed_total')), 300);
      await tester.pumpAndSettle();
      final Text total = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_fixed_total')));
      expect(total.data, contains('每月约 ¥29.94'));
      expect(find.text('中国电信'), findsWidgets);
      final Text state = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_fixed_remind_state')));
      expect(state.data, contains('未开'));

      await tester.ensureVisible(find.byKey(const ValueKey<String>('ledger_fixed_open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_fixed_open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_fixed_remind_switch')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_candidates')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_test')), findsOneWidget);
    });

    testWidgets('设置面板能进识别条件，改条件立刻重算认出项', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'k1', type: EntryType.expense, cents: 1000, time: DateTime(2026, 9, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'k2', type: EntryType.expense, cents: 1500, time: DateTime(2026, 10, 6, 8), note: '某维修店 · 修车'),
        entry(id: 'k3', type: EntryType.expense, cents: 2000, time: DateTime(2026, 11, 6, 8), note: '某维修店 · 修车'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage(initialFrom: null, initialTo: null)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_fixed_open')), 300);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_fixed_open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rules_summary')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('ledger_fixed_rules')));
      await tester.pumpAndSettle();

      expect(find.text('固定支出的识别条件'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rule_months')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rule_deviation')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rule_permonth')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rule_lookback')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ledger_fixed_rule_stale')), findsOneWidget);
      Text result = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_fixed_rules_result')));
      expect(result.data, contains('0 项'), reason: '默认条件下波动 62.5% 不认');

      // 把「金额波动」滑到最右（100%），同一个商户应被认出来
      await tester.drag(
        find.descendant(
          of: find.byKey(const ValueKey<String>('ledger_fixed_rule_deviation')),
          matching: find.byType(Slider),
        ),
        const Offset(400, 0),
      );
      await tester.pumpAndSettle();
      result = tester.widget<Text>(find.byKey(const ValueKey<String>('ledger_fixed_rules_result')));
      expect(result.data, contains('1 项'));
      expect(result.data, contains('某维修店'));
      expect(LedgerStore.instance.fixedDeviationPct, greaterThan(10));
    });

    testWidgets('区间下的分类预算按「月预算 × 月数」给上限', (WidgetTester tester) async {
      final DateTime today = appNow();
      await seed(<LedgerEntry>[
        entry(
          id: 'c1',
          type: EntryType.expense,
          cents: 300,
          time: DateTime(today.year, today.month, 5, 8),
          note: '食堂收款 · 午饭',
        ),
      ]);
      await LedgerStore.instance.setBudgetTotal(100000);
      await LedgerStore.instance.setCategoryBudget('cat_food', 20000);

      await tester.pumpWidget(
        MaterialApp(
          home: LedgerPage(
            initialFrom: DateTime(today.year, today.month - 2, 1),
            initialTo: DateTime(today.year, today.month + 1, 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_span_cat_cat_food')), 300);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_span_cat_title')), findsOneWidget);
      expect(find.text('分类预算（月预算 × 3 个月）'), findsOneWidget);
      expect(find.text('3 / 600'), findsOneWidget, reason: '月预算 200 元 × 3 个月');
    });

    testWidgets('Top 商户下钻把别名商户的流水一起列出来', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'd1', type: EntryType.expense, cents: 300, time: DateTime(2026, 11, 3, 8), note: '莲洁超市 · 面包'),
        entry(id: 'd2', type: EntryType.expense, cents: 700, time: DateTime(2026, 11, 5, 8), note: '吉水县莲洁超市 · 米'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage(initialFrom: null, initialTo: null)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_stats')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('ledger_drill_merchant_0')), 300);
      await tester.pumpAndSettle();
      expect(find.text('莲洁超市'), findsWidgets, reason: 'Top 商户写规范名');
      await tester.tap(find.byKey(const ValueKey<String>('ledger_drill_merchant_0')));
      await tester.pumpAndSettle();

      final Finder list = find.byKey(const ValueKey<String>('ledger_drill_list'));
      expect(find.descendant(of: list, matching: find.text('面包')), findsOneWidget);
      expect(
        find.descendant(of: list, matching: find.text('米')),
        findsOneWidget,
        reason: '吉水县莲洁超市那笔也一起列出来',
      );
      expect(find.textContaining('2 笔 · 合计 ¥10.00'), findsOneWidget);
    });

    testWidgets('该备份时主页顶部给提示条，点「稍后」收起', (WidgetTester tester) async {
      await seed(<LedgerEntry>[
        entry(id: 'h1', type: EntryType.expense, cents: 300, time: appNow(), note: '莲洁超市 · 面包'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage(initialFrom: null, initialTo: null)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_backup_hint')), findsOneWidget);
      expect(find.textContaining('还没导出过备份'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('ledger_backup_later')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_backup_hint')), findsNothing);
    });
  });
}
