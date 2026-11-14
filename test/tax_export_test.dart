import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/tax/data/tax_export.dart';
import 'package:studyapp/tax/data/tax_store.dart';

void main() {
  TaxRecord sample() => TaxRecord(
    id: 'r1',
    calcId: 'breakeven',
    calcName: '盈亏平衡',
    values: <String, double>{'fixed': 10000, 'price': 50, 'variable': 30},
    headline: '保本销量',
    headlineText: '500',
    summary: '',
    createdAt: DateTime(2026, 11, 12, 11, 38),
    ledger: '默认账本',
    note: '测试备注',
  );

  test('CSV 带 BOM、表头齐全、参数与结果都落成行', () {
    final String csv = TaxExport.buildCsv(<TaxRecord>[sample()]);

    expect(csv.startsWith('\uFEFF"时间","计算器","账本","备注","类型","项目","数值"'), isTrue);
    // 参数行
    expect(csv.contains('"参数","固定成本合计","10,000.00"'), isTrue);
    expect(csv.contains('"参数","单位售价（不含税）","50.00"'), isTrue);
    // 结果行（重算后给出）
    expect(csv.contains('"结果","保本销量","500"'), isTrue);
    expect(csv.contains('"结果","保本营收","¥25,000.00"'), isTrue);
    // 备注与账本透传
    expect(csv.contains('"测试备注"'), isTrue);
    expect(csv.contains('"默认账本"'), isTrue);
  });

  test('CSV 里引号会被转义，不会切坏列', () {
    final TaxRecord r = sample();
    final TaxRecord q = TaxRecord(
      id: r.id,
      calcId: r.calcId,
      calcName: r.calcName,
      values: r.values,
      headline: r.headline,
      headlineText: r.headlineText,
      summary: r.summary,
      createdAt: r.createdAt,
      ledger: '门店"A"',
      note: '说"好"',
    );
    final String csv = TaxExport.buildCsv(<TaxRecord>[q]);
    expect(csv.contains('"门店""A"""'), isTrue);
    expect(csv.contains('"说""好"""'), isTrue);
  });

  test('纯文本含标题、免责、明细与算式', () {
    final String text = TaxExport.buildText(<TaxRecord>[sample()]);

    expect(text.contains('寻烬工具箱 · 税务与利润计算明细'), isTrue);
    expect(text.contains('共 1 条记录'), isTrue);
    expect(text.contains('仅供参考，不构成专业财税建议'), isTrue);
    expect(text.contains('1. 盈亏平衡'), isTrue);
    expect(text.contains('备注：测试备注'), isTrue);
    expect(text.contains('保本销量：500'), isTrue);
    expect(text.contains('算式'), isTrue);
  });

  test('未知计算器 id 不会抛异常', () {
    final TaxRecord r = sample();
    final TaxRecord bad = TaxRecord(
      id: 'x',
      calcId: 'no_such_calc',
      calcName: '坏记录',
      values: r.values,
      headline: '结果',
      headlineText: '¥0.00',
      summary: '',
      createdAt: r.createdAt,
    );
    expect(() => TaxExport.buildCsv(<TaxRecord>[bad]), returnsNormally);
    expect(() => TaxExport.buildText(<TaxRecord>[bad]), returnsNormally);
  });
}
