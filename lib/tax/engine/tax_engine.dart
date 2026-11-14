import 'dart:math' as math;

import '../models/tax_models.dart';
import '../rules/tax_rules.dart';

/// 增值税结果
class VatOutcome {
  const VatOutcome({
    required this.salesExTax,
    required this.outputTax,
    required this.inputTax,
    required this.payable,
    required this.effectiveRate,
    this.exempt = false,
    this.exemptSales = 0,
    this.creditCarry = 0,
    this.note = '',
  });

  /// 不含税销售额
  final double salesExTax;
  final double outputTax;
  final double inputTax;

  /// 本期应纳增值税（留抵时为 0）
  final double payable;

  /// 实际税负 = 应纳 / 不含税销售额
  final double effectiveRate;

  /// 是否享受起征点免税
  final bool exempt;
  final double exemptSales;

  /// 期末留抵税额（进项大于销项时）
  final double creditCarry;
  final String note;
}

/// 小规模纳税人增值税
VatOutcome vatSmallScale({
  required double salesInTax,
  required double specialInvoiceInTax,
  required double levyRate,
  required bool monthly,
}) {
  final double salesEx = salesInTax / (1 + levyRate);
  final double specialEx = specialInvoiceInTax / (1 + levyRate);
  final double threshold = monthly ? VatRules.thresholdMonthly : VatRules.thresholdQuarterly;

  if (salesEx <= threshold && salesEx > 0) {
    // 起征点内：普票部分免征，专票部分不免，且专票销售额已计入起征点判断
    final double tax = math.max(0, specialEx) * levyRate;
    return VatOutcome(
      salesExTax: salesEx,
      outputTax: tax,
      inputTax: 0,
      payable: tax,
      effectiveRate: salesEx > 0 ? tax / salesEx : 0,
      exempt: tax <= 0.0000001,
      exemptSales: math.max(0, salesEx - specialEx),
      note: tax > 0
          ? '销售额未超${monthly ? '月' : '季'}度起征点，普通发票部分免税；但开具专用发票的部分不免税，需按征收率缴税。'
          : '销售额未超${monthly ? '月 10 万' : '季 30 万'}起征点，全部免征增值税。',
    );
  }

  final double tax = salesEx * levyRate;
  return VatOutcome(
    salesExTax: salesEx,
    outputTax: tax,
    inputTax: 0,
    payable: tax,
    effectiveRate: salesEx > 0 ? tax / salesEx : 0,
    note: salesEx <= 0 ? '请填写含税销售额。' : '销售额已超过起征点，全额按征收率计税。',
  );
}

/// 一般纳税人增值税（销项 - 进项）
VatOutcome vatGeneral({
  required double salesInTax,
  required double outputRate,
  required double purchaseInTax,
  required double inputRate,
}) {
  final double salesEx = salesInTax / (1 + outputRate);
  final double outputTax = salesEx * outputRate;
  final double purchaseEx = purchaseInTax / (1 + inputRate);
  final double inputTax = purchaseEx * inputRate;
  final double payable = outputTax - inputTax;

  if (payable <= 0) {
    final double carry = -payable;
    return VatOutcome(
      salesExTax: salesEx,
      outputTax: outputTax,
      inputTax: inputTax,
      payable: 0,
      effectiveRate: 0,
      creditCarry: carry,
      note: '进项税额大于销项税额，本期不用缴税，差额 ${Fmt.money(carry)} 结转下期留抵。',
    );
  }

  return VatOutcome(
    salesExTax: salesEx,
    outputTax: outputTax,
    inputTax: inputTax,
    payable: payable,
    effectiveRate: salesEx > 0 ? payable / salesEx : 0,
    note: '应纳增值税 = 销项税额 - 进项税额（进项须取得合规抵扣凭证）。',
  );
}

/// 附加税费
class SurtaxOutcome {
  const SurtaxOutcome({
    required this.base,
    required this.cityTax,
    required this.education,
    required this.localEducation,
    required this.total,
    required this.halfApplied,
  });

  final double base;
  final double cityTax;
  final double education;
  final double localEducation;
  final double total;
  final bool halfApplied;
}

SurtaxOutcome surtaxOf({
  required double vat,
  required double consumptionTax,
  required double cityRate,
  required bool half,
}) {
  final double base = math.max(0, vat) + math.max(0, consumptionTax);
  final double factor = half ? SurtaxRules.halfFactor : 1;
  final double city = base * cityRate * factor;
  final double edu = base * SurtaxRules.education * factor;
  final double local = base * SurtaxRules.localEducation * factor;
  return SurtaxOutcome(
    base: base,
    cityTax: city,
    education: edu,
    localEducation: local,
    total: city + edu + local,
    halfApplied: half,
  );
}

