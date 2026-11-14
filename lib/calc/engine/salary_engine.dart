/// 工资到手计算：五险一金个人部分拆开算，个税按累计预扣预缴法推到第 N 个月，
/// 顺带给出单位缴纳与单位总成本；年终奖单独 / 合并两种计税做全年对比。
///
/// 费率全部由调用方传入（各地社保比例、公积金比例不同，不在这里写死某城市）。
library;

import 'dart:math' as math;

import '../../tax/models/tax_models.dart';
import '../../tax/rules/tax_rules.dart';

/// 一个月的工资结构
class SalaryBreakdown {
  const SalaryBreakdown({
    required this.gross,
    required this.socialBase,
    required this.fundBase,
    required this.pension,
    required this.medical,
    required this.unemployment,
    required this.fundPersonal,
    required this.additional,
    required this.other,
    required this.monthIndex,
    required this.monthTaxable,
    required this.cumulativeTaxable,
    required this.cumulativeTax,
    required this.monthTax,
    required this.takeHome,
    required this.personalTotal,
    required this.companySocial,
    required this.companyFund,
  });

  /// 税前月薪
  final double gross;
  final double socialBase;
  final double fundBase;

  /// 个人三险（养老 / 医疗 / 失业）
  final double pension;
  final double medical;
  final double unemployment;

  /// 个人公积金
  final double fundPersonal;

  /// 专项附加扣除（每月合计）
  final double additional;

  /// 其他扣除（企业年金 / 商业健康险 / 捐赠等）
  final double other;

  /// 这是本年度第几个月（用于累计预扣）
  final int monthIndex;

  /// 本月应纳税所得额
  final double monthTaxable;

  /// 截至本月累计应纳税所得额
  final double cumulativeTaxable;

  /// 截至本月累计应纳税额
  final double cumulativeTax;

  /// 本月应扣个税
  final double monthTax;

  /// 本月到手
  final double takeHome;

  /// 个人扣款合计（五险 + 公积金 + 个税）
  final double personalTotal;

  /// 单位五险（参考费率）
  final double companySocial;

  /// 单位公积金
  final double companyFund;

  double get socialPersonal => pension + medical + unemployment;

  double get insurancePersonal => socialPersonal + fundPersonal;

  /// 单位总成本 = 税前工资 + 单位五险 + 单位公积金
  double get companyCost => gross + companySocial + companyFund;

  /// 个人扣款占税前工资
  double get personalRate => gross > 0 ? personalTotal / gross : 0;
}

/// 算一个月
///
/// [monthIndex] 从 1 开始，表示本年度第几个月；按「月薪不变、扣除不变」推算累计所得，
/// 所以第 12 个月的税额会明显高于第 1 个月（累计预扣的正常表现）。
SalaryBreakdown computeSalaryBreakdown({
  required double gross,
  required double socialBase,
  required double fundBase,
  double pensionRate = 0.08,
  double medicalRate = 0.02,
  double unemploymentRate = 0.005,
  double fundRate = 0.07,
  double additional = 0,
  double other = 0,
  int monthIndex = 1,
  double companySocialRate = 0.247,
  double companyFundRate = 0.07,
}) {
  final double wage = math.max(0, gross);
  final double sBase = math.max(0, socialBase);
  final double fBase = math.max(0, fundBase);
  final int month = monthIndex.clamp(1, 12);

  final double pension = sBase * pensionRate;
  final double medical = sBase * medicalRate;
  final double unemployment = sBase * unemploymentRate;
  final double fundPersonal = fBase * fundRate;

  final double basicMonthly = SalaryRules.basicDeduction / 12;
  final double monthDeduction =
      basicMonthly + pension + medical + unemployment + fundPersonal + math.max(0, additional) + math.max(0, other);
  final double monthTaxable = math.max(0, wage - monthDeduction);

  // 累计预扣：把同样的一个月重复 month 次，再减掉前 month-1 个月的累计税额
  final double cumulativeTaxable = monthTaxable * month;
  final double cumulativeTax = progressiveTax(cumulativeTaxable, SalaryRules.brackets);
  final double priorCumulativeTaxable = monthTaxable * (month - 1);
  final double priorTax = progressiveTax(priorCumulativeTaxable, SalaryRules.brackets);
  final double monthTax = math.max(0, cumulativeTax - priorTax);

  final double takeHome = wage - pension - medical - unemployment - fundPersonal - monthTax;
  final double personalTotal = pension + medical + unemployment + fundPersonal + monthTax;

  return SalaryBreakdown(
    gross: wage,
    socialBase: sBase,
    fundBase: fBase,
    pension: pension,
    medical: medical,
    unemployment: unemployment,
    fundPersonal: fundPersonal,
    additional: math.max(0, additional),
    other: math.max(0, other),
    monthIndex: month,
    monthTaxable: monthTaxable,
    cumulativeTaxable: cumulativeTaxable,
    cumulativeTax: cumulativeTax,
    monthTax: monthTax,
    takeHome: takeHome,
    personalTotal: personalTotal,
    companySocial: sBase * companySocialRate,
    companyFund: fBase * companyFundRate,
  );
}

/// 年终奖两种计税方式的全年对比
class BonusCompare {
  const BonusCompare({
    required this.bonus,
    required this.separateTax,
    required this.mergedExtraTax,
    required this.salaryTaxAnnual,
    required this.betterSeparate,
    required this.saving,
    required this.bracketRate,
  });

  final double bonus;

  /// 单独计税：奖金 × 税率 - 速算扣除（税率由 奖金 ÷ 12 查月表）
  final double separateTax;

  /// 并入综合所得后，奖金这一块多出来的税
  final double mergedExtraTax;

  /// 全年工资部分个税（12 个月的累计税额）
  final double salaryTaxAnnual;

  /// true 表示单独计税更省
  final bool betterSeparate;

  /// 较优方案少缴多少
  final double saving;

  /// 单独计税落到的档位税率
  final double bracketRate;

  double get separateTotal => salaryTaxAnnual + separateTax;

  double get mergedTotal => salaryTaxAnnual + mergedExtraTax;
}

/// 按「这份工资发满 12 个月」做年终奖对比
BonusCompare compareBonus({required SalaryBreakdown monthly, required double bonus}) {
  final double annualTaxable = monthly.monthTaxable * 12;
  final double salaryTaxAnnual = progressiveTax(annualTaxable, SalaryRules.brackets);
  if (bonus <= 0) {
    return BonusCompare(
      bonus: 0,
      separateTax: 0,
      mergedExtraTax: 0,
      salaryTaxAnnual: salaryTaxAnnual,
      betterSeparate: true,
      saving: 0,
      bracketRate: 0,
    );
  }

  // 单独计税：按 奖金/12 落月表档位，再对全额计税
  final double monthlyAvg = bonus / 12;
  final List<double> bracket = progressiveBracket(monthlyAvg, BonusRules.monthlyBrackets);
  final double separateTax = math.max(0, bonus * bracket[1] - bracket[2]);

  // 并入综合所得：全年应纳税所得额加上奖金后，税额的增量
  final double mergedTax = progressiveTax(annualTaxable + bonus, SalaryRules.brackets);
  final double mergedExtraTax = math.max(0, mergedTax - salaryTaxAnnual);

  final bool betterSeparate = separateTax <= mergedExtraTax;
  return BonusCompare(
    bonus: bonus,
    separateTax: separateTax,
    mergedExtraTax: mergedExtraTax,
    salaryTaxAnnual: salaryTaxAnnual,
    betterSeparate: betterSeparate,
    saving: (separateTax - mergedExtraTax).abs(),
    bracketRate: bracket[1],
  );
}
