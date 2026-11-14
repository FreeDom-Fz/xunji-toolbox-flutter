import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/engine/salary_engine.dart';

SalaryBreakdown monthly({double gross = 20000, double additional = 0, int month = 1}) =>
    computeSalaryBreakdown(gross: gross, socialBase: gross, fundBase: gross, additional: additional, monthIndex: month);

void main() {
  group('月薪到手', () {
    test('20000 月薪：五险 2100、公积金 1400、首月个税 345', () {
      final SalaryBreakdown m = monthly();
      expect(m.pension, closeTo(1600, 0.001));
      expect(m.medical, closeTo(400, 0.001));
      expect(m.unemployment, closeTo(100, 0.001));
      expect(m.socialPersonal, closeTo(2100, 0.001));
      expect(m.fundPersonal, closeTo(1400, 0.001));
      expect(m.monthTaxable, closeTo(11500, 0.001));
      expect(m.monthTax, closeTo(345, 0.001));
      expect(m.takeHome, closeTo(16155, 0.001));
    });

    test('第 12 个月跨到 10% 档，当月税额 1150', () {
      final SalaryBreakdown m = monthly(month: 12);
      expect(m.cumulativeTaxable, closeTo(138000, 0.001));
      expect(m.cumulativeTax, closeTo(11280, 0.001));
      expect(m.monthTax, closeTo(1150, 0.001));
      expect(m.takeHome, closeTo(15350, 0.001));
    });

    test('专项附加 2000 让应纳税所得额降到 9500，个税 285', () {
      final SalaryBreakdown m = monthly(additional: 2000);
      expect(m.monthTaxable, closeTo(9500, 0.001));
      expect(m.monthTax, closeTo(285, 0.001));
      expect(m.takeHome, closeTo(16215, 0.001));
    });

    test('单位成本 = 税前 + 单位五险 + 单位公积金', () {
      final SalaryBreakdown m = monthly();
      expect(m.companySocial, closeTo(4940, 0.001));
      expect(m.companyFund, closeTo(1400, 0.001));
      expect(m.companyCost, closeTo(26340, 0.001));
    });

    test('月薪 5000 且基数同额时应纳税所得额为 0，不扣个税', () {
      final SalaryBreakdown m = monthly(gross: 5000);
      expect(m.monthTaxable, 0);
      expect(m.monthTax, 0);
    });
  });

  group('年终奖对比', () {
    test('36000 奖金：单独 1080，合并多缴 6600（跨进 20% 档），单独更省 5520', () {
      final BonusCompare b = compareBonus(monthly: monthly(), bonus: 36000);
      expect(b.salaryTaxAnnual, closeTo(11280, 0.001));
      expect(b.separateTax, closeTo(1080, 0.001));
      expect(b.mergedExtraTax, closeTo(6600, 0.001));
      expect(b.betterSeparate, isTrue);
      expect(b.saving, closeTo(5520, 0.001));
      expect(b.bracketRate, closeTo(0.03, 1e-9));
    });

    test('100000 奖金：单独 9790，合并多缴 19400', () {
      final BonusCompare b = compareBonus(monthly: monthly(), bonus: 100000);
      expect(b.separateTax, closeTo(9790, 0.001));
      expect(b.mergedExtraTax, closeTo(19400, 0.001));
      expect(b.saving, closeTo(9610, 0.001));
    });

    test('低薪高奖金：并入综合所得更省', () {
      final BonusCompare b = compareBonus(monthly: monthly(gross: 5000), bonus: 50000);
      expect(b.betterSeparate, isFalse);
      expect(b.separateTax, closeTo(4790, 0.001));
      expect(b.mergedExtraTax, closeTo(2480, 0.001));
      expect(b.saving, closeTo(2310, 0.001));
    });

    test('奖金为 0 时不产生税额', () {
      final BonusCompare b = compareBonus(monthly: monthly(), bonus: 0);
      expect(b.separateTax, 0);
      expect(b.mergedExtraTax, 0);
      expect(b.saving, 0);
    });
  });
}