/// 综合税费：增值税 + 附加 + 所得税，一路算到净利润
CalcResult computeComprehensive(CalcInput input) {
  const String kPeriod = 'period';
  const String kType = 'taxpayer';
  const String kSales = 'sales';
  const String kOutRate = 'outRate';
  const String kPurchase = 'purchase';
  const String kInRate = 'inRate';
  const String kLevy = 'levy';
  const String kSpecial = 'special';
  const String kHalf = 'half';
  const String kCityRate = 'cityRate';
  const String kCost = 'cost';
  const String kSubject = 'subject';

  final bool monthly = input[kPeriod] == 0;
  final bool general = input[kType] == 1;
  final double sales = input.money(kSales);
  final double cost = input.money(kCost);

  late final VatOutcome vat;
  if (general) {
    vat = vatGeneral(
      salesInTax: sales,
      outputRate: input.percent(kOutRate),
      purchaseInTax: input.money(kPurchase),
      inputRate: input.percent(kInRate),
    );
  } else {
    vat = vatSmallScale(
      salesInTax: sales,
      specialInvoiceInTax: input.money(kSpecial),
      levyRate: input.percent(kLevy),
      monthly: monthly,
    );
  }

  final SurtaxOutcome surtax = surtaxOf(
    vat: vat.payable,
    consumptionTax: 0,
    cityRate: input.percent(kCityRate),
    half: input.flag(kHalf),
  );

  // 增值税是价外税，不进损益；附加税费与企业所得税前扣除的「税金」进损益
  final double grossProfit = vat.salesExTax - cost;
  final double profitBeforeTax = grossProfit - surtax.total;

  final double subject = input[kSubject];
  double incomeTax = 0;
  double taxableBase = math.max(0, profitBeforeTax);
  String taxLabel = '企业所得税';
  String taxNote = '';

  if (subject == 2) {
    // 个体工商户 / 个人独资：经营所得，业主可减除 6 万元费用
    taxLabel = '经营所得个税';
    final double afterDeduction = math.max(0, profitBeforeTax - BusinessIncomeRules.annualDeduction);
    taxableBase = afterDeduction;
    incomeTax = progressiveTax(afterDeduction, BusinessIncomeRules.brackets);
    final List<double> bracket = progressiveBracket(afterDeduction, BusinessIncomeRules.brackets);
    taxNote = afterDeduction <= 0
        ? '经营所得不足起征，无需缴纳个人所得税。'
        : '适用 ${Fmt.percent(bracket[1])} 档，速算扣除 ${Fmt.money(bracket[2])}，已减除业主费用 6 万元。';
  } else if (subject == 0) {
    if (taxableBase <= CitRules.smallMicroCap) {
      incomeTax = taxableBase * CitRules.smallMicroEffective;
      taxNote = '符合小型微利企业条件：减按 25% 计入应纳税所得额，按 20% 税率，实际税负 5%。';
    } else {
      incomeTax = taxableBase * CitRules.standard;
      taxNote = '应纳税所得额超过 300 万元，不再符合小型微利企业条件，全额按 25% 计税。';
    }
  } else {
    incomeTax = taxableBase * CitRules.standard;
    taxNote = '按 25% 法定税率计算。';
  }

  final double totalTax = vat.payable + surtax.total + incomeTax;
  final double netProfit = profitBeforeTax - incomeTax;
  final double netMargin = vat.salesExTax > 0 ? netProfit / vat.salesExTax : 0;
  final double burden = vat.salesExTax > 0 ? totalTax / vat.salesExTax : 0;

  final List<CalcLine> lines = [
    CalcLine('不含税销售额', vat.salesExTax),
    CalcLine('其中：销项税额', vat.outputTax),
    CalcLine('其中：进项税额', vat.inputTax),
    CalcLine('应纳增值税', vat.payable, emphasis: true),
    if (vat.creditCarry > 0) CalcLine('期末留抵税额', vat.creditCarry),
    CalcLine('城建税', surtax.cityTax),
    CalcLine('教育费附加', surtax.education),
    CalcLine('地方教育附加', surtax.localEducation),
    CalcLine('附加税费合计', surtax.total),
    CalcLine('成本费用（不含税）', cost),
    CalcLine('利润总额', profitBeforeTax, emphasis: true),
    CalcLine(taxLabel, incomeTax),
    CalcLine('净利润', netProfit, emphasis: true),
    CalcLine('净利率', netMargin, kind: CalcFieldKind.percent),
    CalcLine('综合税负率', burden, kind: CalcFieldKind.percent),
  ];

  final List<String> steps = [
    general
        ? '销项税额 = 含税销售额 ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kOutRate))}) × ${Fmt.percent(input.percent(kOutRate))} = ${Fmt.money(vat.outputTax)}'
        : '不含税销售额 = 含税销售额 ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kLevy))}) = ${Fmt.money(vat.salesExTax)}',
    general
        ? '进项税额 = 含税进项 ${Fmt.money(input.money(kPurchase))} ÷ (1 + ${Fmt.percent(input.percent(kInRate))}) × ${Fmt.percent(input.percent(kInRate))} = ${Fmt.money(vat.inputTax)}'
        : '应征增值税 = 不含税销售额 ${Fmt.money(vat.salesExTax)} × ${Fmt.percent(input.percent(kLevy))} = ${Fmt.money(vat.payable)}',
    general
        ? '应纳增值税 = 销项 ${Fmt.money(vat.outputTax)} - 进项 ${Fmt.money(vat.inputTax)} = ${Fmt.money(vat.payable)}'
        : '附加税费基数 = 应纳增值税 ${Fmt.money(vat.payable)}',
    '附加税费 = ${Fmt.money(surtax.base)} × (${Fmt.percent(input.percent(kCityRate))} + 3% + 2%)${surtax.halfApplied ? ' × 50%（六税两费减半）' : ''} = ${Fmt.money(surtax.total)}',
    '利润总额 = 不含税收入 ${Fmt.money(vat.salesExTax)} - 成本 ${Fmt.money(cost)} - 附加税费 ${Fmt.money(surtax.total)} = ${Fmt.money(profitBeforeTax)}',
    '$taxLabel = ${Fmt.money(taxableBase)} × 适用税率 = ${Fmt.money(incomeTax)}',
    '净利润 = 利润总额 ${Fmt.money(profitBeforeTax)} - 所得税 ${Fmt.money(incomeTax)} = ${Fmt.money(netProfit)}',
  ];

  final List<String> notes = [
    if (vat.note.isNotEmpty) vat.note,
    if (taxNote.isNotEmpty) taxNote,
    '增值税为价外税，不进利润表；附加税费与所得税才在利润里扣除。',
  ];

  return CalcResult(
    headline: '净利润',
    headlineValue: netProfit,
    lines: lines,
    steps: steps,
    notes: notes,
    summary: '净利 ${Fmt.money(netProfit)} · 税负 ${Fmt.percent(burden)}',
    warning: subject == 0 && taxableBase > CitRules.smallMicroCap ? '应纳税所得额超过 300 万元，小微企业优惠失效，所得税跳到 25%。' : null,
  );
}

