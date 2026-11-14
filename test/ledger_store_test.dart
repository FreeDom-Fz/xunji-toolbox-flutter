import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';

Future<void> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await LedgerStore.instance.load(force: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(freshStore);

  group('默认账本', () {
    test('默认分类与账户齐备', () {
      final LedgerStore s = LedgerStore.instance;
      expect(s.categoriesOf(EntryType.expense).length, 12);
      expect(s.categoriesOf(EntryType.income).length, 6);
      expect(s.sortedAccounts.length, 4);
      expect(s.entries, isEmpty);
      expect(s.lockEnabled, false);
    });

    test('首次写入后能重新读回', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 1234, accountId: 'acc_cash', categoryId: 'cat_food');
      await s.load(force: true);
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 1234);
      expect(s.entries.first.categoryId, 'cat_food');
    });
  });

  group('流水与余额', () {
    test('账户余额 = 期初 + 收入 - 支出', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.updateAccount(
        LedgerAccount(id: 'acc_cash', name: '现金', iconKey: 'wallet', initialCents: 100000, order: 0),
      );
      await s.addEntry(type: EntryType.income, amountCents: 50000, accountId: 'acc_cash', categoryId: 'cat_salary');
      await s.addEntry(type: EntryType.expense, amountCents: 2345, accountId: 'acc_cash', categoryId: 'cat_food');
      expect(s.balanceOf('acc_cash'), 100000 + 50000 - 2345);
    });

    test('转账不重复计入收支，只挪余额', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.transfer, amountCents: 5000, accountId: 'acc_cash', toAccountId: 'acc_wechat');
      expect(s.balanceOf('acc_cash'), -5000);
      expect(s.balanceOf('acc_wechat'), 5000);
      final DateTime now = DateTime(2026, 11, 12);
      final (int income, int expense) = s.totalsIn(L.monthStart(now), L.monthEnd(now).add(const Duration(seconds: 1)));
      expect(income, 0);
      expect(expense, 0);
    });

    test('区间合计只算本月、转账不计', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 3000,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        time: DateTime(2026, 11, 3, 12),
      );
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 2000,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        time: DateTime(2026, 10, 3, 12),
      );
      await s.addEntry(
        type: EntryType.income,
        amountCents: 9000,
        accountId: 'acc_cash',
        categoryId: 'cat_salary',
        time: DateTime(2026, 11, 5, 12),
      );
      final DateTime start = DateTime(2026, 11, 1);
      final DateTime stop = DateTime(2026, 12, 1);
      final (int income, int expense) = s.totalsIn(start, stop);
      expect(income, 9000);
      expect(expense, 3000);
      final Map<String, int> byCat = s.categoryTotals(EntryType.expense, start, stop);
      expect(byCat['cat_food'], 3000);
    });

    test('关键词能搜到备注、标签、分类名、账户名', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 3000,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        note: '楼下面馆',
        tags: <String>['已报销'],
      );
      expect(s.query(keyword: '面馆').length, 1);
      expect(s.query(keyword: '报销').length, 1);
      expect(s.query(keyword: '餐饮').length, 1);
      expect(s.query(keyword: '现金').length, 1);
      expect(s.query(keyword: '不存在').length, 0);
      expect(s.query(type: EntryType.income).length, 0);
    });

    test('批量改分类与批量删除', () async {
      final LedgerStore s = LedgerStore.instance;
      final LedgerEntry a = await s.addEntry(
        type: EntryType.expense,
        amountCents: 100,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
      );
      final LedgerEntry b = await s.addEntry(
        type: EntryType.expense,
        amountCents: 200,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
      );
      await s.batchUpdate(<String>[a.id, b.id], categoryId: 'cat_shop');
      expect(s.categoryById('cat_shop')!.id, 'cat_shop');
      expect(s.query(categoryId: 'cat_shop').length, 2);
      await s.deleteEntries(<String>[a.id]);
      expect(s.entries.length, 1);
    });
  });

  group('分类与账户', () {
    test('删除分类后流水改挂同类「其他」', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 700, accountId: 'acc_cash', categoryId: 'cat_food');
      await s.deleteCategory('cat_food');
      expect(s.categoriesOf(EntryType.expense).any((LedgerCategory c) => c.id == 'cat_food'), false);
      expect(s.entries.first.categoryId, 'cat_other_ex');
    });

    test('有流水的账户不允许删除', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 500, accountId: 'acc_cash');
      expect(await s.deleteAccount('acc_cash'), false);
      expect(s.accountById('acc_cash'), isNotNull);
      expect(await s.deleteAccount('acc_wechat'), true);
      expect(s.accountById('acc_wechat'), null);
    });

    test('分类排序落库后顺序稳定', () async {
      final LedgerStore s = LedgerStore.instance;
      final List<String> ids = s.categoriesOf(EntryType.expense).map((LedgerCategory c) => c.id).toList();
      await s.setCategoryOrder(ids.reversed.toList());
      expect(s.categoriesOf(EntryType.expense).first.id, ids.last);
      await s.load(force: true);
      expect(s.categoriesOf(EntryType.expense).first.id, ids.last);
    });
  });

  group('预算', () {
    test('总预算与分类预算能存能读', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.setBudgetTotal(300000);
      await s.setCategoryBudget('cat_food', 80000);
      expect(s.budget.totalCents, 300000);
      expect(s.budget.byCategory['cat_food'], 80000);
      await s.load(force: true);
      expect(s.budget.totalCents, 300000);
      expect(s.budget.byCategory['cat_food'], 80000);
    });
  });

  group('周期记账', () {
    test('每月房租补齐到当月，同一天不重复生成', () async {
      final LedgerStore s = LedgerStore.instance;
      final RecurringRule rule = RecurringRule(
        id: 'r1',
        type: EntryType.expense,
        amountCents: 200000,
        categoryId: 'cat_rent',
        accountId: 'acc_bank',
        freq: RecurringFreq.monthly,
        startDate: DateTime(2026, 9, 5),
      );
      await s.addRule(rule);
      final int created = await s.materializeRecurring(now: DateTime(2026, 11, 12));
      expect(created, 3); // 9/5、10/5、11/5
      expect(s.entries.where((LedgerEntry e) => e.recurringId == 'r1').length, 3);
      final int again = await s.materializeRecurring(now: DateTime(2026, 11, 12));
      expect(again, 0);
      final int next = await s.materializeRecurring(now: DateTime(2026, 12, 12));
      expect(next, 1);
    });

    test('日期超过当月天数时落到月末', () async {
      final LedgerStore s = LedgerStore.instance;
      final RecurringRule rule = RecurringRule(
        id: 'r2',
        type: EntryType.expense,
        amountCents: 3000,
        categoryId: 'cat_other_ex',
        accountId: 'acc_cash',
        freq: RecurringFreq.monthly,
        startDate: DateTime(2026, 1, 31),
      );
      final List<DateTime> due = s.dueDates(rule, DateTime(2026, 3, 31));
      expect(due.length, 3);
      expect(due[1].month, 2);
      expect(due[1].day, 28);
      expect(due[2].month, 3);
      expect(due[2].day, 31);
    });

    test('每日规则的生成数量受 400 上限约束', () async {
      final LedgerStore s = LedgerStore.instance;
      final RecurringRule rule = RecurringRule(
        id: 'r3',
        type: EntryType.expense,
        amountCents: 100,
        categoryId: 'cat_food',
        accountId: 'acc_cash',
        freq: RecurringFreq.daily,
        startDate: DateTime(2025, 1, 1),
      );
      expect(s.dueDates(rule, DateTime(2026, 11, 12)).length, 400);
    });
  });

  group('多账本', () {
    test('新建账本后流水、账户、预算互相独立', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 1200, accountId: 'acc_cash', categoryId: 'cat_food');
      final LedgerBook book = await s.addBook('店里');
      expect(s.activeBookId, book.id);
      expect(s.entries, isEmpty, reason: '新账本不该看到日常的流水');
      expect(s.sortedAccounts.length, 4, reason: '新账本自带一份账户');
      expect(s.sortedAccounts.first.id, isNot('acc_cash'), reason: '账户按账本私有，id 不共用');
      expect(s.budget.totalCents, 0);

      await s.addEntry(
        type: EntryType.expense,
        amountCents: 800,
        accountId: s.sortedAccounts.first.id,
        categoryId: 'cat_food',
      );
      expect(s.entries.length, 1);
      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 1200);
      expect(s.sortedAccounts.first.id, 'acc_cash');
      expect(s.books.length, 2);

      await s.load(force: true);
      expect(s.books.length, 2);
      expect(s.bookNameOf(book.id), '店里');
    });

    test('旧版单账本数据自动迁入「日常」', () async {
      final String legacy = jsonEncode(<String, dynamic>{
        'v': 1,
        'entries': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'e1',
            'type': 'expense',
            'amount': 3500,
            'cat': 'cat_food',
            'acc': 'acc_cash',
            't': DateTime(2026, 11, 1, 12).toIso8601String(),
          },
        ],
        'cats': <dynamic>[],
        'accs': <dynamic>[],
        'budget': <String, dynamic>{
          'total': 200000,
          'cats': <String, int>{'cat_food': 30000},
        },
        'rules': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'r1',
            'type': 'expense',
            'amount': 200000,
            'cat': 'cat_rent',
            'acc': 'acc_bank',
            'freq': 'monthly',
            'start': DateTime(2026, 9, 5).toIso8601String(),
          },
        ],
        'lock': false,
        'lastAcc': 'acc_cash',
      });
      SharedPreferences.setMockInitialValues(<String, Object>{LedgerStore.storageKey: legacy});
      final LedgerStore s = LedgerStore.instance;
      await s.load(force: true);

      expect(s.books.length, 1);
      expect(s.books.first.id, LedgerStore.defaultBookId);
      expect(s.books.first.name, LedgerStore.defaultBookName);
      expect(s.activeBookId, LedgerStore.defaultBookId);
      expect(s.entries.length, 1);
      expect(s.entries.first.bookId, LedgerStore.defaultBookId);
      expect(s.budget.totalCents, 200000);
      expect(s.budget.byCategory['cat_food'], 30000);
      expect(s.recurring.length, 1);
      expect(s.accounts.every((LedgerAccount a) => a.bookId == LedgerStore.defaultBookId), true);
      // 迁移后再写一次，落盘的是 v2
      await s.setBudgetTotal(180000);
      final Map<String, dynamic> saved = jsonDecode(
        (await SharedPreferences.getInstance()).getString(LedgerStore.storageKey)!,
      ) as Map<String, dynamic>;
      expect(saved['v'], 2);
      expect((saved['books'] as List<dynamic>).length, 1);
    });

    test('分类「本账本不用」只影响一个账本', () async {
      final LedgerStore s = LedgerStore.instance;
      expect(s.categoriesOf(EntryType.expense).length, 12);
      await s.setCategoryVisibleInBook('cat_food', s.activeBookId, false);
      expect(s.categoriesOf(EntryType.expense).length, 11);

      final LedgerBook book = await s.addBook('店里');
      expect(s.activeBookId, book.id);
      expect(s.categoriesOf(EntryType.expense).length, 12, reason: '新账本仍能用餐饮');
      await s.setCategoryVisibleInBook('cat_food', book.id, false);
      expect(s.categoriesOf(EntryType.expense).length, 11);

      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(s.categoriesOf(EntryType.expense).length, 11);
      await s.load(force: true);
      expect(s.categoriesOf(EntryType.expense).length, 11, reason: '标记要落库');
      await s.setCategoryVisibleInBook('cat_food', LedgerStore.defaultBookId, true);
      expect(s.categoriesOf(EntryType.expense).length, 12);
    });

    test('统计默认当前账本，全部账本汇总可选', () async {
      final LedgerStore s = LedgerStore.instance;
      final DateTime from = DateTime(2026, 11, 1);
      final DateTime to = DateTime(2026, 12, 1);
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 1000,
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        time: DateTime(2026, 11, 5, 12),
      );
      final LedgerBook book = await s.addBook('店里');
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 2000,
        accountId: s.sortedAccounts.first.id,
        categoryId: 'cat_food',
        time: DateTime(2026, 11, 6, 12),
      );
      final (int i1, int e1) = s.totalsIn(from, to, allBooks: true);
      expect(e1, 3000);
      expect(i1, 0);
      await s.setActiveBook(LedgerStore.defaultBookId);
      final (int i2, int e2) = s.totalsIn(from, to);
      expect(e2, 1000);
      expect(i2, 0);
      expect(s.categoryTotals(EntryType.expense, from, to)['cat_food'], 1000);
      expect(s.categoryTotals(EntryType.expense, from, to, allBooks: true)['cat_food'], 3000);
      expect(book.name, '店里');
    });

    test('清空流水只清当前账本', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 100, accountId: 'acc_cash', categoryId: 'cat_food');
      final LedgerBook book = await s.addBook('店里');
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 200,
        accountId: s.sortedAccounts.first.id,
        categoryId: 'cat_food',
      );
      await s.clearEntries();
      expect(s.entries, isEmpty);
      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 100);
      expect(s.totalEntryCount, 1);
      expect(s.bookNameOf(book.id), '店里');
    });

    test('备份 v2 带账本，恢复后各账本数据都在', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 500, accountId: 'acc_cash', categoryId: 'cat_food');
      await s.addBook('装修');
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 900,
        accountId: s.sortedAccounts.first.id,
        categoryId: 'cat_daily',
      );
      await s.setBudgetTotal(500000);
      final String backup = s.backupJson();
      final Map<String, dynamic> j = jsonDecode(backup) as Map<String, dynamic>;
      expect(j['version'], 2);
      expect((j['books'] as List<dynamic>).length, 2);

      await s.clearEntries();
      final String msg = await s.restoreFromJson(backup);
      expect(msg, contains('2 个账本'));
      expect(s.totalEntryCount, 2);
      expect(s.books.length, 2);
      expect(s.activeBookId, isNot(LedgerStore.defaultBookId));
      expect(s.budget.totalCents, 500000, reason: '恢复到「装修」自己的预算');
      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(s.budget.totalCents, 0);
      expect(s.entries.length, 1);
    });

    test('v1 旧备份导入后落到默认账本', () async {
      final LedgerStore s = LedgerStore.instance;
      final String legacy = jsonEncode(<String, dynamic>{
        'kind': 'ledger-backup',
        'version': 1,
        'entries': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'old1',
            'type': 'expense',
            'amount': 660,
            'cat': 'cat_food',
            'acc': 'acc_cash',
            't': DateTime(2026, 10, 1, 9).toIso8601String(),
          },
        ],
        'cats': <dynamic>[],
        'accs': <dynamic>[],
        'budget': <String, dynamic>{'total': 100000, 'cats': <String, int>{}},
        'rules': <dynamic>[],
      });
      final String msg = await s.restoreFromJson(legacy);
      expect(msg, contains('恢复'));
      expect(s.books.length, 1);
      expect(s.activeBookId, LedgerStore.defaultBookId);
      expect(s.entries.length, 1);
      expect(s.entries.first.bookId, LedgerStore.defaultBookId);
      expect(s.categoriesOf(EntryType.expense).length, 12, reason: '空分类回默认');
      expect(s.sortedAccounts.length, 4, reason: '空账户回默认');
      expect(s.budget.totalCents, 100000);
    });

    test('删除账本连同流水、账户、预算、规则一起清掉', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 100, accountId: 'acc_cash', categoryId: 'cat_food');
      final LedgerBook book = await s.addBook('店里');
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 200,
        accountId: s.sortedAccounts.first.id,
        categoryId: 'cat_food',
      );
      await s.setBudgetTotal(300000);
      await s.addRule(
        RecurringRule(
          id: 'r_del',
          type: EntryType.expense,
          amountCents: 5000,
          categoryId: 'cat_food',
          accountId: s.sortedAccounts.first.id,
          freq: RecurringFreq.monthly,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      await s.setCategoryVisibleInBook('cat_fun', book.id, false);
      expect(s.bookStats(book.id).entries, 1);
      expect(s.bookStats(book.id).accounts, 4);
      expect(s.bookStats(book.id).rules, 1);

      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(await s.deleteBook(book.id), true);
      expect(s.books.length, 1);
      expect(s.bookStats(book.id).entries, 0);
      expect(s.bookStats(book.id).accounts, 0);
      expect(s.bookStats(book.id).rules, 0);
      expect(s.totalEntryCount, 1, reason: '只删这本的流水');
      expect(s.allRecurring, isEmpty);
      expect(s.budgetOf(book.id).totalCents, 0);
      expect(s.categoryVisibleIn(book.id, s.categoryById('cat_fun')!), true, reason: '删账本时清掉分类里对它的引用');
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 100);

      await s.load(force: true);
      expect(s.books.length, 1);
      expect(s.totalEntryCount, 1);
    });

    test('当前账本不能删，删完也不影响其他账本', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 700, accountId: 'acc_cash', categoryId: 'cat_food');
      expect(await s.deleteBook(LedgerStore.defaultBookId), false, reason: '当前账本不删');
      expect(s.books.length, 1);
      expect(s.entries.length, 1);

      final LedgerBook book = await s.addBook('旅行');
      await s.setActiveBook(book.id);
      expect(await s.deleteBook(book.id), false, reason: '当前账本不删（新账本刚切过去）');
      await s.setActiveBook(LedgerStore.defaultBookId);
      expect(await s.deleteBook(book.id), true);
      expect(s.books.length, 1);
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 700);
      expect(await s.deleteBook(LedgerStore.defaultBookId), false, reason: '最后一本不能删');
    });
  });

  group('备份与恢复', () {
    test('导出再导入后数据一致', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(
        type: EntryType.expense,
        amountCents: 4567,
        accountId: 'acc_wechat',
        categoryId: 'cat_food',
        note: '备份测试',
        tags: <String>['标签A'],
        time: DateTime(2026, 11, 12, 20, 30),
      );
      await s.setBudgetTotal(123400);
      final String backup = s.backupJson();
      final Map<String, dynamic> j = jsonDecode(backup) as Map<String, dynamic>;
      expect(j['kind'], 'ledger-backup');

      await s.clearEntries();
      expect(s.entries, isEmpty);
      final String msg = await s.restoreFromJson(backup);
      expect(msg, contains('恢复'));
      expect(s.entries.length, 1);
      expect(s.entries.first.amountCents, 4567);
      expect(s.entries.first.tags, <String>['标签A']);
      expect(s.budget.totalCents, 123400);
    });

    test('不是备份文件时抛错且不动现有数据', () async {
      final LedgerStore s = LedgerStore.instance;
      await s.addEntry(type: EntryType.expense, amountCents: 100, accountId: 'acc_cash');
      expect(() => s.restoreFromJson('{"foo":1}'), throwsA(isA<FormatException>()));
      expect(s.entries.length, 1);
    });
  });
}
