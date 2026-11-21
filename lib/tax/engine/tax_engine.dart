import 'dart:math' as math;

import '../../i18n/app_language.dart';
import '../models/tax_models.dart';
import '../rules/tax_rules.dart';
import '../tax_i18n.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;
String _t(String zh) => taxTr(zh);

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
  final String periodZh = monthly ? '月' : '季';
  final String periodEn = monthly ? 'monthly' : 'quarterly';
  final String limitZh = monthly ? '月 10 万' : '季 30 万';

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
          ? _s(
              '销售额未超$periodZh度起征点，普通发票部分免税；但开具专用发票的部分不免税，需按征收率缴税。',
              'Sales are within the $periodEn threshold, so the part on ordinary invoices is exempt; the part on special invoices is not, and is taxed at the levy rate.')
          : _s(
              '销售额未超$limitZh起征点，全部免征增值税。',
              'Sales are within the $periodEn threshold, so no VAT is due.'),
    );
  }

  final double tax = salesEx * levyRate;
  return VatOutcome(
    salesExTax: salesEx,
    outputTax: tax,
    inputTax: 0,
    payable: tax,
    effectiveRate: salesEx > 0 ? tax / salesEx : 0,
    note: salesEx <= 0
        ? _s('请填写含税销售额。', 'Enter the sales amount including tax.')
        : _s('销售额已超过起征点，全额按征收率计税。',
            'Sales exceed the threshold, so the whole amount is taxed at the levy rate.'),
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
      note: _s('进项税额大于销项税额，本期不用缴税，差额 ${Fmt.money(carry)} 结转下期留抵。',
          'Input VAT exceeds output VAT, so nothing is payable this period; ${Fmt.money(carry)} is carried forward as a credit.'),
    );
  }

  return VatOutcome(
    salesExTax: salesEx,
    outputTax: outputTax,
    inputTax: inputTax,
    payable: payable,
    effectiveRate: salesEx > 0 ? payable / salesEx : 0,
    note: _s('应纳增值税 = 销项税额 - 进项税额（进项须取得合规抵扣凭证）。',
        'VAT payable = output VAT minus input VAT (input VAT needs valid deduction vouchers).'),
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
  String taxLabel = _s('企业所得税', 'Corporate income tax');
  String taxNote = '';

  if (subject == 2) {
    // 个体工商户 / 个人独资：经营所得，业主可减除 6 万元费用
    taxLabel = _s('经营所得个税', 'Business income tax');
    final double afterDeduction = math.max(0, profitBeforeTax - BusinessIncomeRules.annualDeduction);
    taxableBase = afterDeduction;
    incomeTax = progressiveTax(afterDeduction, BusinessIncomeRules.brackets);
    final List<double> bracket = progressiveBracket(afterDeduction, BusinessIncomeRules.brackets);
    taxNote = afterDeduction <= 0
        ? _s('经营所得不足起征，无需缴纳个人所得税。',
            'Business income is below the threshold, so no individual income tax is due.')
        : _s('适用 ${Fmt.percent(bracket[1])} 档，速算扣除 ${Fmt.money(bracket[2])}，已减除业主费用 6 万元。',
            'Applies the ${Fmt.percent(bracket[1])} bracket with a quick deduction of ${Fmt.money(bracket[2])}; the owner deduction of 60,000 has been applied.');
  } else if (subject == 0) {
    if (taxableBase <= CitRules.smallMicroCap) {
      incomeTax = taxableBase * CitRules.smallMicroEffective;
      taxNote = _s('符合小型微利企业条件：减按 25% 计入应纳税所得额，按 20% 税率，实际税负 5%。',
          'Qualifies as a small low-profit enterprise: 25% of taxable income is counted and taxed at 20%, an effective 5%.');
    } else {
      incomeTax = taxableBase * CitRules.standard;
      taxNote = _s('应纳税所得额超过 300 万元，不再符合小型微利企业条件，全额按 25% 计税。',
          'Taxable income exceeds 3 million, so the small low-profit treatment no longer applies and the whole amount is taxed at 25%.');
    }
  } else {
    incomeTax = taxableBase * CitRules.standard;
    taxNote = _s('按 25% 法定税率计算。', 'Calculated at the statutory rate of 25%.');
  }

  final double totalTax = vat.payable + surtax.total + incomeTax;
  final double netProfit = profitBeforeTax - incomeTax;
  final double netMargin = vat.salesExTax > 0 ? netProfit / vat.salesExTax : 0;
  final double burden = vat.salesExTax > 0 ? totalTax / vat.salesExTax : 0;

  final List<CalcLine> lines = [
    CalcLine(_s('不含税销售额', 'Sales excl. tax'), vat.salesExTax),
    CalcLine(_s('其中：销项税额', 'Of which: output VAT'), vat.outputTax),
    CalcLine(_s('其中：进项税额', 'Of which: input VAT'), vat.inputTax),
    CalcLine(_s('应纳增值税', 'VAT payable'), vat.payable, emphasis: true),
    if (vat.creditCarry > 0) CalcLine(_s('期末留抵税额', 'Closing input VAT credit'), vat.creditCarry),
    CalcLine(_s('城建税', 'Urban construction tax'), surtax.cityTax),
    CalcLine(_s('教育费附加', 'Education surcharge'), surtax.education),
    CalcLine(_s('地方教育附加', 'Local education surcharge'), surtax.localEducation),
    CalcLine(_s('附加税费合计', 'Surtaxes total'), surtax.total),
    CalcLine(_s('成本费用（不含税）', 'Costs (excl. tax)'), cost),
    CalcLine(_s('利润总额', 'Profit before tax'), profitBeforeTax, emphasis: true),
    CalcLine(taxLabel, incomeTax),
    CalcLine(_s('净利润', 'Net profit'), netProfit, emphasis: true),
    CalcLine(_s('净利率', 'Net margin'), netMargin, kind: CalcFieldKind.percent),
    CalcLine(_s('综合税负率', 'Overall tax burden'), burden, kind: CalcFieldKind.percent),
  ];

  final List<String> steps = _en
      ? <String>[
          general
              ? 'Output VAT = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kOutRate))}) × ${Fmt.percent(input.percent(kOutRate))} = ${Fmt.money(vat.outputTax)}'
              : 'Sales excl. tax = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kLevy))}) = ${Fmt.money(vat.salesExTax)}',
          general
              ? 'Input VAT = ${Fmt.money(input.money(kPurchase))} ÷ (1 + ${Fmt.percent(input.percent(kInRate))}) × ${Fmt.percent(input.percent(kInRate))} = ${Fmt.money(vat.inputTax)}'
              : 'VAT due = ${Fmt.money(vat.salesExTax)} × ${Fmt.percent(input.percent(kLevy))} = ${Fmt.money(vat.payable)}',
          general
              ? 'VAT payable = output ${Fmt.money(vat.outputTax)} - input ${Fmt.money(vat.inputTax)} = ${Fmt.money(vat.payable)}'
              : 'Surtax base = VAT payable ${Fmt.money(vat.payable)}',
          'Surtaxes = ${Fmt.money(surtax.base)} × (${Fmt.percent(input.percent(kCityRate))} + 3% + 2%)${surtax.halfApplied ? ' × 50% (six taxes and two fees halved)' : ''} = ${Fmt.money(surtax.total)}',
          'Profit before tax = sales ${Fmt.money(vat.salesExTax)} - costs ${Fmt.money(cost)} - surtaxes ${Fmt.money(surtax.total)} = ${Fmt.money(profitBeforeTax)}',
          '$taxLabel = ${Fmt.money(taxableBase)} × applicable rate = ${Fmt.money(incomeTax)}',
          'Net profit = profit before tax ${Fmt.money(profitBeforeTax)} - income tax ${Fmt.money(incomeTax)} = ${Fmt.money(netProfit)}',
        ]
      : <String>[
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
    _s('增值税为价外税，不进利润表；附加税费与所得税才在利润里扣除。',
        'VAT is a tax on top of the price and stays out of the profit statement; only surtaxes and income tax reduce profit.'),
  ];

  return CalcResult(
    headline: _s('净利润', 'Net profit'),
    headlineValue: netProfit,
    lines: lines,
    steps: steps,
    notes: notes,
    summary: _s('净利 ${Fmt.money(netProfit)} · 税负 ${Fmt.percent(burden)}',
        'Net ${Fmt.money(netProfit)} · burden ${Fmt.percent(burden)}'),
    warning: subject == 0 && taxableBase > CitRules.smallMicroCap
        ? _s('应纳税所得额超过 300 万元，小微企业优惠失效，所得税跳到 25%。',
            'Taxable income exceeds 3 million, so the small low-profit relief no longer applies and income tax jumps to 25%.')
        : null,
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
    CalcLine(_t('不含税销售额'), vat.salesExTax),
    CalcLine(_t('销项税额'), vat.outputTax),
    CalcLine(_t('进项税额'), vat.inputTax),
    CalcLine(_t('应纳增值税'), vat.payable, emphasis: true),
    if (vat.creditCarry > 0) CalcLine(_t('结转下期留抵'), vat.creditCarry),
    if (vat.exemptSales > 0) CalcLine(_t('免税销售额'), vat.exemptSales),
    CalcLine(_t('增值税税负率'), vat.effectiveRate, kind: CalcFieldKind.percent),
  ];

  final List<String> steps = general
      ? [
          _s('销项 = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kOutRate))}) × ${Fmt.percent(input.percent(kOutRate))} = ${Fmt.money(vat.outputTax)}',
              'Output = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kOutRate))}) × ${Fmt.percent(input.percent(kOutRate))} = ${Fmt.money(vat.outputTax)}'),
          _s('进项 = ${Fmt.money(input.money(kPurchase))} ÷ (1 + ${Fmt.percent(input.percent(kInRate))}) × ${Fmt.percent(input.percent(kInRate))} = ${Fmt.money(vat.inputTax)}',
              'Input = ${Fmt.money(input.money(kPurchase))} ÷ (1 + ${Fmt.percent(input.percent(kInRate))}) × ${Fmt.percent(input.percent(kInRate))} = ${Fmt.money(vat.inputTax)}'),
          _s('应纳 = ${Fmt.money(vat.outputTax)} - ${Fmt.money(vat.inputTax)} = ${Fmt.money(vat.payable)}',
              'Payable = ${Fmt.money(vat.outputTax)} - ${Fmt.money(vat.inputTax)} = ${Fmt.money(vat.payable)}'),
        ]
      : [
          _s('不含税销售额 = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kLevy))}) = ${Fmt.money(vat.salesExTax)}',
              'Sales excl. tax = ${Fmt.money(sales)} ÷ (1 + ${Fmt.percent(input.percent(kLevy))}) = ${Fmt.money(vat.salesExTax)}'),
          _s('应纳 = ${Fmt.money(vat.salesExTax)} × ${Fmt.percent(input.percent(kLevy))} = ${Fmt.money(vat.payable)}',
              'Payable = ${Fmt.money(vat.salesExTax)} × ${Fmt.percent(input.percent(kLevy))} = ${Fmt.money(vat.payable)}'),
        ];

  return CalcResult(
    headline: _t('应纳增值税'),
    headlineValue: vat.payable,
    lines: lines,
    steps: steps,
    notes: [
      if (vat.note.isNotEmpty) vat.note,
      _s('小规模纳税人销售、出租不动产或转让土地使用权不适用 1% 减按，仍按 5%。',
          'Small-scale taxpayers still pay 5% when selling or leasing real estate or transferring land-use rights; the 1% reduction does not apply.'),
      _s('销售额是否超起征点，按不含税销售额判断，且专票销售额要计入。',
          'The threshold is judged on sales excluding tax, and sales on special invoices count towards it.'),
    ],
    summary: _s('增值税 ${Fmt.money(vat.payable)} · 税负 ${Fmt.percent(vat.effectiveRate)}',
        'VAT ${Fmt.money(vat.payable)} · burden ${Fmt.percent(vat.effectiveRate)}'),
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
    headline: _t('附加税费合计'),
    headlineValue: s.total,
    lines: [
      CalcLine(_t('计税依据（增值税 + 消费税）'), s.base),
      CalcLine(_t('城市维护建设税'), s.cityTax),
      CalcLine(_t('教育费附加'), s.education),
      CalcLine(_t('地方教育附加'), s.localEducation),
      CalcLine(_t('合计'), s.total, emphasis: true),
      CalcLine(_t('占计税依据比例'), s.base > 0 ? s.total / s.base : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      _s('计税依据 = 增值税 ${Fmt.money(vat)} + 消费税 ${Fmt.money(consumption)} = ${Fmt.money(s.base)}',
          'Tax base = VAT ${Fmt.money(vat)} + consumption tax ${Fmt.money(consumption)} = ${Fmt.money(s.base)}'),
      _s('城建税 = ${Fmt.money(s.base)} × ${Fmt.percent(input.percent('cityRate'))}${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.cityTax)}',
          'Construction tax = ${Fmt.money(s.base)} × ${Fmt.percent(input.percent('cityRate'))}${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.cityTax)}'),
      _s('教育费附加 = ${Fmt.money(s.base)} × 3%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.education)}',
          'Education surcharge = ${Fmt.money(s.base)} × 3%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.education)}'),
      _s('地方教育附加 = ${Fmt.money(s.base)} × 2%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.localEducation)}',
          'Local education surcharge = ${Fmt.money(s.base)} × 2%${s.halfApplied ? ' × 50%' : ''} = ${Fmt.money(s.localEducation)}'),
    ],
    notes: [
      s.halfApplied
          ? _s('已按「六税两费」减半：适用于增值税小规模纳税人、小型微利企业和个体工商户，政策执行至 2027-12-31。',
              'Halved under the six taxes and two fees policy: available to small-scale VAT taxpayers, small low-profit firms and sole traders until 2027-12-31.')
          : _s('未享受减半时按全额计算；小规模纳税人、小微企业与个体工商户可减半。',
              'Calculated in full when the reduction is not taken; small-scale taxpayers, small low-profit firms and sole traders can halve it.'),
      _s('附加税费以实际缴纳的增值税、消费税为计税依据，增值税免税时无需缴纳附加。',
          'Surtaxes are based on the VAT and consumption tax actually paid; when VAT is exempt, no surtaxes are due.'),
    ],
    summary: _s('附加税费 ${Fmt.money(s.total)}', 'Surtaxes ${Fmt.money(s.total)}'),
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
    note = _s('高新技术企业适用 15% 优惠税率（须取得高新资格）。',
        'High-tech firms pay the reduced 15% rate (high-tech status required).');
  } else if (type == 0) {
    if (taxable <= CitRules.smallMicroCap) {
      tax = taxable * CitRules.smallMicroEffective;
      note = _s('小型微利企业：减按 25% 计入应纳税所得额、按 20% 税率，实际 5%（应纳税所得额 ≤ 300 万元）。',
          'Small low-profit firm: 25% of taxable income is counted and taxed at 20%, an effective 5% (taxable income up to 3 million).');
    } else {
      tax = taxable * CitRules.standard;
      note = _s('应纳税所得额超过 300 万元，全额按 25% 计税。',
          'Taxable income exceeds 3 million, so the whole amount is taxed at 25%.');
    }
  } else {
    tax = taxable * CitRules.standard;
    note = _s('按 25% 法定税率计算。', 'Calculated at the statutory rate of 25%.');
  }

  return CalcResult(
    headline: _t('应纳企业所得税'),
    headlineValue: tax,
    lines: [
      CalcLine(_t('会计利润'), accountingProfit),
      CalcLine(_t('纳税调整增加额'), adjust),
      CalcLine(_t('弥补以前年度亏损'), carry),
      CalcLine(_t('应纳税所得额'), taxable, emphasis: true),
      CalcLine(
        _t('适用税率'),
        type == 2
            ? CitRules.highTech
            : (type == 0 && taxable <= CitRules.smallMicroCap ? CitRules.smallMicroEffective : CitRules.standard),
        kind: CalcFieldKind.percent,
      ),
      CalcLine(_t('应纳企业所得税'), tax, emphasis: true),
      CalcLine(_t('税后利润'), accountingProfit - tax),
      CalcLine(_t('实际税负'), revenue > 0 ? tax / revenue : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      _s('会计利润 = 收入 ${Fmt.money(revenue)} - 成本费用 ${Fmt.money(cost)} = ${Fmt.money(accountingProfit)}',
          'Accounting profit = income ${Fmt.money(revenue)} - costs ${Fmt.money(cost)} = ${Fmt.money(accountingProfit)}'),
      _s('应纳税所得额 = ${Fmt.money(accountingProfit)} + 调整 ${Fmt.money(adjust)} - 弥补亏损 ${Fmt.money(carry)} = ${Fmt.money(taxable)}',
          'Taxable income = ${Fmt.money(accountingProfit)} + adjustments ${Fmt.money(adjust)} - loss offset ${Fmt.money(carry)} = ${Fmt.money(taxable)}'),
      _s('应纳所得税 = ${Fmt.money(taxable)} × 适用税率 = ${Fmt.money(tax)}',
          'Tax payable = ${Fmt.money(taxable)} × applicable rate = ${Fmt.money(tax)}'),
    ],
    notes: [
      note,
      _s('小微企业还须同时满足：从业人数 ≤ 300 人、资产总额 ≤ 5000 万元、从事国家非限制和禁止行业。',
          'Small low-profit status also requires no more than 300 employees, total assets up to 50 million, and a business not restricted or prohibited by the state.'),
    ],
    summary: _s('所得税 ${Fmt.money(tax)}', 'Income tax ${Fmt.money(tax)}'),
    warning: type == 0 && taxable > CitRules.smallMicroCap
        ? _s('超过 300 万元，小微优惠失效，税率跳到 25%。',
            'Above 3 million the small low-profit relief no longer applies and the rate jumps to 25%.')
        : null,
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
    headline: _t('应纳经营所得个税'),
    headlineValue: tax,
    lines: [
      CalcLine(_t('收入总额'), revenue),
      CalcLine(_t('成本费用'), cost),
      CalcLine(_t('损失'), loss),
      if (deductOwner) CalcLine(_t('业主减除费用'), BusinessIncomeRules.annualDeduction),
      CalcLine(_t('应纳税所得额'), taxable, emphasis: true),
      CalcLine(_t('适用税率'), taxable > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
      CalcLine(_t('速算扣除数'), bracket[2]),
      CalcLine(_t('应纳个人所得税'), tax, emphasis: true),
      CalcLine(_t('税后所得'), beforeOwner - tax),
    ],
    steps: [
      _s('应纳税所得额 = 收入 ${Fmt.money(revenue)} - 成本 ${Fmt.money(cost)} - 损失 ${Fmt.money(loss)}${deductOwner ? ' - 业主费用 ${Fmt.money(BusinessIncomeRules.annualDeduction)}' : ''} = ${Fmt.money(taxable)}',
          'Taxable income = income ${Fmt.money(revenue)} - costs ${Fmt.money(cost)} - losses ${Fmt.money(loss)}${deductOwner ? ' - owner allowance ${Fmt.money(BusinessIncomeRules.annualDeduction)}' : ''} = ${Fmt.money(taxable)}'),
      _s('应纳个税 = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(tax)}',
          'Tax = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(tax)}'),
    ],
    notes: [
      _s('经营所得五级超额累进：不超过 3 万 5%、3–9 万 10%、9–30 万 20%、30–50 万 30%、超过 50 万 35%。',
          'Business income uses five progressive brackets: up to 30,000 at 5%, 30,000–90,000 at 10%, 90,000–300,000 at 20%, 300,000–500,000 at 30%, and above 500,000 at 35%.'),
      _s('业主本人若没有综合所得，才能扣除每年 6 万元费用；同时有工资的不能重复扣。',
          'The owner can deduct the 60,000 annual allowance only without consolidated income elsewhere; it cannot be claimed twice alongside a salary.'),
    ],
    summary: _s('经营所得个税 ${Fmt.money(tax)}', 'Business income tax ${Fmt.money(tax)}'),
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
    headline: bestTax == 0 ? _t('全年应缴个税') : _t('全年个税（较优方案）'),
    headlineValue: bestTax,
    lines: [
      CalcLine(_t('全年工资收入'), wage),
      CalcLine(_t('全年三险一金（个人）'), insurance),
      CalcLine(_t('专项附加扣除（全年）'), additional),
      CalcLine(_t('扣除合计（含 6 万基本减除）'), deductions),
      CalcLine(_t('综合所得应纳税所得额'), taxableSalary),
      CalcLine(_t('工资部分个税'), salaryTax, emphasis: true),
      if (bonus > 0) CalcLine(_t('年终奖（单独计税）'), bonusTaxSeparate),
      if (bonus > 0) CalcLine(_t('年终奖（并入综合所得）'), mergedTax - salaryTax),
      if (bonus > 0) CalcLine(_t('单独计税合计'), salaryTax + bonusTaxSeparate),
      if (bonus > 0) CalcLine(_t('合并计税合计'), mergedTax),
      CalcLine(_t('全年个税合计'), bestTax, emphasis: true),
      CalcLine(_t('税后到手'), afterTax, emphasis: true),
      CalcLine(_t('实际税负'), effectiveRate, kind: CalcFieldKind.percent),
    ],
    steps: [
      _s('应纳税所得额 = 工资 ${Fmt.money(wage)} - 基本减除 6 万 - 三险一金 ${Fmt.money(insurance)} - 专项附加 ${Fmt.money(additional)} = ${Fmt.money(taxableSalary)}',
          'Taxable income = salary ${Fmt.money(wage)} - 60,000 basic allowance - insurance ${Fmt.money(insurance)} - special deductions ${Fmt.money(additional)} = ${Fmt.money(taxableSalary)}'),
      _s('工资个税 = ${Fmt.money(taxableSalary)} × 适用税率 - 速算扣除 = ${Fmt.money(salaryTax)}',
          'Tax on salary = ${Fmt.money(taxableSalary)} × applicable rate - quick deduction = ${Fmt.money(salaryTax)}'),
      if (bonus > 0)
        _s('年终奖单独：${Fmt.money(bonus)} ÷ 12 = ${Fmt.money(monthlyAvg)}，落 ${Fmt.percent(bonusBracket[1])} 档，税额 = ${Fmt.money(bonus)} × ${Fmt.percent(bonusBracket[1])} - ${Fmt.money(bonusBracket[2])} = ${Fmt.money(bonusTaxSeparate)}',
            'Bonus, separate: ${Fmt.money(bonus)} ÷ 12 = ${Fmt.money(monthlyAvg)}, falling in the ${Fmt.percent(bonusBracket[1])} bracket; tax = ${Fmt.money(bonus)} × ${Fmt.percent(bonusBracket[1])} - ${Fmt.money(bonusBracket[2])} = ${Fmt.money(bonusTaxSeparate)}'),
      if (bonus > 0)
        _s('年终奖合并：应纳税所得额变成 ${Fmt.money(taxableMerged)}，全年个税 ${Fmt.money(mergedTax)}',
            'Bonus, merged: taxable income becomes ${Fmt.money(taxableMerged)}, annual tax ${Fmt.money(mergedTax)}'),
      if (bonus > 0)
        _s('对比：单独 ${Fmt.money(salaryTax + bonusTaxSeparate)} vs 合并 ${Fmt.money(mergedTax)} → 选${separateBetter ? '单独计税' : '合并计税'}，少缴 ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}',
            'Comparison: separate ${Fmt.money(salaryTax + bonusTaxSeparate)} vs merged ${Fmt.money(mergedTax)} → choose ${separateBetter ? 'separate taxation' : 'merged taxation'}, saving ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}'),
    ],
    notes: [
      _s('专项附加扣除标准（2023 年起）：子女教育 2000/月/孩、3 岁以下婴幼儿照护 2000/月/孩、赡养老人 3000/月（独生子女）、住房贷款利息 1000/月、住房租金 1500/1100/800/月、继续教育 400/月、大病医疗年度限额 8 万。',
          'Special deduction standards (from 2023): 2,000 a month per child for education or care of a child under three, 3,000 a month for elderly care (only child), 1,000 a month for housing loan interest, 1,500/1,100/800 a month for rent, 400 a month for continuing education, and an annual cap of 80,000 for serious illness.'),
      _s('年终奖单独计税政策执行至 2027-12-31；一个纳税年度内只能对一笔年终奖单独计税。',
          'Separate taxation of the year-end bonus runs until 2027-12-31, and only one bonus per tax year can use it.'),
      _s('年终奖处在档位临界点（如 3.6 万、14.4 万附近）时，多发一元可能多缴上千元，值得单独测算。',
          'Near a bracket edge (around 36,000 or 144,000) one extra yuan of bonus can cost over a thousand in tax, so it is worth testing separately.'),
    ],
    summary: _s('个税 ${Fmt.money(bestTax)} · 到手 ${Fmt.money(afterTax)}',
        'Tax ${Fmt.money(bestTax)} · take-home ${Fmt.money(afterTax)}'),
    warning: bonus > 0 && (salaryTax + bonusTaxSeparate) != mergedTax
        ? _s('两种计税方式差额 ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}，已按较优方案给出结果。',
            'The two methods differ by ${Fmt.money((salaryTax + bonusTaxSeparate - mergedTax).abs())}; the better option is shown.')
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
    headline: _t('本月应扣个税'),
    headlineValue: monthTax,
    lines: [
      CalcLine(_t('本月工资收入（税前）'), wage),
      CalcLine(_t('本月三险一金（个人）'), insurance),
      CalcLine(_t('专项附加扣除（本月）'), additional),
      CalcLine(_t('其他扣除（本月）'), other),
      CalcLine(_t('本月扣除合计（含 5,000 基本减除）'), monthDeduction),
      CalcLine(_t('本月应纳税所得额'), monthTaxable),
      CalcLine(_t('截至本月累计应纳税所得额'), cumulativeTaxable, emphasis: true),
      CalcLine(_t('累计应纳税额'), cumulativeTax),
      CalcLine(_t('截至上月已预缴税额'), priorTax),
      CalcLine(_t('本月应扣个税'), monthTax, emphasis: true),
      CalcLine(_t('本月到手（工资 - 三险一金 - 个税）'), takeHome, emphasis: true),
      CalcLine(_t('本月个税占工资'), actualRate, kind: CalcFieldKind.percent),
      CalcLine(_t('累计适用税率'), cumulativeTaxable > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      _s('本月应纳税所得额 = 工资 ${Fmt.money(wage)} - 基本减除 ${Fmt.money(basic)} - 三险一金 ${Fmt.money(insurance)} - 专项附加 ${Fmt.money(additional)} - 其他 ${Fmt.money(other)} = ${Fmt.money(monthTaxable)}',
          'Taxable income this month = salary ${Fmt.money(wage)} - basic allowance ${Fmt.money(basic)} - insurance ${Fmt.money(insurance)} - special deductions ${Fmt.money(additional)} - other ${Fmt.money(other)} = ${Fmt.money(monthTaxable)}'),
      _s('累计应纳税所得额 = 截至上月 ${Fmt.money(priorTaxable)} + 本月 ${Fmt.money(monthTaxable)} = ${Fmt.money(cumulativeTaxable)}',
          'Cumulative taxable income = to last month ${Fmt.money(priorTaxable)} + this month ${Fmt.money(monthTaxable)} = ${Fmt.money(cumulativeTaxable)}'),
      _s('累计应纳税额 = ${Fmt.money(cumulativeTaxable)} × ${Fmt.percent(cumulativeTaxable > 0 ? bracket[1] : 0)} - ${Fmt.money(bracket[2])} = ${Fmt.money(cumulativeTax)}',
          'Cumulative tax due = ${Fmt.money(cumulativeTaxable)} × ${Fmt.percent(cumulativeTaxable > 0 ? bracket[1] : 0)} - ${Fmt.money(bracket[2])} = ${Fmt.money(cumulativeTax)}'),
      _s('本月应扣 = 累计 ${Fmt.money(cumulativeTax)} - 已预缴 ${Fmt.money(priorTax)} = ${Fmt.money(monthTax)}',
          'Withhold this month = cumulative ${Fmt.money(cumulativeTax)} - already withheld ${Fmt.money(priorTax)} = ${Fmt.money(monthTax)}'),
      _s('本月到手 = 工资 ${Fmt.money(wage)} - 三险一金 ${Fmt.money(insurance)} - 个税 ${Fmt.money(monthTax)} = ${Fmt.money(takeHome)}',
          'Take-home this month = salary ${Fmt.money(wage)} - insurance ${Fmt.money(insurance)} - tax ${Fmt.money(monthTax)} = ${Fmt.money(takeHome)}'),
    ],
    notes: [
      _s('工资薪金按累计预扣预缴：每月用「年初到本月累计」的应纳税所得额套七级累进，再减掉前面月份已预缴的税。',
          'Salary uses cumulative withholding: each month the taxable income from the start of the year is run through the seven brackets, then tax already withheld in earlier months is subtracted.'),
      _s('下半年税额比上半年多通常是正常的：累计所得跨进更高档位后，累计税率上升，当月补扣会变多。',
          'A higher tax in the second half is normal: once cumulative income crosses into a higher bracket the rate rises and the monthly top-up grows.'),
      _s('专项附加扣除这里按月填（子女教育 2000/月/孩、赡养老人 3000/月、房贷利息 1000/月、租金 1500/1100/800/月、继续教育 400/月），单位按月申报才能扣。',
          'Special deductions are entered monthly here (2,000 per child for education, 3,000 for elderly care, 1,000 for loan interest, 1,500/1,100/800 for rent, 400 for continuing education) and can only be claimed if your employer files them monthly.'),
      _s('「截至上月累计应纳税所得额 / 已预缴」可在个人所得税 App「收入纳税明细」或工资条累计栏查到；只算单月就都填 0。',
          'Cumulative income and tax withheld to last month are in the Income Tax app under income details or on your payslip; enter 0 for both to compute a single month.'),
    ],
    summary: _s('本月个税 ${Fmt.money(monthTax)} · 到手 ${Fmt.money(takeHome)}',
        'Tax this month ${Fmt.money(monthTax)} · take-home ${Fmt.money(takeHome)}'),
    warning: priorTaxable > 0 && priorTax <= 0 && cumulativeTax > 0
        ? _s('填了累计应纳税所得额但已预缴为 0，本月会把前面月份的税一次补扣 ${Fmt.money(cumulativeTax)}。',
            'Cumulative income is filled in but nothing has been withheld, so this month catches up ${Fmt.money(cumulativeTax)} for earlier months.')
        : (monthTax <= 0 && wage > 0 ? _s('本月不用预扣个税。', 'No income tax is withheld this month.') : null),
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
    headline: _t('应缴印花税'),
    headlineValue: tax,
    lines: [
      CalcLine(_t('计税金额'), amount),
      CalcLine(_t('税率'), rate, kind: CalcFieldKind.percent),
      CalcLine(_t('应缴印花税'), tax, emphasis: true),
    ],
    steps: [
      _s('税目：$name，税率 ${Fmt.percent(rate, decimals: 3)}',
          'Item: ${_t(name)}, rate ${Fmt.percent(rate, decimals: 3)}'),
      _s('应缴 = ${Fmt.money(amount)} × ${Fmt.percent(rate, decimals: 3)}${halfApplied ? ' × 50%（六税两费减半）' : ''} = ${Fmt.money(tax)}',
          'Payable = ${Fmt.money(amount)} × ${Fmt.percent(rate, decimals: 3)}${halfApplied ? ' × 50% (six taxes and two fees halved)' : ''} = ${Fmt.money(tax)}'),
    ],
    notes: [
      _s('《印花税法》2022-07-01 起施行：买卖合同（原购销合同）0.3‰、租赁合同 1‰、借款合同 0.05‰、产权转移书据 0.5‰、营业账簿（实收资本）0.25‰。',
          'The Stamp Duty Law took effect on 2022-07-01: 0.3‰ on sales contracts, 1‰ on leases, 0.05‰ on loans, 0.5‰ on transfers of title, 0.25‰ on capital ledgers.'),
      _s('小规模纳税人、小型微利企业、个体工商户可减半，但证券交易印花税不参与减半。',
          'Small-scale taxpayers, small low-profit firms and sole traders can halve it, but securities trading does not qualify.'),
      securities
          ? _s('证券交易印花税按成交金额 1‰ 由出让方缴纳，本计算器不适用减半。',
              'Securities stamp duty is 1‰ of the traded amount, paid by the seller; the halving does not apply here.')
          : _s('印花税按合同所列金额计征，未列金额的按市场价或执行价确定。',
              'Stamp duty is charged on the amount stated in the contract; when none is stated, the market or execution price applies.'),
    ],
    summary: _s('印花税 ${Fmt.money(tax)}', 'Stamp duty ${Fmt.money(tax)}'),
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
    headline: _t('净利润'),
    headlineValue: net,
    lines: [
      CalcLine(_t('不含税营业收入'), revenue),
      CalcLine(_t('变动成本合计'), variable),
      CalcLine(_t('固定成本合计'), fixed),
      CalcLine(_t('毛利'), gross, emphasis: true),
      CalcLine(_t('毛利率'), grossMargin, kind: CalcFieldKind.percent),
      CalcLine(_t('附加税费'), surtax),
      CalcLine(_t('营业利润'), operating, emphasis: true),
      CalcLine(_t('所得税'), incomeTax),
      CalcLine(_t('净利润'), net, emphasis: true),
      CalcLine(_t('净利率'), netMargin, kind: CalcFieldKind.percent),
      CalcLine(_t('成本合计（含税）'), totalCost),
      CalcLine(_t('单位售价'), unitRevenue),
      CalcLine(_t('单位变动成本'), unitVariable),
      CalcLine(_t('单位净利'), unitNet, emphasis: true),
    ],
    steps: [
      _s('变动成本 = 进货 ${Fmt.money(purchase)} + 快递 ${Fmt.money(shipping)} + 平台佣金 ${Fmt.money(commission)} + 推广 ${Fmt.money(promo)} = ${Fmt.money(variable)}',
          'Variable costs = purchases ${Fmt.money(purchase)} + shipping ${Fmt.money(shipping)} + commission ${Fmt.money(commission)} + promotion ${Fmt.money(promo)} = ${Fmt.money(variable)}'),
      _s('固定成本 = 房租 ${Fmt.money(rent)} + 工资 ${Fmt.money(payroll)} + 其他 ${Fmt.money(otherFixed)} = ${Fmt.money(fixed)}',
          'Fixed costs = rent ${Fmt.money(rent)} + payroll ${Fmt.money(payroll)} + other ${Fmt.money(otherFixed)} = ${Fmt.money(fixed)}'),
      _s('毛利 = 收入 ${Fmt.money(revenue)} - 变动成本 ${Fmt.money(variable)} = ${Fmt.money(gross)}（毛利率 ${Fmt.percent(grossMargin)}）',
          'Gross profit = revenue ${Fmt.money(revenue)} - variable costs ${Fmt.money(variable)} = ${Fmt.money(gross)} (margin ${Fmt.percent(grossMargin)})'),
      _s('营业利润 = 毛利 ${Fmt.money(gross)} - 固定成本 ${Fmt.money(fixed)} - 附加税费 ${Fmt.money(surtax)} = ${Fmt.money(operating)}',
          'Operating profit = gross ${Fmt.money(gross)} - fixed ${Fmt.money(fixed)} - surtaxes ${Fmt.money(surtax)} = ${Fmt.money(operating)}'),
      _s('净利润 = 营业利润 ${Fmt.money(operating)} - 所得税 ${Fmt.money(incomeTax)} = ${Fmt.money(net)}',
          'Net profit = operating ${Fmt.money(operating)} - income tax ${Fmt.money(incomeTax)} = ${Fmt.money(net)}'),
    ],
    notes: [
      _s('营业收入填不含税金额；若只有含税收入，先在「增值税」里换算。',
          'Enter revenue excluding tax; if you only have the tax-inclusive figure, convert it in VAT first.'),
      _s('增值税是价外税，不计入成本，只影响现金流；附加税费与所得税才减利润。',
          'VAT is a tax on top of the price and does not enter costs, only cash flow; surtaxes and income tax are what reduce profit.'),
    ],
    summary: _s('净利 ${Fmt.money(net)} · 净利率 ${Fmt.percent(netMargin)}',
        'Net ${Fmt.money(net)} · margin ${Fmt.percent(netMargin)}'),
    warning: revenue <= 0 ? _s('请填写营业收入。', 'Enter operating revenue.') : null,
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
      headline: _t('保本销量'),
      headlineValue: 0,
      headlineKind: CalcFieldKind.count,
      lines: [
        CalcLine(_t('固定成本'), fixed),
        CalcLine(_t('单位售价（不含税）'), price),
        CalcLine(_t('单位变动成本'), variable),
        CalcLine(_t('单位边际贡献'), unitMargin, emphasis: true),
      ],
      steps: [
        _s('单位边际贡献 = 售价 ${Fmt.money(price)} - 单位变动成本 ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}',
            'Unit contribution = price ${Fmt.money(price)} - unit variable cost ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}'),
      ],
      notes: [
        _s('单位售价低于单位变动成本，卖得越多亏得越多，必须先提价或降成本。',
            'The unit price is below the unit variable cost, so every sale loses more; raise the price or cut costs first.'),
      ],
      summary: _s('单位边际贡献为负，无保本点', 'Negative unit contribution, so no break-even point'),
      warning: _s('每卖一件亏 ${Fmt.money(-unitMargin)}，不存在保本销量。',
          'Each unit sold loses ${Fmt.money(-unitMargin)}, so no break-even volume exists.'),
    );
  }

  final double breakEvenQty = fixed / unitMargin;
  final double breakEvenRevenue = breakEvenQty * price;
  final double marginOfSafety = expected > 0 ? (expected - breakEvenQty) / expected : 0;
  final double expectedProfit = (expected * unitMargin) - fixed;

  return CalcResult(
    headline: _t('保本销量'),
    headlineValue: breakEvenQty,
    headlineKind: CalcFieldKind.count,
    lines: [
      CalcLine(_t('固定成本'), fixed),
      CalcLine(_t('单位售价（不含税）'), price),
      CalcLine(_t('单位变动成本'), variable),
      CalcLine(_t('单位边际贡献'), unitMargin, emphasis: true),
      CalcLine(_t('保本销量（件）'), breakEvenQty, kind: CalcFieldKind.count, emphasis: true),
      CalcLine(_t('保本营收'), breakEvenRevenue, emphasis: true),
      if (expected > 0) CalcLine(_t('预计销量'), expected, kind: CalcFieldKind.count),
      if (expected > 0) CalcLine(_t('安全边际率'), marginOfSafety, kind: CalcFieldKind.percent),
      if (expected > 0) CalcLine(_t('预计利润'), expectedProfit, emphasis: true),
    ],
    steps: [
      _s('单位边际贡献 = ${Fmt.money(price)} - ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}',
          'Unit contribution = ${Fmt.money(price)} - ${Fmt.money(variable)} = ${Fmt.money(unitMargin)}'),
      _s('保本销量 = 固定成本 ${Fmt.money(fixed)} ÷ ${Fmt.money(unitMargin)} = ${Fmt.count(breakEvenQty)} 件',
          'Break-even units = fixed costs ${Fmt.money(fixed)} ÷ ${Fmt.money(unitMargin)} = ${Fmt.count(breakEvenQty)} units'),
      _s('保本营收 = ${Fmt.count(breakEvenQty)} × ${Fmt.money(price)} = ${Fmt.money(breakEvenRevenue)}',
          'Break-even revenue = ${Fmt.count(breakEvenQty)} × ${Fmt.money(price)} = ${Fmt.money(breakEvenRevenue)}'),
      if (expected > 0)
        _s('安全边际率 = (预计 ${Fmt.count(expected)} - 保本 ${Fmt.count(breakEvenQty)}) ÷ 预计 ${Fmt.count(expected)} = ${Fmt.percent(marginOfSafety)}',
            'Margin of safety = (expected ${Fmt.count(expected)} - break-even ${Fmt.count(breakEvenQty)}) ÷ expected ${Fmt.count(expected)} = ${Fmt.percent(marginOfSafety)}'),
    ],
    notes: [
      _s('保本点只算到「营业利润为零」，未含所得税；若要看税后保本，把所得税视作固定成本一起加进去。',
          'Break-even stops at zero operating profit and ignores income tax; for an after-tax break-even, add income tax to fixed costs.'),
      _s('单位售价与单位变动成本要用同一口径（都含税或都不含税），否则结果会偏。',
          'Keep the unit price and unit variable cost on the same basis, both with or both without tax, or the result will be skewed.'),
    ],
    summary: _s('保本 ${Fmt.count(breakEvenQty)} 件 / ${Fmt.money(breakEvenRevenue)}',
        'Break-even ${Fmt.count(breakEvenQty)} units / ${Fmt.money(breakEvenRevenue)}'),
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
  final String better = diff > 0
      ? _s('方案 B', 'Scenario B')
      : (diff < 0 ? _s('方案 A', 'Scenario A') : _s('两者相同', 'both the same'));

  return CalcResult(
    headline: _t('方案差额（B - A）'),
    headlineValue: diff,
    lines: [
      CalcLine(_t('方案 A 营收'), revenueA),
      CalcLine(_t('方案 A 净利'), profitA, emphasis: true),
      CalcLine(_t('方案 A 净利率'), revenueA > 0 ? profitA / revenueA : 0, kind: CalcFieldKind.percent),
      CalcLine(_t('方案 B 营收'), revenueB),
      CalcLine(_t('方案 B 净利'), profitB, emphasis: true),
      CalcLine(_t('方案 B 净利率'), revenueB > 0 ? profitB / revenueB : 0, kind: CalcFieldKind.percent),
      CalcLine(_t('差额（B - A）'), diff, emphasis: true),
    ],
    steps: [
      _s('方案 A：营收 ${Fmt.money(priceA)} × ${Fmt.count(qtyA)} = ${Fmt.money(revenueA)}，净利 = (营收 - 变动 ${Fmt.money(varA * qtyA)} - 固定 ${Fmt.money(fixedA)}) × (1 - ${Fmt.percent(burdenA)}) = ${Fmt.money(profitA)}',
          'Scenario A: revenue ${Fmt.money(priceA)} × ${Fmt.count(qtyA)} = ${Fmt.money(revenueA)}; net = (revenue - variable ${Fmt.money(varA * qtyA)} - fixed ${Fmt.money(fixedA)}) × (1 - ${Fmt.percent(burdenA)}) = ${Fmt.money(profitA)}'),
      _s('方案 B：营收 ${Fmt.money(priceB)} × ${Fmt.count(qtyB)} = ${Fmt.money(revenueB)}，净利 = (营收 - 变动 ${Fmt.money(varB * qtyB)} - 固定 ${Fmt.money(fixedB)}) × (1 - ${Fmt.percent(burdenB)}) = ${Fmt.money(profitB)}',
          'Scenario B: revenue ${Fmt.money(priceB)} × ${Fmt.count(qtyB)} = ${Fmt.money(revenueB)}; net = (revenue - variable ${Fmt.money(varB * qtyB)} - fixed ${Fmt.money(fixedB)}) × (1 - ${Fmt.percent(burdenB)}) = ${Fmt.money(profitB)}'),
      _s('差额 = ${Fmt.money(profitB)} - ${Fmt.money(profitA)} = ${Fmt.money(diff)}，$better更优',
          'Difference = ${Fmt.money(profitB)} - ${Fmt.money(profitA)} = ${Fmt.money(diff)}; $better is better'),
    ],
    notes: [
      _s('综合税负率用「总税额 ÷ 营收」估算；两套方案税率结构不同时，各自填自己的综合税负率更准。',
          'The overall burden is estimated as total tax ÷ revenue; when the two scenarios differ in rate structure, enter each one separately.'),
      _s('方案对比只看净利会漏掉现金流与周转，销量差异大时还要看占用资金。',
          'Net profit alone ignores cash flow and turnover; when volumes differ a lot, also weigh the capital tied up.'),
    ],
    summary: _s('$better 多赚 ${Fmt.money(diff.abs())}', '$better earns ${Fmt.money(diff.abs())} more'),
    warning: diff.abs() < 1 ? _s('两个方案净利几乎相同。', 'The two scenarios are almost identical in net profit.') : null,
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
    headline: _t('全年预扣个税'),
    headlineValue: totalTax,
    lines: [
      CalcLine(_t('每次收入'), income),
      CalcLine(
        _t('扣除额'),
        income <= LaborRules.smallThreshold ? LaborRules.smallDeduction : income * LaborRules.largeDeductionRate,
      ),
      CalcLine(_t('每次应纳税所得额'), taxable),
      CalcLine(_t('预扣率'), income > 0 ? bracket[1] : 0, kind: CalcFieldKind.percent),
      CalcLine(_t('每次预扣税额'), perTax, emphasis: true),
      CalcLine(_t('次数（年）'), times, kind: CalcFieldKind.count),
      CalcLine(_t('全年收入'), totalIncome),
      CalcLine(_t('全年预扣税额'), totalTax, emphasis: true),
      CalcLine(_t('预扣后到手'), totalIncome - totalTax),
    ],
    steps: [
      income <= LaborRules.smallThreshold
          ? _s('每次收入 ${Fmt.money(income)} ≤ 4000，扣除 800 元 → 应纳税所得额 ${Fmt.money(taxable)}',
              'Income per payment ${Fmt.money(income)} is 4,000 or less, so 800 is deducted → taxable ${Fmt.money(taxable)}')
          : _s('每次收入 ${Fmt.money(income)} > 4000，扣除 20% → 应纳税所得额 ${Fmt.money(taxable)}',
              'Income per payment ${Fmt.money(income)} is over 4,000, so 20% is deducted → taxable ${Fmt.money(taxable)}'),
      _s('每次预扣 = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(perTax)}',
          'Withheld per payment = ${Fmt.money(taxable)} × ${Fmt.percent(bracket[1])} - ${Fmt.money(bracket[2])} = ${Fmt.money(perTax)}'),
      _s('全年 = ${Fmt.money(perTax)} × ${Fmt.count(math.max(1, times))} 次 = ${Fmt.money(totalTax)}',
          'Annual = ${Fmt.money(perTax)} × ${Fmt.count(math.max(1, times))} payments = ${Fmt.money(totalTax)}'),
    ],
    notes: [
      _s('劳务报酬年度要并入综合所得汇算：预扣率（20%/30%/40%）通常高于最终适用税率，多数人会退税。',
          'Service income joins consolidated income at the annual settlement; the 20/30/40% withholding rate is usually above the final rate, so most people get a refund.'),
      _s('每次收入 ≤ 4000 元减 800 元，超过 4000 元减 20%，是「每次」的规则。',
          'Each payment of 4,000 or less deducts 800; above 4,000 deducts 20%. The rule applies per payment.'),
      _s('支付方按次预扣，同一个月多次取得的，按每次分别计算。',
          'The payer withholds per payment, so several payments in one month are each computed separately.'),
    ],
    summary: _s('预扣 ${Fmt.money(totalTax)} · 到手 ${Fmt.money(totalIncome - totalTax)}',
        'Withheld ${Fmt.money(totalTax)} · take-home ${Fmt.money(totalIncome - totalTax)}'),
  );
}

/// 反向：目标净利润 → 需要多少营收
CalcResult computeReverseProfit(CalcInput input) {
  final double target = input.money('target');
  final double margin = input.percent('margin');
  final double fixed = input.money('fixed');
  final double burden = input.percent('burden');

  if (margin <= 0) {
    return CalcResult(
      headline: _t('所需营收'),
      headlineValue: 0,
      lines: const [],
      steps: const [],
      notes: [
        _s('毛利率必须大于 0 才能倒推营收。', 'Gross margin must be above zero to work back to revenue.'),
      ],
      summary: _s('毛利率为 0，无法倒推', 'Zero gross margin, cannot work back'),
      warning: _s('毛利率填 0 或负数，无法倒推。', 'Gross margin is zero or negative, so it cannot be reversed.'),
    );
  }

  final double revenue = (target / math.max(0.0001, 1 - burden) + fixed) / margin;
  final double grossProfit = revenue * margin;
  final double tax = revenue * burden;

  return CalcResult(
    headline: _t('需要做到的营收'),
    headlineValue: revenue,
    lines: [
      CalcLine(_t('目标净利润'), target),
      CalcLine(_t('综合税负率'), burden, kind: CalcFieldKind.percent),
      CalcLine(_t('需要的税前利润'), target / math.max(0.0001, 1 - burden)),
      CalcLine(_t('固定成本'), fixed),
      CalcLine(_t('毛利率'), margin, kind: CalcFieldKind.percent),
      CalcLine(_t('所需营收（不含税）'), revenue, emphasis: true),
      CalcLine(_t('对应毛利'), grossProfit),
      CalcLine(_t('预计税额'), tax),
    ],
    steps: [
      _s('税前利润 = 目标净利 ${Fmt.money(target)} ÷ (1 - ${Fmt.percent(burden)}) = ${Fmt.money(target / math.max(0.0001, 1 - burden))}',
          'Profit before tax = target net ${Fmt.money(target)} ÷ (1 - ${Fmt.percent(burden)}) = ${Fmt.money(target / math.max(0.0001, 1 - burden))}'),
      _s('所需营收 = (税前利润 + 固定成本 ${Fmt.money(fixed)}) ÷ 毛利率 ${Fmt.percent(margin)} = ${Fmt.money(revenue)}',
          'Revenue needed = (profit before tax + fixed costs ${Fmt.money(fixed)}) ÷ gross margin ${Fmt.percent(margin)} = ${Fmt.money(revenue)}'),
    ],
    notes: [
      _s('按「先扣税、再减固定成本」的顺序反推；若你的税是按利润比例缴，这个顺序才成立。',
          'This reverses the order tax first, then fixed costs, which only holds if your tax is a share of profit.'),
      _s('结论是「至少要卖到这么多」，不是「卖这么多就一定能赚这么多」，还要看销量能不能做到。',
          'The figure is the minimum you must sell, not a guarantee of that profit; whether the volume is reachable still matters.'),
    ],
    summary: _s('需营收 ${Fmt.money(revenue)}', 'Revenue needed ${Fmt.money(revenue)}'),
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
    return CalcResult(
      headline: _t('含税报价'),
      headlineValue: 0,
      lines: const [],
      steps: const [],
      notes: [
        _s('税率相加已超过 100%，任何报价都拿不到目标到手金额，请核对税率。',
            'The rates add up to more than 100%, so no quote reaches the target take-home; check the rates.'),
      ],
      summary: _s('税率组合不可行', 'This rate combination does not work'),
      warning: _s('税率组合使净得系数为负，无法反推。',
          'The rate combination makes the net factor negative, so it cannot be reversed.'),
    );
  }

  final double salesEx = (target - incomeRate * cost) / denominator;
  final double quote = salesEx * (1 + vatRate);
  final double vat = salesEx * vatRate;
  final double surtax = vat * surtaxRate;
  final double profit = salesEx - surtax - cost;
  final double incomeTax = math.max(0, profit) * incomeRate;

  return CalcResult(
    headline: _t('需要开的含税报价'),
    headlineValue: quote,
    lines: [
      CalcLine(_t('目标到手金额'), target),
      CalcLine(_t('不含税报价'), salesEx),
      CalcLine(_t('增值税'), vat),
      CalcLine(_t('附加税费'), surtax),
      CalcLine(_t('成本（可扣除）'), cost),
      CalcLine(_t('所得税'), incomeTax),
      CalcLine(_t('含税开票金额'), quote, emphasis: true),
      CalcLine(_t('实际到手（校验）'), target, emphasis: true),
    ],
    steps: [
      _s('不含税报价 = (目标到手 - 所得税率 × 成本) ÷ ((1 - 增值税率 - 增值税率×附加率) - 所得税率×(1 - 增值税率×附加率))',
          'Quote excl. tax = (target take-home - income tax rate × costs) ÷ ((1 - VAT rate - VAT rate × surtax rate) - income tax rate × (1 - VAT rate × surtax rate))'),
      _s('= (${Fmt.money(target)} - ${Fmt.percent(incomeRate)} × ${Fmt.money(cost)}) ÷ ${denominator.toStringAsFixed(4)} = ${Fmt.money(salesEx)}',
          '= (${Fmt.money(target)} - ${Fmt.percent(incomeRate)} × ${Fmt.money(cost)}) ÷ ${denominator.toStringAsFixed(4)} = ${Fmt.money(salesEx)}'),
      _s('含税报价 = 不含税 ${Fmt.money(salesEx)} × (1 + ${Fmt.percent(vatRate)}) = ${Fmt.money(quote)}',
          'Quote incl. tax = ${Fmt.money(salesEx)} × (1 + ${Fmt.percent(vatRate)}) = ${Fmt.money(quote)}'),
    ],
    notes: [
      _s('这里把增值税按「无进项抵扣」全额计入，实际有进项时到手会更多，报价可以更低。',
          'VAT is taken in full here with no input credit; with real input VAT the take-home is higher and the quote can go lower.'),
      _s('报价与开票金额一致时，对方按含税价付款；若只付不含税价，需另行约定税额。',
          'When the quote matches the invoice the buyer pays the tax-inclusive price; if only the price excl. tax is paid, agree the tax separately.'),
    ],
    summary: _s('报价 ${Fmt.money(quote)}', 'Quote ${Fmt.money(quote)}'),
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
      headline: _t('需要的进项税额'),
      headlineValue: 0,
      lines: [CalcLine(_t('销项税额'), outputTax), CalcLine(_t('目标税额'), targetTax)],
      steps: [
        _s('销项 ${Fmt.money(outputTax)}，目标税额 ${Fmt.money(targetTax)}',
            'Output ${Fmt.money(outputTax)}, target tax ${Fmt.money(targetTax)}'),
      ],
      notes: [
        _s('目标税负率高于销项税率，不需要进项也达不到，请核对目标值。',
            'The target burden is above the output rate, so it is unreachable even with no input VAT; check the target.'),
      ],
      summary: _s('目标税负率高于销项税率，无法达成',
          'The target burden is above the output rate, so it cannot be reached'),
      warning: _s('目标税负率 ≥ 销项税率，缺进项反而不成立。',
          'The target burden is at or above the output rate, so input VAT cannot close the gap.'),
    );
  }

  final double inputEx = inRate > 0 ? needInputTax / inRate : 0;
  final double inputInTax = inputEx * (1 + inRate);

  return CalcResult(
    headline: _t('需要的进项含税金额'),
    headlineValue: inputInTax,
    lines: [
      CalcLine(_t('不含税销售额'), salesEx),
      CalcLine(_t('销项税额'), outputTax),
      CalcLine(_t('目标应纳增值税'), targetTax, emphasis: true),
      CalcLine(_t('需要的进项税额'), needInputTax, emphasis: true),
      CalcLine(_t('对应不含税采购额'), inputEx),
      CalcLine(_t('对应含税采购额'), inputInTax, emphasis: true),
      CalcLine(_t('达成后的税负率'), salesEx > 0 ? targetTax / salesEx : 0, kind: CalcFieldKind.percent),
    ],
    steps: [
      _s('销项 = ${Fmt.money(salesEx)} × ${Fmt.percent(outRate)} = ${Fmt.money(outputTax)}',
          'Output = ${Fmt.money(salesEx)} × ${Fmt.percent(outRate)} = ${Fmt.money(outputTax)}'),
      _s('目标税额 = ${Fmt.money(salesEx)} × ${Fmt.percent(targetBurden)} = ${Fmt.money(targetTax)}',
          'Target tax = ${Fmt.money(salesEx)} × ${Fmt.percent(targetBurden)} = ${Fmt.money(targetTax)}'),
      _s('需要进项税 = ${Fmt.money(outputTax)} - ${Fmt.money(targetTax)} = ${Fmt.money(needInputTax)}',
          'Input VAT needed = ${Fmt.money(outputTax)} - ${Fmt.money(targetTax)} = ${Fmt.money(needInputTax)}'),
      _s('对应含税采购 = ${Fmt.money(needInputTax)} ÷ ${Fmt.percent(inRate)} × (1 + ${Fmt.percent(inRate)}) = ${Fmt.money(inputInTax)}',
          'Matching purchases incl. tax = ${Fmt.money(needInputTax)} ÷ ${Fmt.percent(inRate)} × (1 + ${Fmt.percent(inRate)}) = ${Fmt.money(inputInTax)}'),
    ],
    notes: [
      _s('进项必须取得合规的增值税专用发票等抵扣凭证，且用于应税项目，才能抵扣。',
          'Input VAT is deductible only with valid vouchers such as special VAT invoices and only for taxable projects.'),
      _s('为凑税负率而「找票」虚开进项属于违法行为，此处只做数学测算。',
          'Fabricating input invoices to hit a burden rate is illegal; this is only an arithmetic exercise.'),
    ],
    summary: _s('需进项 ${Fmt.money(inputInTax)}', 'Input needed ${Fmt.money(inputInTax)}'),
  );
}