/// 增值税单独算
CalcResult computeVat(CalcInput input) {
  const String kType = 'taxpayer';
  const String kPeriod = 'period';
  const String kSales = 'sales';
  const String kOutRate = 'outRate';
  const String kPurchase = 'purchase';
  const String kInRate = 'inRate';
  const String kLevy = 'levy';
  const String kSpecial = 'special';

  final bool general = input[kType] == 1;
  final double sales = input.money(kSales);

  late final VatOutcome vat;
  if (general) {
    vat = vatGeneral(
      salesInTax: sales,
      outputRate: input.percent(kOutRate),
      purchaseInTax: input.money(kPurchase),
      inputRate: input.percent(kInRate),
    );
  } else {
    vat = vatSmallScale(
      salesInTax: sales,
      specialInvoiceInTax: input.money(kSpecial),
      levyRate: input.percent(kLevy),
      monthly: input[kPeriod] == 0,
    );
  }

  final List<CalcLine> lines = [
    CalcLine('不含税销售额', vat.salesExTax),
    CalcLine('销项税额', vat.outputTax),
    CalcLine('进项税额', vat.inputTax),
    CalcLine('应纳增值税', vat.payable, emphasis: true),
    if (vat.creditCarry > 0) CalcLine('结转下期留抵', vat.creditCarry),
    if (vat.exemptSales > 0) CalcLine('免税销售额', vat.exemptSales),
    CalcLine('增值税税负率', vat.effectiveRate, kind: CalcFieldKind.percent),
  ];

  final List<String> steps = general
      ? [
          '销项 = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kOutRate))}) × ${Fmt.percent(input.percent(kOutRate))} = ${Fmt.money(vat.outputTax)}',
          '进项 = ${Fmt.money(input.money(kPurchase))} ÷ (1 + ${Fmt.percent(input.percent(kInRate))}) × ${Fmt.percent(input.percent(kInRate))} = ${Fmt.money(vat.inputTax)}',
          '应纳 = ${Fmt.money(vat.outputTax)} - ${Fmt.money(vat.inputTax)} = ${Fmt.money(vat.payable)}',
        ]
      : [
          '不含税销售额 = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kLevy))}) = ${Fmt.money(vat.salesExTax)}',
          '应纳 = ${Fmt.money(vat.salesExTax)} × ${Fmt.percent(input.percent(kLevy))} = ${Fmt.money(vat.payable)}',
        ];

  return CalcResult(
    headline: '应纳增值税',
    headlineValue: vat.payable,
    lines: lines,
    steps: steps,
    notes: [
      if (vat.note.isNotEmpty) vat.note,
      '小规模纳税人销售、出租不动产或转让土地使用权不适用 1% 减按，仍按 5%。',
      '销售额是否超起征点，按不含税销售额判断，且专票销售额要计入。',
    ],
    summary: '增值税 ${Fmt.money(vat.payable)} · 税负 ${Fmt.percent(vat.effectiveRate)}',
  );
}

