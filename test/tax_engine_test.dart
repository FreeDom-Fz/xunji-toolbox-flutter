import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/tax/engine/tax_engine.dart';
import 'package:studyapp/tax/models/tax_models.dart';

CalcInput input(Map<String, double> v) => CalcInput(v);

void main() {
  group('增值税', () {
    test('小规模未超起征点，普票全免', () {
      final VatOutcome r = vatSmallScale(salesInTax: 10100, specialInvoiceInTax: 0, levyRate: 0.01, monthly: true);
      expect(r.salesExTax, closeTo(10000, 0.01));
      expect(r.payable, 0);
      expect(r.exempt, isTrue);
    });

    test('小规模超出起征点，全额按 1% 计税', () {
      final VatOutcome r = vatSmallScale(salesInTax: 202000, specialInvoiceInTax: 0, levyRate: 0.01, monthly: true);
      expect(r.salesExTax, closeTo(200000, 0.01));
      expect(r.payable, closeTo(2000, 0.01));
      expect(r.exempt, isFalse);
    });

    test('起征点内开专票的部分不免税', () {
      final VatOutcome r = vatSmallScale(salesInTax: 101000, specialInvoiceInTax: 10100, levyRate: 0.01, monthly: true);
      // 不含税 10 万，刚好等于起征点，专票部分 1 万不含税 → 100 元
      expect(r.salesExTax, closeTo(100000, 0.01));
      expect(r.payable, closeTo(100, 0.01));
      expect(r.exempt, isFalse);
      expect(r.exemptSales, closeTo(90000, 0.01));
    });

    test('一般纳税人销项 - 进项；进项大于销项时留抵', () {
      final VatOutcome r = vatGeneral(salesInTax: 1130000, outputRate: 0.13, purchaseInTax: 565000, inputRate: 0.13);
      expect(r.salesExTax, closeTo(1000000, 0.01));
      expect(r.outputTax, closeTo(130000, 0.01));
      expect(r.inputTax, closeTo(65000, 0.01));
      expect(r.payable, closeTo(65000, 0.01));

      final VatOutcome carry = vatGeneral(salesInTax: 113000, outputRate: 0.13, purchaseInTax: 226000, inputRate: 0.13);
      expect(carry.payable, 0);
      expect(carry.creditCarry, closeTo(13000, 0.01));
    });
  });

  group('附加税费', () {
    test('市区 7% + 3% + 2%，减半', () {
      final SurtaxOutcome r = surtaxOf(vat: 65000, consumptionTax: 0, cityRate: 0.07, half: true);
      expect(r.total, closeTo(65000 * 0.12 * 0.5, 0.01));
      expect(r.cityTax, closeTo(65000 * 0.07 * 0.5, 0.01));
    });

    test('增值税为 0 时附加为 0', () {
      final SurtaxOutcome r = surtaxOf(vat: 0, consumptionTax: 0, cityRate: 0.07, half: false);
      expect(r.total, 0);
    });
  });

  group('企业所得税', () {
    test('小微 300 万以内实际 5%', () {
      final CalcResult r = computeCit(input({'revenue': 3000000, 'cost': 1000000, 'type': 0}));
      expect(r.headlineValue, closeTo(100000, 0.01));
    });

    test('超过 300 万全额 25%', () {
      final CalcResult r = computeCit(input({'revenue': 5000000, 'cost': 1000000, 'type': 0}));
      expect(r.headlineValue, closeTo(1000000, 0.01));
      expect(r.warning, isNotNull);
    });

    test('纳税调整与弥补亏损', () {
      final CalcResult r = computeCit(
        input({'revenue': 1000000, 'cost': 900000, 'adjust': 50000, 'carry': 30000, 'type': 1}),
      );
      // 应纳税所得额 = 10 万 + 5 万 - 3 万 = 12 万 → 25% = 3 万
      expect(r.headlineValue, closeTo(30000, 0.01));
    });
  });

  group('经营所得', () {
    test('减除业主 6 万后按 35% 档', () {
      final CalcResult r = computeBusinessIncome(input({'revenue': 1060000, 'ownerDeduction': 1}));
      // 应纳税所得额 100 万 → 100 万 × 35% - 65500 = 284500
      expect(r.headlineValue, closeTo(284500, 0.01));
    });

    test('不足 9 万按 10% 档', () {
      final CalcResult r = computeBusinessIncome(input({'revenue': 80000, 'ownerDeduction': 0}));
      // 8 万 × 10% - 1500 = 6500
      expect(r.headlineValue, closeTo(6500, 0.01));
    });
  });

  group('工资个税', () {
    test('工资 + 年终奖自动选较优方式', () {
      final CalcResult r = computeSalary(input({'wage': 240000, 'insurance': 30000, 'bonus': 36000}));
      // 综合所得应纳税所得额 150000 → 150000×20%-16920 = 13080
      // 年终奖 36000：月均 3000 → 3% → 1080；单独合计 14160
      // 合并 186000 → 186000×20%-16920 = 20280 → 取 14160
      expect(r.headlineValue, closeTo(14160, 0.01));
    });

    test('专项附加扣除按月换算为全年', () {
      final CalcResult r = computeSalary(input({'wage': 200000, 'childMonthly': 2000, 'elderlyMonthly': 3000}));
      // 扣除 = 60000 + 0 + (2000+3000)*12 = 120000 → 应纳税所得 80000
      // 80000×10%-2520 = 5480
      expect(r.headlineValue, closeTo(5480, 0.01));
    });
  });

  group('工资个税（按月累计预扣）', () {
    test('首月：1 万工资只扣 5,000 后按 3% → 150', () {
      final CalcResult r = computeSalaryMonthly(input({'wage': 10000}));
      expect(r.headlineValue, closeTo(150, 0.01));
      expect(r.lines.firstWhere((CalcLine l) => l.label == '本月到手（工资 - 三险一金 - 个税）').value, closeTo(9850, 0.01));
    });

    test('第二个月：累计所得 30,000，已预缴 600 → 本月 300，到手 9,700', () {
      final CalcResult r = computeSalaryMonthly(input({'wage': 10000, 'priorTaxable': 25000, 'priorTax': 600}));
      // 本月应税 5,000 → 累计 30,000 → 3% = 900；本月 = 900 - 600 = 300
      expect(r.headlineValue, closeTo(300, 0.01));
      expect(r.summary.contains('到手'), isTrue);
    });

    test('累计跨档：累计 150,000 时税额按 20% 速算，且补扣前面少缴的部分', () {
      final CalcResult r = computeSalaryMonthly(input({'wage': 20000, 'priorTaxable': 135000, 'priorTax': 8000}));
      // 本月应税 15000 → 累计 150000 → 150000×20%-16920 = 13080；本月 13080-8000 = 5080
      expect(r.headlineValue, closeTo(5080, 0.01));
    });

    test('三险一金与专项附加按月扣除：1.5 万工资扣 2,000 社保 + 3,000 赡养 → 应扣 150', () {
      final CalcResult r = computeSalaryMonthly(input({'wage': 15000, 'insurance': 2000, 'elderlyMonthly': 3000}));
      // 应税 = 15000 - 5000 - 2000 - 3000 = 5000 → 3% = 150
      expect(r.headlineValue, closeTo(150, 0.01));
    });

    test('填了累计所得但已预缴为 0 时给出补扣警示', () {
      final CalcResult r = computeSalaryMonthly(input({'wage': 10000, 'priorTaxable': 20000}));
      expect(r.warning, isNotNull);
      expect(r.warning!.contains('补扣'), isTrue);
    });
  });

  group('劳务报酬', () {
    test('每次 1 万扣 20% 后按 20% 预扣', () {
      final CalcResult r = computeLabor(input({'income': 10000, 'times': 1}));
      expect(r.headlineValue, closeTo(1600, 0.01));
    });

    test('每次 3000 元减 800 元', () {
      final CalcResult r = computeLabor(input({'income': 3000, 'times': 1}));
      expect(r.headlineValue, closeTo(440, 0.01));
    });
  });

  group('印花税', () {
    test('买卖合同 0.3‰，减半', () {
      final CalcResult r = computeStamp(input({'item': 0, 'amount': 1000000, 'half': 1}));
      expect(r.headlineValue, closeTo(150, 0.01));
    });

    test('证券交易 1‰ 不参与减半', () {
      final CalcResult r = computeStamp(input({'item': 11, 'amount': 1000000, 'half': 1}));
      expect(r.headlineValue, closeTo(1000, 0.01));
    });
  });

  group('利润与保本', () {
    test('毛利 / 营业利润 / 净利三层同步', () {
      final CalcResult r = computeProfit(
        input({
          'revenue': 100000,
          'qty': 500,
          'purchase': 40000,
          'shipping': 5000,
          'commission': 10000,
          'promo': 8000,
          'rent': 3000,
          'payroll': 8000,
          'otherFixed': 500,
          'surtax': 500,
          'incomeTax': 2000,
        }),
      );
      // 毛利 37000 → 营业利润 25000（再减附加 500）→ 净利 23000（再减所得税 2000）
      expect(r.headlineValue, closeTo(23000, 0.01));
      final CalcLine gross = r.lines.firstWhere((CalcLine l) => l.label == '毛利');
      expect(gross.value, closeTo(37000, 0.01));
    });

    test('保本销量与安全边际', () {
      final CalcResult r = computeBreakeven(input({'fixed': 10000, 'price': 50, 'variable': 30, 'expected': 1000}));
      expect(r.headlineValue, closeTo(500, 0.01));
      final CalcLine rev = r.lines.firstWhere((CalcLine l) => l.label == '保本营收');
      expect(rev.value, closeTo(25000, 0.01));
      final CalcLine safe = r.lines.firstWhere((CalcLine l) => l.label == '安全边际率');
      expect(safe.value, closeTo(0.5, 0.0001));
    });

    test('售价低于变动成本时不给保本点', () {
      final CalcResult r = computeBreakeven(input({'fixed': 10000, 'price': 20, 'variable': 30}));
      expect(r.warning, isNotNull);
    });
  });

  group('双方案对比', () {
    test('按净利差额判断更优方案', () {
      final CalcResult r = computeCompare(
        input({
          'priceA': 100,
          'qtyA': 100,
          'varA': 60,
          'fixedA': 1000,
          'burdenA': 0.05,
          'priceB': 120,
          'qtyB': 80,
          'varB': 60,
          'fixedB': 1500,
          'burdenB': 0.05,
        }),
      );
      // A: (10000-6000-1000)×0.95 = 2850；B: (9600-4800-1500)×0.95 = 3135 → 差 285
      expect(r.headlineValue, closeTo(285, 0.01));
    });
  });

  group('反向测算', () {
    test('目标净利 → 所需营收', () {
      final CalcResult r = computeReverseProfit(input({'target': 10000, 'margin': 0.3, 'fixed': 5000, 'burden': 0.05}));
      expect(r.headlineValue, closeTo((10000 / 0.95 + 5000) / 0.3, 0.01));
    });

    test('目标到手 → 含税报价，且代入后能拿回目标', () {
      final CalcResult r = computeReverseQuote(
        input({'target': 10000, 'cost': 5000, 'vatRate': 0.01, 'surtaxRate': 0.12, 'incomeRate': 0.05}),
      );
      final double quote = r.headlineValue;
      final double salesEx = quote / 1.01;
      final double vat = salesEx * 0.01;
      final double surtax = vat * 0.12;
      final double profit = salesEx - surtax - 5000;
      final double net = salesEx - vat - surtax - profit * 0.05;
      expect(net, closeTo(10000, 1));
    });

    test('目标税负率 → 需要的进项', () {
      final CalcResult r = computeReverseBurden(
        input({'salesEx': 1000000, 'outRate': 0.13, 'targetBurden': 0.02, 'inRate': 0.13}),
      );
      // 销项 13 万，目标 2 万 → 进项税 11 万 → 含税采购 110000/0.13×1.13
      expect(r.headlineValue, closeTo(110000 / 0.13 * 1.13, 0.01));
    });
  });

  group('综合税费', () {
    test('小规模免税 + 个体户经营所得', () {
      final CalcResult r = computeComprehensive(
        input({
          'taxpayer': 0,
          'period': 0,
          'sales': 101000,
          'levy': 0.01,
          'special': 0,
          'half': 1,
          'cityRate': 0.07,
          'cost': 30000,
          'subject': 2,
        }),
      );
      // 不含税 10 万，免税；利润 7 万，减 6 万后 1 万 → 5% = 500
      expect(r.headlineValue, closeTo(69500, 0.01));
    });

    test('一般纳税人全链路', () {
      final CalcResult r = computeComprehensive(
        input({
          'taxpayer': 1,
          'sales': 1130000,
          'outRate': 0.13,
          'purchase': 565000,
          'inRate': 0.13,
          'half': 1,
          'cityRate': 0.07,
          'cost': 300000,
          'subject': 0,
        }),
      );
      // 应纳增值税 65000；附加 3900；利润 1000000-300000-3900 = 696100
      // 小微 5% → 34805；净利 = 661295
      expect(r.lines.firstWhere((CalcLine l) => l.label == '应纳增值税').value, closeTo(65000, 0.01));
      expect(r.headlineValue, closeTo(696100 - 34805, 0.01));
    });
  });

  group('格式化', () {
    test('金额千分位与符号', () {
      expect(Fmt.money(1234.5), '¥1,234.50');
      expect(Fmt.money(-1000), '-¥1,000.00');
      expect(Fmt.money(0), '¥0.00');
    });

    test('百分比与件数', () {
      expect(Fmt.percent(0.13), '13%');
      expect(Fmt.percent(0.125), '12.5%');
      expect(Fmt.count(500), '500');
    });

    test('输入解析容忍千分位与百分号', () {
      expect(Fmt.parse('1,234.5'), closeTo(1234.5, 0.001));
      expect(Fmt.parse('¥ 6 000'), closeTo(6000, 0.001));
      expect(Fmt.parse('13%'), closeTo(13, 0.001));
      expect(Fmt.parse(''), 0);
    });

    test('超额累进速算', () {
      expect(
        progressiveTax(150000, const [
          [36000, 0.03, 0],
          [144000, 0.10, 2520],
          [300000, 0.20, 16920],
          [double.infinity, 0.45, 181920],
        ]),
        closeTo(13080, 0.01),
      );
    });
  });
}
