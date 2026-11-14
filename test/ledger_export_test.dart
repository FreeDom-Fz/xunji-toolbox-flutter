import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/ledger/data/ledger_export.dart';
import 'package:studyapp/ledger/data/ledger_store.dart';
import 'package:studyapp/ledger/models/ledger_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CSV 带 BOM、金额是纯数字、特殊字符被转义', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final LedgerStore store = LedgerStore.instance;
    await store.load(force: true);

    final LedgerEntry e = await store.addEntry(
      type: EntryType.expense,
      amountCents: 1230,
      accountId: 'acc_cash',
      categoryId: 'cat_food',
      note: '面馆,加"蛋"',
      tags: <String>['已报销'],
      time: DateTime(2026, 11, 12, 9, 5),
    );
    await store.addEntry(
      type: EntryType.transfer,
      amountCents: 5000,
      accountId: 'acc_cash',
      toAccountId: 'acc_wechat',
      time: DateTime(2026, 11, 12, 10, 0),
    );

    final String csv = LedgerExport.buildCsv(store.entries, store);
    expect(csv.startsWith('\uFEFF'), true, reason: 'Excel 双击不乱码靠 BOM');
    final List<String> lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
    expect(lines.length, 3);
    expect(lines.first, contains('"日期"'));
    expect(lines.first, contains('"金额"'));
    // 多账本后多一列「账本」，行里写账本名
    expect(lines.first, contains('"账本"'));
    expect(lines[2], contains('"日常"'));
    // 备注里的逗号与引号都被包起来并转义
    expect(lines[2], contains('"面馆,加""蛋"""'));
    expect(lines[2], contains('"12.30"'));
    expect(lines[2], contains('"餐饮"'));
    // 转账的分类写「转账」，账户写「A → B」，金额仍是纯数字
    expect(lines[1], contains('"转账"'));
    expect(lines[1], contains('"现金 → 微信"'));
    expect(lines[1], contains('"50.00"'));
    expect(e.amountCents, 1230);
    expect(LedgerExport.amountText(5), '0.05');
    expect(LedgerExport.amountText(100000), '1000.00');
  });
}