/// 附加税费单独算
CalcResult computeSurtax(CalcInput input) {
  final double vat = input.money('vat');
  final double consumption = input.money('consumption');
  final SurtaxOutcome s = surtaxOf(
    vat: vat,
    consumptionTax: consumption,
    cityRate: input.percent('cityRate'),
    half: input.flag('half'),
  );

  return CalcResult(
    headline: '附加税费合计',
    headlineValue: s.total,
    lines: [
      CalcLine('计税依据（增值税 + 消费税）', s.base),
      CalcLine('城市维护建设税', s.cityTax),
      CalcLine('教育费附加', s.education),
      CalcLine('地方教育附加', s.localEducation),
      CalcLine('合计', s.total, emphasis: true),
      CalcLine('占计税依据比例', s.base > 0 ? s.total / s.base : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      '计税依据 = 增值税 ${Fmt.money(vat)} + 消费税 ${Fmt.money(consumption)} = ${Fmt.money(s.base)}',
      '城建税 = ${Fmt.money(s.base)} × ${Fmt.percent(input.percent('cityRate'))}${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.cityTax)}',
      '教育费附加 = ${Fmt.money(s.base)} × 3%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.education)}',
      '地方教育附加 = ${Fmt.money(s.base)} × 2%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.localEducation)}',
    ],
    notes: [
      s.halfApplied ? '已按「六税两费」减半：适用于增值税小规模纳税人、小型微利企业和个体工商户，政策执行至 2027-12-31。' : '未享受减半时按全额计算；小规模纳税人、小微企业与个体工商户可减半。',
      '附加税费以实际缴纳的增值税、消费税为计税依据，增值税免税时无需缴纳附加。',
    ],
    summary: '附加税费 ${Fmt.money(s.total)}',
  );
}

/// 企业所得税
CalcResult computeCit(CalcInput input) {
  final double revenue = input.money('revenue');
  final double cost = input.money('cost');
  final double adjust = input.money('adjust');
  final double carry = input.money('carry');
  final double type = input['type'];

  final double accountingProfit = revenue - cost;
  final double taxable = math.max(0, accountingProfit + adjust - carry);

  double tax;
  String note;
  if (type == 2) {
    tax = taxable * CitRules.highTech;
    note = '高新技术企业适用 15% 优惠税率（须取得高新资格）。';
  } else if (type == 0) {
    if (taxable <= CitRules.smallMicroCap) {
      tax = taxable * CitRules.smallMicroEffective;
      note = '小型微利企业：减按 25% 计入应纳税所得额、按 20% 税率，实际 5%（应纳税所得额 ≤ 300 万元）。';
    } else {
      tax = taxable * CitRules.standard;
      note = '应纳税所得额超过 300 万元，全额按 25% 计税。';
    }
  } else {
    tax = taxable * CitRules.standard;
    note = '按 25% 法定税率计算。';
  }

  return CalcResult(
    headline: '应纳企业所得税',
    headlineValue: tax,
    lines: [
      CalcLine('会计利润', accountingProfit),
      CalcLine('纳税调整增加额', adjust),
      CalcLine('弥补以前年度亏损', carry),
      CalcLine('应纳税所得额', taxable, emphasis: true),
      CalcLine(
        '适用税率',
        type == 2
            ? CitRules.highTech
            : (type == 0 && taxable <= CitRules.smallMicroCap ? CitRules.smallMicroEffective : CitRules.standard),
        kind: CalcFieldKind.percent,
      ),
      CalcLine('应纳企业所得税', tax, emphasis: true),
      CalcLine('税后利润', accountingProfit - tax),
      CalcLine('实际税负', revenue > 0 ? tax / revenue : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      '会计利润 = 收入 ${Fmt.money(revenue)} - 成本费用 ${Fmt.money(cost)} = ${Fmt.money(accountingProfit)}',
      '应纳税所得额 = ${Fmt.money(accountingProfit)} + 调整 ${Fmt.money(adjust)} - 弥补亏损 ${Fmt.money(carry)} = ${Fmt.money(taxable)}',
      '应纳所得税 = ${Fmt.money(taxable)} × 适用税率 = ${Fmt.money(tax)}',
    ],
    notes: [note, '小微企业还须同时满足：从业人数 ≤ 300 人、资产总额 ≤ 5000 万元、从事国家非限制和禁止行业。'],
    summary: '所得税 ${Fmt.money(tax)}',
    warning: type == 0 && taxable > CitRules.smallMicroCap ? '超过 300 万元，小微优惠失效，税率跳到 25%。' : null,
  );
}

/// 经营所得个税（个体工商户 / 个人独资 / 合伙）
CalcResult computeBusinessIncome(CalcInput input) {
  final double revenue = input.money('revenue');
  final double cost = input.money('cost');
  final double loss = input.money('loss');
  final bool deductOwner = input.flag('ownerDeduction');

  final double beforeOwner = revenue - cost - loss;
  final double taxable = math.max(0, beforeOwner - (deductOwner ? BusinessIncomeRules.annualDeduction : 0));
  final double tax = progressiveTax(taxable, BusinessIncomeRules.brackets);
  final List<double> bracket = progressiveBracket(taxable, BusinessIncomeRules.brackets);

  return CalcResult(
    headline: '应纳经营所得个税',
    headlineValue: tax,
    lines: [
      CalcLine('收入总额', revenue),
      CalcLine('成本费用', cost),
      CalcLine('损失', loss),
      if (deductOwner) CalcLine('业主减除费用', BusinessIncomeRules.annualDeduction),
      CalcLine('应纳税所得额', taxable, emphasis: true),
      CalcLine('适用税率', taxable > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
      CalcLine('速算扣除数', bracket[2]),
      CalcLine('应纳个人所得税', tax, emphasis: true),
      CalcLine('税后所得', beforeOwner - tax),
    ],
    steps: [
      '应纳税所得额 = 收入 ${Fmt.money(revenue)} - 成本 ${Fmt.money(cost)} - 损失 ${Fmt.money(loss)}${deductOwner ? ' - 业主费用 ${Fmt.money(BusinessIncomeRules.annualDeduction)}' : ''} = ${Fmt.money(taxable)}',
      '应纳个税 = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(tax)}',
    ],
    notes: [
      '经营所得五级超额累进：不超过 3 万 5%、3–9 万 10%、9–30 万 20%、30–50 万 30%、超过 50 万 35%。',
      '业主本人若没有综合所得，才能扣除每年 6 万元费用；同时有工资的不能重复扣。',
    ],
    summary: '经营所得个税 ${Fmt.money(tax)}',
  );
}

/// 工资薪金个税（含年终奖单独 / 合并对比）
CalcResult computeSalary(CalcInput input) {
  final double wage = input.money('wage');
  final double insurance = input.money('insurance');
  final double child = input.money('childMonthly') * 12;
  final double elderly = input.money('elderlyMonthly') * 12;
  final double loan = input.money('loanMonthly') * 12;
  final double rent = input.money('rentMonthly') * 12;
  final double education = input.money('educationMonthly') * 12;
  final double illness = input.money('illnessAnnual');
  final double bonus = input.money('bonus');

  final double additional = child + elderly + loan + rent + education + illness;
  final double deductions = SalaryRules.basicDeduction + insurance + additional;

  final double taxableSalary = math.max(0, wage - deductions);
  final double salaryTax = progressiveTax(taxableSalary, SalaryRules.brackets);

  // 年终奖单独计税：除以 12 找月度档位，再回乘全额
  final double monthlyAvg = bonus / 12;
  final List<double> bonusBracket = progressiveBracket(monthlyAvg, BonusRules.monthlyBrackets);
  final double bonusTaxSeparate = bonus > 0 ? math.max(0, bonus * bonusBracket[1] - bonusBracket[2]) : 0;

  final double taxableMerged = math.max(0, wage + bonus - deductions);
  final double mergedTax = progressiveTax(taxableMerged, SalaryRules.brackets);

  final bool separateBetter = bonus > 0 && (salaryTax + bonusTaxSeparate) <= mergedTax;
  final double bestTax = bonus > 0 ? math.min(salaryTax + bonusTaxSeparate, mergedTax) : salaryTax;
  final double totalIncome = wage + bonus;
  final double afterTax = totalIncome - bestTax;
  final double effectiveRate = totalIncome > 0 ? bestTax / totalIncome : 0;

  return CalcResult(
    headline: bestTax == 0 ? '全年应缴个税' : '全年个税（较优方案）',
    headlineValue: bestTax,
    lines: [
      CalcLine('全年工资收入', wage),
      CalcLine('全年三险一金（个人）', insurance),
      CalcLine('专项附加扣除（全年）', additional),
      CalcLine('扣除合计（含 6 万基本减除）', deductions),
      CalcLine('综合所得应纳税所得额', taxableSalary),
      CalcLine('工资部分个税', salaryTax, emphasis: true),
      if (bonus > 0) CalcLine('年终奖（单独计税）', bonusTaxSeparate),
      if (bonus > 0) CalcLine('年终奖（并入综合所得）', mergedTax - salaryTax),
      if (bonus > 0) CalcLine('单独计税合计', salaryTax + bonusTaxSeparate),
      if (bonus > 0) CalcLine('合并计税合计', mergedTax),
      CalcLine('全年个税合计', bestTax, emphasis: true),
      CalcLine('税后到手', afterTax, emphasis: true),
      CalcLine('实际税负', effectiveRate, kind: CalcFieldKind.percent),
    ],
    steps: [
      '应纳税所得额 = 工资 ${Fmt.money(wage)} - 基本减除 6 万 - 三险一金 ${Fmt.money(insurance)} - 专项附加 ${Fmt.money(additional)} = ${Fmt.money(taxableSalary)}',
      '工资个税 = ${Fmt.money(taxableSalary)} × 适用税率 - 速算扣除 = ${Fmt.money(salaryTax)}',
      if (bonus > 0)
        '年终奖单独：${Fmt.money(bonus)} ÷ 12 = ${Fmt.money(monthlyAvg)}，落 ${Fmt.percent(bonusBracket[1])} 档，税额 = ${Fmt.money(bonus)} × ${Fmt.percent(bonusBracket[1])} - ${Fmt.money(bonusBracket[2])} = ${Fmt.money(bonusTaxSeparate)}',
      if (bonus > 0) '年终奖合并：应纳税所得额变成 ${Fmt.money(taxableMerged)}，全年个税 ${Fmt.money(mergedTax)}',
      if (bonus > 0)
        '对比：单独 ${Fmt.money(salaryTax + bonusTaxSeparate)} vs 合并 ${Fmt.money(mergedTax)} → 选${separateBetter ? '单独计税' : '合并计税'}，少缴 ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}',
    ],
    notes: [
      '专项附加扣除标准（2023 年起）：子女教育 2000/月/孩、3 岁以下婴幼儿照护 2000/月/孩、赡养老人 3000/月（独生子女）、住房贷款利息 1000/月、住房租金 1500/1100/800/月、继续教育 400/月、大病医疗年度限额 8 万。',
      '年终奖单独计税政策执行至 2027-12-31；一个纳税年度内只能对一笔年终奖单独计税。',
      '年终奖处在档位临界点（如 3.6 万、14.4 万附近）时，多发一元可能多缴上千元，值得单独测算。',
    ],
    summary: '个税 ${Fmt.money(bestTax)} · 到手 ${Fmt.money(afterTax)}',
    warning: bonus > 0 && (salaryTax + bonusTaxSeparate) != mergedTax
        ? '两种计税方式差额 ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}，已按较优方案给出结果。'
        : null,
  );
}

/// 工资薪金个税（按月，累计预扣预缴法）
///
/// 本月应扣 = 累计应纳税额 - 截至上月已预缴。
/// 只算某一个月时，「截至上月累计」两项填 0 即可（视作本年度第一个月）。
CalcResult computeSalaryMonthly(CalcInput input) {
  final double wage = input.money('wage');
  final double insurance = input.money('insurance');
  final double other = input.money('otherDeduction');
  final double child = input.money('childMonthly');
  final double elderly = input.money('elderlyMonthly');
  final double loan = input.money('loanMonthly');
  final double rent = input.money('rentMonthly');
  final double education = input.money('educationMonthly');
  final double illness = input.money('illnessMonthly');
  final double priorTaxable = input.money('priorTaxable');
  final double priorTax = input.money('priorTax');

  final double basic = SalaryRules.basicDeduction / 12;
  final double additional = child + elderly + loan + rent + education + illness;
  final double monthDeduction = basic + insurance + additional + other;
  final double monthTaxable = math.max(0, wage - monthDeduction);
  final double cumulativeTaxable = math.max(0, priorTaxable + monthTaxable);
  final double cumulativeTax = progressiveTax(cumulativeTaxable, SalaryRules.brackets);
  final double monthTax = math.max(0, cumulativeTax - priorTax);
  final double takeHome = wage - insurance - monthTax;
  final double actualRate = wage > 0 ? monthTax / wage : 0;
  final List<double> bracket = progressiveBracket(cumulativeTaxable, SalaryRules.brackets);

  return CalcResult(
    headline: '本月应扣个税',
    headlineValue: monthTax,
    lines: [
      CalcLine('本月工资收入（税前）', wage),
      CalcLine('本月三险一金（个人）', insurance),
      CalcLine('专项附加扣除（本月）', additional),
      CalcLine('其他扣除（本月）', other),
      CalcLine('本月扣除合计（含 5,000 基本减除）', monthDeduction),
      CalcLine('本月应纳税所得额', monthTaxable),
      CalcLine('截至本月累计应纳税所得额', cumulativeTaxable, emphasis: true),
      CalcLine('累计应纳税额', cumulativeTax),
      CalcLine('截至上月已预缴税额', priorTax),
      CalcLine('本月应扣个税', monthTax, emphasis: true),
      CalcLine('本月到手（工资 - 三险一金 - 个税）', takeHome, emphasis: true),
      CalcLine('本月个税占工资', actualRate, kind: CalcFieldKind.percent),
      CalcLine('累计适用税率', cumulativeTaxable > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      '本月应纳税所得额 = 工资 ${Fmt.money(wage)} - 基本减除 ${Fmt.money(basic)} - 三险一金 ${Fmt.money(insurance)} - 专项附加 ${Fmt.money(additional)} - 其他 ${Fmt.money(other)} = ${Fmt.money(monthTaxable)}',
      '累计应纳税所得额 = 截至上月 ${Fmt.money(priorTaxable)} + 本月 ${Fmt.money(monthTaxable)} = ${Fmt.money(cumulativeTaxable)}',
      '累计应纳税额 = ${Fmt.money(cumulativeTaxable)} × ${Fmt.percent(cumulativeTaxable > 0 ? bracket[1] : 0)} - ${Fmt.money(bracket[2])} = ${Fmt.money(cumulativeTax)}',
      '本月应扣 = 累计 ${Fmt.money(cumulativeTax)} - 已预缴 ${Fmt.money(priorTax)} = ${Fmt.money(monthTax)}',
      '本月到手 = 工资 ${Fmt.money(wage)} - 三险一金 ${Fmt.money(insurance)} - 个税 ${Fmt.money(monthTax)} = ${Fmt.money(takeHome)}',
    ],
    notes: [
      '工资薪金按累计预扣预缴：每月用「年初到本月累计」的应纳税所得额套七级累进，再减掉前面月份已预缴的税。',
      '下半年税额比上半年多通常是正常的：累计所得跨进更高档位后，累计税率上升，当月补扣会变多。',
      '专项附加扣除这里按月填（子女教育 2000/月/孩、赡养老人 3000/月、房贷利息 1000/月、租金 1500/1100/800/月、继续教育 400/月），单位按月申报才能扣。',
      '「截至上月累计应纳税所得额 / 已预缴」可在个人所得税 App「收入纳税明细」或工资条累计栏查到；只算单月就都填 0。',
    ],
    summary: '本月个税 ${Fmt.money(monthTax)} · 到手 ${Fmt.money(takeHome)}',
    warning: priorTaxable > 0 && priorTax <= 0 && cumulativeTax > 0
        ? '填了累计应纳税所得额但已预缴为 0，本月会把前面月份的税一次补扣 ${Fmt.money(cumulativeTax)}。'
        : (monthTax <= 0 && wage > 0 ? '本月不用预扣个税。' : null),
  );
}

/// 印花税
CalcResult computeStamp(CalcInput input) {
  final double amount = input.money('amount');
  final double item = input['item'];
  final bool half = input.flag('half');
  final bool securities = item == StampRules.items.length;

  final double rate = securities ? StampRules.securities : StampRules.items[item.toInt()].$2;
  final String name = securities ? '证券交易' : StampRules.items[item.toInt()].$1;
  final bool halfApplied = half && !securities;
  final double tax = amount * rate * (halfApplied ? StampRules.halfFactor : 1);

  return CalcResult(
    headline: '应缴印花税',
    headlineValue: tax,
    lines: [
      CalcLine('计税金额', amount),
      CalcLine('税率', rate, kind: CalcFieldKind.percent),
      CalcLine('应缴印花税', tax, emphasis: true),
    ],
    steps: [
      '税目：$name，税率 ${Fmt.percent(rate, decimals: 3)}',
      '应缴 = ${Fmt.money(amount)} × ${Fmt.percent(rate, decimals: 3)}${halfApplied ? ' × 50%（六税两费减半）' : ''} = ${Fmt.money(tax)}',
    ],
    notes: [
      '《印花税法》2022-07-01 起施行：买卖合同（原购销合同）0.3‰、租赁合同 1‰、借款合同 0.05‰、产权转移书据 0.5‰、营业账簿（实收资本）0.25‰。',
      '小规模纳税人、小型微利企业、个体工商户可减半，但证券交易印花税不参与减半。',
      securities ? '证券交易印花税按成交金额 1‰ 由出让方缴纳，本计算器不适用减半。' : '印花税按合同所列金额计征，未列金额的按市场价或执行价确定。',
    ],
    summary: '印花税 ${Fmt.money(tax)}',
  );
}

/// 利润测算
CalcResult computeProfit(CalcInput input) {
  final double revenue = input.money('revenue');
  final double qty = input.money('qty');
  final double purchase = input.money('purchase');
  final double shipping = input.money('shipping');
  final double commission = input.money('commission');
  final double promo = input.money('promo');
  final double rent = input.money('rent');
  final double payroll = input.money('payroll');
  final double otherFixed = input.money('otherFixed');
  final double vat = input.money('vat');
  final double surtax = input.money('surtax');
  final double incomeTax = input.money('incomeTax');

  final double variable = purchase + shipping + commission + promo;
  final double fixed = rent + payroll + otherFixed;
  final double gross = revenue - variable;
  final double operating = gross - fixed - surtax;
  final double net = operating - incomeTax;

  final double grossMargin = revenue > 0 ? gross / revenue : 0;
  final double netMargin = revenue > 0 ? net / revenue : 0;
  final double unitRevenue = qty > 0 ? revenue / qty : 0;
  final double unitVariable = qty > 0 ? variable / qty : 0;
  final double unitNet = qty > 0 ? net / qty : 0;
  final double totalCost = variable + fixed + vat + surtax + incomeTax;

  return CalcResult(
    headline: '净利润',
    headlineValue: net,
    lines: [
      CalcLine('不含税营业收入', revenue),
      CalcLine('变动成本合计', variable),
      CalcLine('固定成本合计', fixed),
      CalcLine('毛利', gross, emphasis: true),
      CalcLine('毛利率', grossMargin, kind: CalcFieldKind.percent),
      CalcLine('附加税费', surtax),
      CalcLine('营业利润', operating, emphasis: true),
      CalcLine('所得税', incomeTax),
      CalcLine('净利润', net, emphasis: true),
      CalcLine('净利率', netMargin, kind: CalcFieldKind.percent),
      CalcLine('成本合计（含税）', totalCost),
      CalcLine('单位售价', unitRevenue),
      CalcLine('单位变动成本', unitVariable),
      CalcLine('单位净利', unitNet, emphasis: true),
    ],
    steps: [
      '变动成本 = 进货 ${Fmt.money(purchase)} + 快递 ${Fmt.money(shipping)} + 平台佣金 ${Fmt.money(commission)} + 推广 ${Fmt.money(promo)} = ${Fmt.money(variable)}',
      '固定成本 = 房租 ${Fmt.money(rent)} + 工资 ${Fmt.money(payroll)} + 其他 ${Fmt.money(otherFixed)} = ${Fmt.money(fixed)}',
      '毛利 = 收入 ${Fmt.money(revenue)} - 变动成本 ${Fmt.money(variable)} = ${Fmt.money(gross)}（毛利率 ${Fmt.percent(grossMargin)}）',
      '营业利润 = 毛利 ${Fmt.money(gross)} - 固定成本 ${Fmt.money(fixed)} - 附加税费 ${Fmt.money(surtax)} = ${Fmt.money(operating)}',
      '净利润 = 营业利润 ${Fmt.money(operating)} - 所得税 ${Fmt.money(incomeTax)} = ${Fmt.money(net)}',
    ],
    notes: ['营业收入填不含税金额；若只有含税收入，先在「增值税」里换算。', '增值税是价外税，不计入成本，只影响现金流；附加税费与所得税才减利润。'],
    summary: '净利 ${Fmt.money(net)} · 净利率 ${Fmt.percent(netMargin)}',
    warning: revenue <= 0 ? '请填写营业收入。' : null,
  );
}

/// 盈亏平衡点
CalcResult computeBreakeven(CalcInput input) {
  final double fixed = input.money('fixed');
  final double price = input.money('price');
  final double variable = input.money('variable');
  final double expected = input.money('expected');

  final double unitMargin = price - variable;
  if (unitMargin <= 0) {
    return CalcResult(
      headline: '保本销量',
      headlineValue: 0,
      headlineKind: CalcFieldKind.count,
      lines: [
        CalcLine('固定成本', fixed),
        CalcLine('单位售价（不含税）', price),
        CalcLine('单位变动成本', variable),
        CalcLine('单位边际贡献', unitMargin, emphasis: true),
      ],
      steps: ['单位边际贡献 = 售价 ${Fmt.money(price)} - 单位变动成本 ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}'],
      notes: ['单位售价低于单位变动成本，卖得越多亏得越多，必须先提价或降成本。'],
      summary: '单位边际贡献为负，无保本点',
      warning: '每卖一件亏 ${Fmt.money(-unitMargin)}，不存在保本销量。',
    );
  }

  final double breakEvenQty = fixed / unitMargin;
  final double breakEvenRevenue = breakEvenQty * price;
  final double marginOfSafety = expected > 0 ? (expected - breakEvenQty) / expected : 0;
  final double expectedProfit = (expected * unitMargin) - fixed;

  return CalcResult(
    headline: '保本销量',
    headlineValue: breakEvenQty,
    headlineKind: CalcFieldKind.count,
    lines: [
      CalcLine('固定成本', fixed),
      CalcLine('单位售价（不含税）', price),
      CalcLine('单位变动成本', variable),
      CalcLine('单位边际贡献', unitMargin, emphasis: true),
      CalcLine('保本销量（件）', breakEvenQty, kind: CalcFieldKind.count, emphasis: true),
      CalcLine('保本营收', breakEvenRevenue, emphasis: true),
      if (expected > 0) CalcLine('预计销量', expected, kind: CalcFieldKind.count),
      if (expected > 0) CalcLine('安全边际率', marginOfSafety, kind: CalcFieldKind.percent),
      if (expected > 0) CalcLine('预计利润', expectedProfit, emphasis: true),
    ],
    steps: [
      '单位边际贡献 = ${Fmt.money(price)} - ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}',
      '保本销量 = 固定成本 ${Fmt.money(fixed)} ÷ ${Fmt.money(unitMargin)} = ${Fmt.count(breakEvenQty)} 件',
      '保本营收 = ${Fmt.count(breakEvenQty)} × ${Fmt.money(price)} = ${Fmt.money(breakEvenRevenue)}',
      if (expected > 0)
        '安全边际率 = (预计 ${Fmt.count(expected)} - 保本 ${Fmt.count(breakEvenQty)}) ÷ 预计 ${Fmt.count(expected)} = ${Fmt.percent(marginOfSafety)}',
    ],
    notes: ['保本点只算到「营业利润为零」，未含所得税；若要看税后保本，把所得税视作固定成本一起加进去。', '单位售价与单位变动成本要用同一口径（都含税或都不含税），否则结果会偏。'],
    summary: '保本 ${Fmt.count(breakEvenQty)} 件 / ${Fmt.money(breakEvenRevenue)}',
  );
}

/// 双方案对比
CalcResult computeCompare(CalcInput input) {
  final double priceA = input.money('priceA');
  final double qtyA = input.money('qtyA');
  final double varA = input.money('varA');
  final double fixedA = input.money('fixedA');
  final double burdenA = input.percent('burdenA');

  final double priceB = input.money('priceB');
  final double qtyB = input.money('qtyB');
  final double varB = input.money('varB');
  final double fixedB = input.money('fixedB');
  final double burdenB = input.percent('burdenB');

  final double revenueA = priceA * qtyA;
  final double revenueB = priceB * qtyB;
  final double profitA = (revenueA - varA * qtyA - fixedA) * (1 - burdenA);
  final double profitB = (revenueB - varB * qtyB - fixedB) * (1 - burdenB);
  final double diff = profitB - profitA;
  final String better = diff > 0 ? '方案 B' : (diff < 0 ? '方案 A' : '两者相同');

  return CalcResult(
    headline: '方案差额（B - A）',
    headlineValue: diff,
    lines: [
      CalcLine('方案 A 营收', revenueA),
      CalcLine('方案 A 净利', profitA, emphasis: true),
      CalcLine('方案 A 净利率', revenueA > 0 ? profitA / revenueA : 0, kind: CalcFieldKind.percent),
      CalcLine('方案 B 营收', revenueB),
      CalcLine('方案 B 净利', profitB, emphasis: true),
      CalcLine('方案 B 净利率', revenueB > 0 ? profitB / revenueB : 0, kind: CalcFieldKind.percent),
      CalcLine('差额（B - A）', diff, emphasis: true),
    ],
    steps: [
      '方案 A：营收 ${Fmt.money(priceA)} × ${Fmt.count(qtyA)} = ${Fmt.money(revenueA)}，净利 = (营收 - 变动 ${Fmt.money(varA * qtyA)} - 固定 ${Fmt.money(fixedA)}) × (1 - ${Fmt.percent(burdenA)}) = ${Fmt.money(profitA)}',
      '方案 B：营收 ${Fmt.money(priceB)} × ${Fmt.count(qtyB)} = ${Fmt.money(revenueB)}，净利 = (营收 - 变动 ${Fmt.money(varB * qtyB)} - 固定 ${Fmt.money(fixedB)}) × (1 - ${Fmt.percent(burdenB)}) = ${Fmt.money(profitB)}',
      '差额 = ${Fmt.money(profitB)} - ${Fmt.money(profitA)} = ${Fmt.money(diff)}，$better更优',
    ],
    notes: ['综合税负率用「总税额 ÷ 营收」估算；两套方案税率结构不同时，各自填自己的综合税负率更准。', '方案对比只看净利会漏掉现金流与周转，销量差异大时还要看占用资金。'],
    summary: '$better 多赚 ${Fmt.money(diff.abs())}',
    warning: diff.abs() < 1 ? '两个方案净利几乎相同。' : null,
  );
}

/// 劳务报酬（预扣预缴）
CalcResult computeLabor(CalcInput input) {
  final double income = input.money('income');
  final double times = input.money('times');

  final double taxable = income <= LaborRules.smallThreshold
      ? math.max(0, income - LaborRules.smallDeduction)
      : income * (1 - LaborRules.largeDeductionRate);
  final List<double> bracket = progressiveBracket(taxable, LaborRules.withholding);
  final double perTax = income > 0 ? math.max(0, taxable * bracket[1] - bracket[2]) : 0;
  final double totalTax = perTax * math.max(1, times);
  final double totalIncome = income * math.max(1, times);

  return CalcResult(
    headline: '全年预扣个税',
    headlineValue: totalTax,
    lines: [
      CalcLine('每次收入', income),
      CalcLine(
        '扣除额',
        income <= LaborRules.smallThreshold ? LaborRules.smallDeduction : income * LaborRules.largeDeductionRate,
      ),
      CalcLine('每次应纳税所得额', taxable),
      CalcLine('预扣率', income > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
      CalcLine('每次预扣税额', perTax, emphasis: true),
      CalcLine('次数（年）', times, kind: CalcFieldKind.count),
      CalcLine('全年收入', totalIncome),
      CalcLine('全年预扣税额', totalTax, emphasis: true),
      CalcLine('预扣后到手', totalIncome - totalTax),
    ],
    steps: [
      income <= LaborRules.smallThreshold
          ? '每次收入 ${Fmt.money(income)} ≤ 4000，扣除 800 元 → 应纳税所得额 ${Fmt.money(taxable)}'
          : '每次收入 ${Fmt.money(income)} > 4000，扣除 20% → 应纳税所得额 ${Fmt.money(taxable)}',
      '每次预扣 = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(perTax)}',
      '全年 = ${Fmt.money(perTax)} × ${Fmt.count(math.max(1, times))} 次 = ${Fmt.money(totalTax)}',
    ],
    notes: [
      '劳务报酬年度要并入综合所得汇算：预扣率（20%/30%/40%）通常高于最终适用税率，多数人会退税。',
      '每次收入 ≤ 4000 元减 800 元，超过 4000 元减 20%，是「每次」的规则。',
      '支付方按次预扣，同一个月多次取得的，按每次分别计算。',
    ],
    summary: '预扣 ${Fmt.money(totalTax)} · 到手 ${Fmt.money(totalIncome - totalTax)}',
  );
}

/// 反向：目标净利润 → 需要多少营收
CalcResult computeReverseProfit(CalcInput input) {
  final double target = input.money('target');
  final double margin = input.percent('margin');
  final double fixed = input.money('fixed');
  final double burden = input.percent('burden');

  if (margin <= 0) {
    return const CalcResult(
      headline: '所需营收',
      headlineValue: 0,
      lines: [],
      steps: [],
      notes: ['毛利率必须大于 0 才能倒推营收。'],
      summary: '毛利率为 0，无法倒推',
      warning: '毛利率填 0 或负数，无法倒推。',
    );
  }

  final double revenue = (target / math.max(0.0001, 1 - burden) + fixed) / margin;
  final double grossProfit = revenue * margin;
  final double tax = revenue * burden;

  return CalcResult(
    headline: '需要做到的营收',
    headlineValue: revenue,
    lines: [
      CalcLine('目标净利润', target),
      CalcLine('综合税负率', burden, kind: CalcFieldKind.percent),
      CalcLine('需要的税前利润', target / math.max(0.0001, 1 - burden)),
      CalcLine('固定成本', fixed),
      CalcLine('毛利率', margin, kind: CalcFieldKind.percent),
      CalcLine('所需营收（不含税）', revenue, emphasis: true),
      CalcLine('对应毛利', grossProfit),
      CalcLine('预计税额', tax),
    ],
    steps: [
      '税前利润 = 目标净利 ${Fmt.money(target)} ÷ (1 - ${Fmt.percent(burden)}) = ${Fmt.money(target / math.max(0.0001, 1 - burden))}',
      '所需营收 = (税前利润 + 固定成本 ${Fmt.money(fixed)}) ÷ 毛利率 ${Fmt.percent(margin)} = ${Fmt.money(revenue)}',
    ],
    notes: ['按「先扣税、再减固定成本」的顺序反推；若你的税是按利润比例缴，这个顺序才成立。', '结论是「至少要卖到这么多」，不是「卖这么多就一定能赚这么多」，还要看销量能不能做到。'],
    summary: '需营收 ${Fmt.money(revenue)}',
  );
}

/// 反向：目标到手 → 税前报价 / 含税开票额
CalcResult computeReverseQuote(CalcInput input) {
  final double target = input.money('target');
  final double vatRate = input.percent('vatRate');
  final double surtaxRate = input.percent('surtaxRate');
  final double incomeRate = input.percent('incomeRate');
  final double cost = input.money('cost');

  // 设含税报价 P，不含税 S = P/(1+r)
  // 净得 = S - 增值税 - 附加 - 所得税 = S(1 - r - r·a) - t(S - S·r·a - C)
  final double coefVat = 1 - vatRate - vatRate * surtaxRate;
  final double coefTax = incomeRate * (1 - vatRate * surtaxRate);
  final double denominator = coefVat - coefTax;

  if (denominator <= 0.0001) {
    return const CalcResult(
      headline: '含税报价',
      headlineValue: 0,
      lines: [],
      steps: [],
      notes: ['税率相加已超过 100%，任何报价都拿不到目标到手金额，请核对税率。'],
      summary: '税率组合不可行',
      warning: '税率组合使净得系数为负，无法反推。',
    );
  }

  final double salesEx = (target - incomeRate * cost) / denominator;
  final double quote = salesEx * (1 + vatRate);
  final double vat = salesEx * vatRate;
  final double surtax = vat * surtaxRate;
  final double profit = salesEx - surtax - cost;
  final double incomeTax = math.max(0, profit) * incomeRate;

  return CalcResult(
    headline: '需要开的含税报价',
    headlineValue: quote,
    lines: [
      CalcLine('目标到手金额', target),
      CalcLine('不含税报价', salesEx),
      CalcLine('增值税', vat),
      CalcLine('附加税费', surtax),
      CalcLine('成本（可扣除）', cost),
      CalcLine('所得税', incomeTax),
      CalcLine('含税开票金额', quote, emphasis: true),
      CalcLine('实际到手（校验）', target, emphasis: true),
    ],
    steps: [
      '不含税报价 = (目标到手 - 所得税率 × 成本) ÷ ((1 - 增值税率 - 增值税率×附加率) - 所得税率×(1 - 增值税率×附加率))',
      '= (${Fmt.money(target)} - ${Fmt.percent(incomeRate)} × ${Fmt.money(cost)}) ÷ ${denominator.toStringAsFixed(4)} = ${Fmt.money(salesEx)}',
      '含税报价 = 不含税 ${Fmt.money(salesEx)} × (1 + ${Fmt.percent(vatRate)}) = ${Fmt.money(quote)}',
    ],
    notes: ['这里把增值税按「无进项抵扣」全额计入，实际有进项时到手会更多，报价可以更低。', '报价与开票金额一致时，对方按含税价付款；若只付不含税价，需另行约定税额。'],
    summary: '报价 ${Fmt.money(quote)}',
  );
}

/// 反向：目标增值税税负率 → 需要多少进项
CalcResult computeReverseBurden(CalcInput input) {
  final double salesEx = input.money('salesEx');
  final double outRate = input.percent('outRate');
  final double targetBurden = input.percent('targetBurden');
  final double inRate = input.percent('inRate');

  final double outputTax = salesEx * outRate;
  final double targetTax = salesEx * targetBurden;
  final double needInputTax = outputTax - targetTax;

  if (needInputTax < 0) {
    return CalcResult(
      headline: '需要的进项税额',
      headlineValue: 0,
      lines: [CalcLine('销项税额', outputTax), CalcLine('目标税额', targetTax)],
      steps: ['销项 ${Fmt.money(outputTax)}，目标税额 ${Fmt.money(targetTax)}'],
      notes: ['目标税负率高于销项税率，不需要进项也达不到，请核对目标值。'],
      summary: '目标税负率高于销项税率，无法达成',
      warning: '目标税负率 ≥ 销项税率，缺进项反而不成立。',
    );
  }

  final double inputEx = inRate > 0 ? needInputTax / inRate : 0;
  final double inputInTax = inputEx * (1 + inRate);

  return CalcResult(
    headline: '需要的进项含税金额',
    headlineValue: inputInTax,
    lines: [
      CalcLine('不含税销售额', salesEx),
      CalcLine('销项税额', outputTax),
      CalcLine('目标应纳增值税', targetTax, emphasis: true),
      CalcLine('需要的进项税额', needInputTax, emphasis: true),
      CalcLine('对应不含税采购额', inputEx),
      CalcLine('对应含税采购额', inputInTax, emphasis: true),
      CalcLine('达成后的税负率', salesEx > 0 ? targetTax / salesEx : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      '销项 = ${Fmt.money(salesEx)} × ${Fmt.percent(outRate)} = ${Fmt.money(outputTax)}',
      '目标税额 = ${Fmt.money(salesEx)} × ${Fmt.percent(targetBurden)} = ${Fmt.money(targetTax)}',
      '需要进项税 = ${Fmt.money(outputTax)} - ${Fmt.money(targetTax)} = ${Fmt.money(needInputTax)}',
      '对应含税采购 = ${Fmt.money(needInputTax)} ÷ ${Fmt.percent(inRate)} × (1 + ${Fmt.percent(inRate)}) = ${Fmt.money(inputInTax)}',
    ],
    notes: ['进项必须取得合规的增值税专用发票等抵扣凭证，且用于应税项目，才能抵扣。', '为凑税负率而「找票」虚开进项属于违法行为，此处只做数学测算。'],
    summary: '需进项 ${Fmt.money(inputInTax)}',
  );
}
