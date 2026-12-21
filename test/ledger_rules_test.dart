import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/bill_import.dart';
import 'package:studyapp/ledger/data/bill_models.dart';
import 'package:studyapp/ledger/data/ledger_breakdown.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';
import 'package:studyapp/ledger/pages/ledger_page.dart';
import 'package:studyapp/ledger/pages/ledger_settings_page.dart';
import 'package:studyapp/util/app_clock.dart';

LedgerEntry e({
  required String id,
  EntryType type = EntryType.expense,
  int cents = 1000,
  String categoryId = 'cat_other_ex',
  String note = '',
}) {
  return LedgerEntry(
    id: id,
    bookId: LedgerStore.defaultBookId,
    type: type,
    amountCents: cents,
    categoryId: categoryId,
    accountId: 'acc_cash',
    time: DateTime(2026, 11, 10, 12),
    note: note,
  );
}

BillRow row(String peer, {int cents = 1200}) {
  return BillRow(
    time: DateTime(2026, 11, 8, 12, 30),
    tradeType: '商户消费',
    peer: peer,
    goods: '',
    direction: BillDirection.expense,
    amountCents: cents,
    payMethod: '零钱',
    status: '支付成功',
    tradeNo: 't_$peer',
    merchantNo: 'm_$peer',
    remark: '',
    rowIndex: 1,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 把「现在」钉在夹具所在的那一天：区间默认值、近 N 个月起止、「较 X 月」同环比、
  // 记账页只列当月、记录页的本周/本月，全从 appNow() 取。不钉死就会随真实日期漂移，
  // 跑测试那天一过夹具月份，断言集体失配，和被改的代码没关系。
  debugNowOverride = () => DateTime(2026, 11, 20, 10);
  tearDownAll(() => debugNowOverride = null);  final LedgerStore store = LedgerStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await store.load(force: true);
  });

  group('分类规则记忆', () {
    test('改一笔分类就记住这家商户，商户名按归一存', () async {
      await store.addEntries(<LedgerEntry>[e(id: 'a1', note: '吉水县莲洁超市 · 面包')]);
      final List<String> learned = await store.learnCategoryRules(<LedgerEntry>[
        e(id: 'x', note: '吉水县莲洁超市 · 面包'),
      ], 'cat_food');
      expect(learned, <String>['莲洁超市']);
      expect(store.categoryRules['莲洁超市'], 'cat_food');
    });

    test('记住了「莲洁超市」，带行政区前缀的写法也命中', () async {
      await store.setCategoryRule('莲洁超市', 'cat_food');
      expect(store.ruleCategoryFor(LedgerBreakdown.normalizeMerchant('吉水县莲洁超市')), 'cat_food');
      expect(store.ruleCategoryFor(LedgerBreakdown.normalizeMerchant('莲洁超市')), 'cat_food');
      expect(store.ruleCategoryFor('完全不认识的店'), isNull);
    });

    test('只学支出，收入与空商户不记', () async {
      final List<String> learned = await store.learnCategoryRules(<LedgerEntry>[
        e(id: 'i1', type: EntryType.income, note: '某公司 · 工资', categoryId: 'cat_salary'),
        e(id: 'e1', note: ''),
      ], 'cat_food');
      expect(learned, isEmpty);
      expect(store.categoryRules, isEmpty);
    });

    test('规则指向的分类被删掉后不再命中', () async {
      await store.setCategoryRule('某某店', 'cat_food');
      final LedgerCategory food = store.categoryById('cat_food')!;
      await store.deleteCategory(food.id);
      expect(store.ruleCategoryFor('某某店'), isNull);
    });

    test('规则落盘：重新 load 后还在', () async {
      await store.setCategoryRule('莲洁超市', 'cat_food');
      await store.setCategoryRule('中国电信', 'cat_phone');
      await store.load(force: true);
      expect(store.ruleCategoryFor('莲洁超市'), 'cat_food');
      expect(store.ruleCategoryFor('中国电信'), 'cat_phone');
      expect(store.categoryRules.length, 2);
    });

    test('备份带上规则，清空后能恢复', () async {
      await store.setCategoryRule('莲洁超市', 'cat_food');
      final String back = store.backupJson();
      await store.clearCategoryRules();
      expect(store.categoryRules, isEmpty);
      await store.restoreFromJson(back);
      expect(store.ruleCategoryFor('莲洁超市'), 'cat_food');
    });
  });

  group('按规则重分历史流水', () {
    test('统计出会被改的笔数，执行后分类真的变了', () async {
      await store.addEntries(<LedgerEntry>[
        e(id: 'h1', note: '吉水县莲洁超市 · 米'),
        e(id: 'h2', note: '莲洁超市 · 油'),
        e(id: 'h3', note: '别的店 · 杂物'),
      ]);
      await store.setCategoryRule('莲洁超市', 'cat_food');
      expect(store.countRuleableEntries(), 2);
      final int changed = await store.applyCategoryRulesToEntries();
      expect(changed, 2);
      for (final LedgerEntry x in store.entries) {
        if (x.note.contains('莲洁超市')) expect(x.categoryId, 'cat_food');
        if (x.note.contains('别的店')) expect(x.categoryId, 'cat_other_ex');
      }
      expect(store.countRuleableEntries(), 0, reason: '改完就一致了');
    });
  });

  group('导入时优先用规则', () {
    test('记住「中国电信 → 娱乐」后，导入不再按关键词分到通讯', () async {
      await store.setCategoryRule('中国电信', 'cat_fun');
      final BillPlan plan = BillImporter.plan(BillDoc(rows: <BillRow>[row('中国电信'), row('莲洁超市')]), store);
      final BillDraft tel = plan.drafts.firstWhere((BillDraft d) => d.row.peer == '中国电信');
      final BillDraft shop = plan.drafts.firstWhere((BillDraft d) => d.row.peer == '莲洁超市');
      expect(tel.categoryId, 'cat_fun', reason: '规则优先于关键词');
      expect(tel.byRule, isTrue);
      expect(shop.categoryId, 'cat_daily', reason: '没记过就还走关键词');
      expect(shop.byRule, isFalse);
      expect(plan.ruledCount, 1);
    });
  });

  group('界面', () {
    testWidgets('明细里点「改分类」后记住商户', (WidgetTester tester) async {
      await store.addEntries(<LedgerEntry>[e(id: 'w1', note: '吉水县莲洁超市 · 面包')]);
      await tester.pumpWidget(const MaterialApp(home: LedgerPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_row_w1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('ledger_entry_change_category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_pick_category')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('ledger_pick_cat_cat_food')));
      await tester.pumpAndSettle();
      expect(store.categoryRules['莲洁超市'], 'cat_food');
      final LedgerEntry after = store.entries.firstWhere((LedgerEntry x) => x.id == 'w1');
      expect(after.categoryId, 'cat_food');
    });

    testWidgets('设置页有规则入口，面板里能删掉一条', (WidgetTester tester) async {
      await store.setCategoryRule('莲洁超市', 'cat_food');
      await tester.pumpWidget(const MaterialApp(home: LedgerSettingsPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('分类规则记忆'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('ledger_category_rules_sheet')), findsOneWidget);
      expect(find.text('莲洁超市'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('ledger_category_rule_莲洁超市')));
      await tester.pumpAndSettle();
      expect(store.categoryRules, isEmpty);
    });
  });
}
