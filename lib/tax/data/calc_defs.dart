import '../engine/tax_engine.dart';
import '../models/tax_models.dart';
import '../rules/tax_rules.dart';

// ── 共用选项 ─────────────────────────────────────────────

const List<CalcChoice> kPeriodChoices = [CalcChoice('按月', 0), CalcChoice('按季', 1)];

const List<CalcChoice> kTaxpayerChoices = [CalcChoice('小规模纳税人', 0), CalcChoice('一般纳税人', 1)];

const List<CalcChoice> kOutRateChoices = [
  CalcChoice('13%', 0.13),
  CalcChoice('9%', 0.09),
  CalcChoice('6%', 0.06),
  CalcChoice('0%', 0),
];

const List<CalcChoice> kInRateChoices = [
  CalcChoice('13%', 0.13),
  CalcChoice('9%', 0.09),
  CalcChoice('6%', 0.06),
  CalcChoice('3%', 0.03),
  CalcChoice('1%', 0.01),
];

const List<CalcChoice> kLevyChoices = [CalcChoice('3% 减按 1%', 0.01), CalcChoice('3%', 0.03), CalcChoice('5%', 0.05)];

const List<CalcChoice> kCityChoices = [
  CalcChoice('市区 7%', 0.07),
  CalcChoice('县城 / 镇 5%', 0.05),
  CalcChoice('其他 1%', 0.01),
];

const List<CalcChoice> kSubjectChoices = [
  CalcChoice('企业 · 小型微利', 0),
  CalcChoice('企业 · 一般 25%', 1),
  CalcChoice('个体户 / 个人独资', 2),
];

const List<CalcChoice> kCitTypeChoices = [
  CalcChoice('小型微利（实际 5%）', 0),
  CalcChoice('一般企业 25%', 1),
  CalcChoice('高新技术 15%', 2),
];

/// 印花税税目 + 证券交易（不参与减半）
List<CalcChoice> stampItemChoices() {
  final List<CalcChoice> list = [];
  for (int i = 0; i < StampRules.items.length; i++) {
    final (String name, double rate) = StampRules.items[i];
    list.add(CalcChoice(name, i.toDouble()));
  }
  list.add(CalcChoice('证券交易（1‰，不减半）', StampRules.items.length.toDouble()));
  return list;
}

// 常用显隐条件
bool _general(Map<String, double> v) => v['taxpayer'] == 1;
bool _small(Map<String, double> v) => v['taxpayer'] != 1;

// ── 计算器清单 ───────────────────────────────────────────

final List<CalculatorDef> kCalculators = [
  // 1. 综合税费（旗舰）
  CalculatorDef(
    id: 'comprehensive',
    name: '综合税费',
    subtitle: '增值税 + 附加 + 所得税，一路算到净利',
    category: CalcCategory.flagship,
    iconKey: 'receipt',
    fields: [
      const CalcField(
        key: 'taxpayer',
        label: '纳税人类型',
        kind: CalcFieldKind.choice,
        choices: kTaxpayerChoices,
        group: '主体',
      ),
      CalcField(
        key: 'period',
        label: '计税期间',
        kind: CalcFieldKind.choice,
        choices: kPeriodChoices,
        group: '主体',
        visibleWhen: _small,
      ),
      const CalcField(key: 'sales', label: '含税销售额', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      CalcField(
        key: 'outRate',
        label: '销项税率',
        kind: CalcFieldKind.choice,
        choices: kOutRateChoices,
        initial: 0.13,
        group: '收入',
        visibleWhen: _general,
      ),
      CalcField(
        key: 'purchase',
        label: '含税进项金额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '进项',
        visibleWhen: _general,
      ),
      CalcField(
        key: 'inRate',
        label: '进项税率',
        kind: CalcFieldKind.choice,
        choices: kInRateChoices,
        initial: 0.13,
        group: '进项',
        visibleWhen: _general,
      ),
      CalcField(
        key: 'levy',
        label: '征收率',
        kind: CalcFieldKind.choice,
        choices: kLevyChoices,
        initial: 0.01,
        group: '收入',
        visibleWhen: _small,
      ),
      CalcField(
        key: 'special',
        label: '其中：专用发票销售额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '收入',
        visibleWhen: _small,
      ),
      CalcField(key: 'half', label: '享受六税两费减半', kind: CalcFieldKind.toggle, initial: 1, group: '附加税费'),
      CalcField(
        key: 'cityRate',
        label: '城建税档位',
        kind: CalcFieldKind.choice,
        choices: kCityChoices,
        initial: 0.07,
        group: '附加税费',
      ),
      const CalcField(key: 'cost', label: '成本费用（不含税）', kind: CalcFieldKind.money, unit: '元', group: '成本'),
      const CalcField(
        key: 'subject',
        label: '所得税主体',
        kind: CalcFieldKind.choice,
        choices: kSubjectChoices,
        group: '所得税',
      ),
    ],
    compute: computeComprehensive,
    tips: ['小规模纳税人开专票的部分不免税，且专票销售额要计入起征点判断。', '小微企业所得税是「全额 5%」而不是分段：应纳税所得额一旦超过 300 万，全部按 25%。'],
  ),

  // 2. 增值税
  CalculatorDef(
    id: 'vat',
    name: '增值税',
    subtitle: '含税换算 · 进销抵扣 · 起征点校验',
    category: CalcCategory.tax,
    iconKey: 'vat',
    fields: [
      const CalcField(
        key: 'taxpayer',
        label: '纳税人类型',
        kind: CalcFieldKind.choice,
        choices: kTaxpayerChoices,
        group: '主体',
      ),
      CalcField(
        key: 'period',
        label: '计税期间',
        kind: CalcFieldKind.choice,
        choices: kPeriodChoices,
        group: '主体',
        visibleWhen: _small,
      ),
      const CalcField(key: 'sales', label: '含税销售额', kind: CalcFieldKind.money, unit: '元', group: '销售'),
      CalcField(
        key: 'outRate',
        label: '销项税率',
        kind: CalcFieldKind.choice,
        choices: kOutRateChoices,
        initial: 0.13,
        group: '销售',
        visibleWhen: _general,
      ),
      CalcField(
        key: 'levy',
        label: '征收率',
        kind: CalcFieldKind.choice,
        choices: kLevyChoices,
        initial: 0.01,
        group: '销售',
        visibleWhen: _small,
      ),
      CalcField(
        key: 'special',
        label: '其中：专用发票销售额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '销售',
        visibleWhen: _small,
      ),
      CalcField(
        key: 'purchase',
        label: '含税进项金额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '进项',
        visibleWhen: _general,
      ),
      CalcField(
        key: 'inRate',
        label: '进项税率',
        kind: CalcFieldKind.choice,
        choices: kInRateChoices,
        initial: 0.13,
        group: '进项',
        visibleWhen: _general,
      ),
    ],
    compute: computeVat,
    tips: ['起征点按月 10 万 / 季 30 万判断，看的是不含税销售额。', '留抵税额可以结转下期继续抵扣，不是损失。'],
  ),

  // 3. 附加税费
  CalculatorDef(
    id: 'surtax',
    name: '附加税费',
    subtitle: '城建税 · 教育费附加 · 地方教育附加',
    category: CalcCategory.tax,
    iconKey: 'surtax',
    fields: [
      const CalcField(key: 'vat', label: '实缴增值税', kind: CalcFieldKind.money, unit: '元', group: '计税依据'),
      const CalcField(key: 'consumption', label: '实缴消费税', kind: CalcFieldKind.money, unit: '元', group: '计税依据'),
      const CalcField(
        key: 'cityRate',
        label: '城建税档位',
        kind: CalcFieldKind.choice,
        choices: kCityChoices,
        initial: 0.07,
        group: '税率',
      ),
      const CalcField(key: 'half', label: '享受六税两费减半', kind: CalcFieldKind.toggle, initial: 1, group: '税率'),
    ],
    compute: computeSurtax,
    tips: ['增值税免税时，附加税费也一并免，不用缴。', '城建税档位按纳税人所在地：市区 7%、县城和镇 5%、其他 1%。'],
  ),

  // 4. 企业所得税
  CalculatorDef(
    id: 'cit',
    name: '企业所得税',
    subtitle: '小微 5% · 一般 25% · 高新 15%',
    category: CalcCategory.tax,
    iconKey: 'cit',
    fields: [
      const CalcField(key: 'revenue', label: '营业收入', kind: CalcFieldKind.money, unit: '元', group: '收入成本'),
      const CalcField(key: 'cost', label: '成本费用', kind: CalcFieldKind.money, unit: '元', group: '收入成本'),
      const CalcField(key: 'adjust', label: '纳税调整增加额', kind: CalcFieldKind.money, unit: '元', group: '调整'),
      const CalcField(key: 'carry', label: '弥补以前年度亏损', kind: CalcFieldKind.money, unit: '元', group: '调整'),
      const CalcField(key: 'type', label: '企业类型', kind: CalcFieldKind.choice, choices: kCitTypeChoices, group: '税率'),
    ],
    compute: computeCit,
    tips: ['小微条件：应纳税所得额 ≤ 300 万、从业人数 ≤ 300、资产总额 ≤ 5000 万、非限制禁止行业，四条同时满足。', '超过 300 万不是「超出部分多缴」，而是全额失去小微资格。'],
  ),

  // 5. 经营所得个税
  CalculatorDef(
    id: 'biz',
    name: '经营所得个税',
    subtitle: '个体户 / 个人独资，五级累进 5–35%',
    category: CalcCategory.tax,
    iconKey: 'biz',
    fields: [
      const CalcField(key: 'revenue', label: '收入总额', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      const CalcField(key: 'cost', label: '成本费用', kind: CalcFieldKind.money, unit: '元', group: '成本'),
      const CalcField(key: 'loss', label: '损失', kind: CalcFieldKind.money, unit: '元', group: '成本'),
      const CalcField(key: 'ownerDeduction', label: '减除业主费用 6 万', kind: CalcFieldKind.toggle, initial: 1, group: '扣除'),
    ],
    compute: computeBusinessIncome,
    tips: ['业主本人没有综合所得时才能扣 6 万；既有工资又有个体户的不能重复扣。', '经营所得不走工资那套七级税率，别混用。'],
  ),

  // 6. 工资个税（按月，累计预扣）
  CalculatorDef(
    id: 'salaryMonth',
    name: '工资个税（按月）',
    subtitle: '累计预扣 · 算本月扣多少、到手多少',
    category: CalcCategory.tax,
    iconKey: 'salary',
    fields: [
      const CalcField(
        key: 'wage',
        label: '本月工资收入（税前）',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '收入',
        hint: '应发工资，含基本工资与补贴',
      ),
      const CalcField(key: 'insurance', label: '本月三险一金（个人）', kind: CalcFieldKind.money, unit: '元', group: '扣除'),
      const CalcField(
        key: 'otherDeduction',
        label: '本月其他扣除',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '扣除',
        hint: '企业年金、商业健康险、公益捐赠等',
      ),
      const CalcField(key: 'childMonthly', label: '子女教育', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'elderlyMonthly', label: '赡养老人', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'loanMonthly', label: '住房贷款利息', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'rentMonthly', label: '住房租金', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'educationMonthly', label: '继续教育', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(
        key: 'illnessMonthly',
        label: '大病医疗（本月）',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '专项附加',
        hint: '通常在年度汇算时扣除，这里按月分摊填',
      ),
      const CalcField(
        key: 'priorTaxable',
        label: '截至上月累计应纳税所得额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '累计（进阶）',
        hint: '只算单月填 0',
      ),
      const CalcField(
        key: 'priorTax',
        label: '截至上月已预缴税额',
        kind: CalcFieldKind.money,
        unit: '元',
        group: '累计（进阶）',
        hint: '只算单月填 0',
      ),
    ],
    compute: computeSalaryMonthly,
    tips: [
      '只算某一个月：先把「截至上月」两项都填 0，算出来的就是该月单月税额（视作年度第一个月）。',
      '要算真实的当月扣税：「截至上月累计应纳税所得额 / 已预缴」按个税 App 的累计数填，结果才是本月应扣数。',
      '下半年税额突然变多不一定是算错，累计所得跨档后累计税率上升，当月要补前面少扣的部分。',
    ],
  ),

  // 7. 工资个税（全年估算 + 年终奖对比）
  CalculatorDef(
    id: 'salary',
    name: '工资个税（全年）',
    subtitle: '七级累进 + 专项附加 + 年终奖对比',
    category: CalcCategory.tax,
    iconKey: 'salary',
    fields: [
      const CalcField(key: 'wage', label: '全年工资收入（税前）', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      const CalcField(key: 'bonus', label: '全年一次性奖金', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      const CalcField(key: 'insurance', label: '全年三险一金（个人）', kind: CalcFieldKind.money, unit: '元', group: '扣除'),
      const CalcField(key: 'childMonthly', label: '子女教育', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'elderlyMonthly', label: '赡养老人', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'loanMonthly', label: '住房贷款利息', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'rentMonthly', label: '住房租金', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'educationMonthly', label: '继续教育', kind: CalcFieldKind.money, unit: '元/月', group: '专项附加'),
      const CalcField(key: 'illnessAnnual', label: '大病医疗（年）', kind: CalcFieldKind.money, unit: '元/年', group: '专项附加'),
    ],
    compute: computeSalary,
    tips: ['年终奖单独计税一年只能用一次，且执行到 2027-12-31。', '奖金卡在档位临界点（3.6 万 / 14.4 万等）时，多发一元可能多缴上千元。'],
  ),

  // 7. 劳务报酬
  CalculatorDef(
    id: 'labor',
    name: '劳务报酬',
    subtitle: '预扣预缴 20/30/40%，年度汇算可退',
    category: CalcCategory.tax,
    iconKey: 'labor',
    fields: [
      const CalcField(key: 'income', label: '每次收入', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      const CalcField(key: 'times', label: '全年次数', kind: CalcFieldKind.count, initial: 1, unit: '次', group: '收入'),
    ],
    compute: computeLabor,
    tips: ['预扣率高、最终按综合所得汇算，多数自由职业者年度汇算会退税，别以为预扣就是最终税额。'],
  ),

  // 8. 印花税
  CalculatorDef(
    id: 'stamp',
    name: '印花税',
    subtitle: '合同 / 账簿 / 证券，税目直选',
    category: CalcCategory.tax,
    iconKey: 'stamp',
    fields: [
      CalcField(key: 'item', label: '税目', kind: CalcFieldKind.choice, choices: stampItemChoices(), group: '税目'),
      const CalcField(key: 'amount', label: '计税金额', kind: CalcFieldKind.money, unit: '元', group: '计税'),
      const CalcField(key: 'half', label: '享受六税两费减半', kind: CalcFieldKind.toggle, initial: 1, group: '税率'),
    ],
    compute: computeStamp,
    tips: ['「买卖合同」就是原来的购销合同，税率 0.3‰，不是 0.5‰。', '证券交易印花税不参与减半，且由出让方缴纳。'],
  ),

  // 9. 利润测算
  CalculatorDef(
    id: 'profit',
    name: '利润测算',
    subtitle: '毛利 → 营业利润 → 净利，含单位成本',
    category: CalcCategory.profit,
    iconKey: 'profit',
    fields: [
      const CalcField(key: 'revenue', label: '不含税营业收入', kind: CalcFieldKind.money, unit: '元', group: '收入'),
      const CalcField(key: 'qty', label: '销量', kind: CalcFieldKind.count, unit: '件', group: '收入'),
      const CalcField(key: 'purchase', label: '进货成本', kind: CalcFieldKind.money, unit: '元', group: '变动成本'),
      const CalcField(key: 'shipping', label: '快递 / 物流', kind: CalcFieldKind.money, unit: '元', group: '变动成本'),
      const CalcField(key: 'commission', label: '平台佣金', kind: CalcFieldKind.money, unit: '元', group: '变动成本'),
      const CalcField(key: 'promo', label: '推广费', kind: CalcFieldKind.money, unit: '元', group: '变动成本'),
      const CalcField(key: 'rent', label: '房租', kind: CalcFieldKind.money, unit: '元', group: '固定成本'),
      const CalcField(key: 'payroll', label: '工资', kind: CalcFieldKind.money, unit: '元', group: '固定成本'),
      const CalcField(key: 'otherFixed', label: '其他固定支出', kind: CalcFieldKind.money, unit: '元', group: '固定成本'),
      const CalcField(key: 'vat', label: '实缴增值税', kind: CalcFieldKind.money, unit: '元', group: '税费'),
      const CalcField(key: 'surtax', label: '附加税费', kind: CalcFieldKind.money, unit: '元', group: '税费'),
      const CalcField(key: 'incomeTax', label: '所得税', kind: CalcFieldKind.money, unit: '元', group: '税费'),
    ],
    compute: computeProfit,
    tips: ['增值税是价外税，不进成本，只影响现金流；把它当成本算会让净利偏低。', '毛利率看的是「收入减变动成本」，别把房租工资混进变动成本。'],
  ),

  // 10. 盈亏平衡
  CalculatorDef(
    id: 'breakeven',
    name: '盈亏平衡',
    subtitle: '保本销量 / 保本营收 / 安全边际',
    category: CalcCategory.profit,
    iconKey: 'breakeven',
    fields: [
      const CalcField(key: 'fixed', label: '固定成本合计', kind: CalcFieldKind.money, unit: '元', group: '成本'),
      const CalcField(key: 'price', label: '单位售价（不含税）', kind: CalcFieldKind.money, unit: '元/件', group: '价格'),
      const CalcField(key: 'variable', label: '单位变动成本', kind: CalcFieldKind.money, unit: '元/件', group: '成本'),
      const CalcField(key: 'expected', label: '预计销量', kind: CalcFieldKind.count, unit: '件', group: '对比'),
    ],
    compute: computeBreakeven,
    tips: ['售价与变动成本要用同一口径（都含税或都不含税）。', '保本点只算到营业利润为零，未含所得税。'],
  ),

  // 11. 双方案对比
  CalculatorDef(
    id: 'compare',
    name: '双方案对比',
    subtitle: '两套定价/成本，比净利与税负',
    category: CalcCategory.profit,
    iconKey: 'compare',
    fields: [
      const CalcField(key: 'priceA', label: '方案 A 单价', kind: CalcFieldKind.money, unit: '元', group: '方案 A'),
      const CalcField(key: 'qtyA', label: '方案 A 销量', kind: CalcFieldKind.count, unit: '件', group: '方案 A'),
      const CalcField(key: 'varA', label: '方案 A 单位变动成本', kind: CalcFieldKind.money, unit: '元', group: '方案 A'),
      const CalcField(key: 'fixedA', label: '方案 A 固定成本', kind: CalcFieldKind.money, unit: '元', group: '方案 A'),
      const CalcField(key: 'burdenA', label: '方案 A 综合税负率', kind: CalcFieldKind.percent, group: '方案 A'),
      const CalcField(key: 'priceB', label: '方案 B 单价', kind: CalcFieldKind.money, unit: '元', group: '方案 B'),
      const CalcField(key: 'qtyB', label: '方案 B 销量', kind: CalcFieldKind.count, unit: '件', group: '方案 B'),
      const CalcField(key: 'varB', label: '方案 B 单位变动成本', kind: CalcFieldKind.money, unit: '元', group: '方案 B'),
      const CalcField(key: 'fixedB', label: '方案 B 固定成本', kind: CalcFieldKind.money, unit: '元', group: '方案 B'),
      const CalcField(key: 'burdenB', label: '方案 B 综合税负率', kind: CalcFieldKind.percent, group: '方案 B'),
    ],
    compute: computeCompare,
    tips: ['综合税负率用「总税额 ÷ 营收」估，两个方案结构不同时各填各的更准。'],
  ),

  // 12. 目标净利倒推营收
  CalculatorDef(
    id: 'reverseProfit',
    name: '倒推营收',
    subtitle: '想赚这么多净利，需要卖多少',
    category: CalcCategory.reverse,
    iconKey: 'reverseProfit',
    fields: [
      const CalcField(key: 'target', label: '目标净利润', kind: CalcFieldKind.money, unit: '元', group: '目标'),
      const CalcField(key: 'margin', label: '毛利率', kind: CalcFieldKind.percent, group: '结构'),
      const CalcField(key: 'fixed', label: '固定成本', kind: CalcFieldKind.money, unit: '元', group: '结构'),
      const CalcField(key: 'burden', label: '综合税负率', kind: CalcFieldKind.percent, initial: 0.05, group: '结构'),
    ],
    compute: computeReverseProfit,
    tips: ['结果是最低营收门槛，不代表一定能做到，还要核对销量是否现实。'],
  ),

  // 13. 目标到手倒推报价
  CalculatorDef(
    id: 'reverseQuote',
    name: '倒推报价',
    subtitle: '想拿到手这么多，含税该报多少',
    category: CalcCategory.reverse,
    iconKey: 'reverseQuote',
    fields: [
      const CalcField(key: 'target', label: '目标到手金额', kind: CalcFieldKind.money, unit: '元', group: '目标'),
      const CalcField(key: 'cost', label: '可扣除成本', kind: CalcFieldKind.money, unit: '元', group: '成本'),
      CalcField(
        key: 'vatRate',
        label: '增值税率 / 征收率',
        kind: CalcFieldKind.choice,
        choices: kLevyChoices,
        initial: 0.01,
        group: '税率',
      ),
      CalcField(key: 'surtaxRate', label: '附加税费合计率', kind: CalcFieldKind.percent, initial: 0.12, group: '税率'),
      CalcField(key: 'incomeRate', label: '所得税率', kind: CalcFieldKind.percent, initial: 0.05, group: '税率'),
    ],
    compute: computeReverseQuote,
    tips: ['这里按「无进项抵扣」算增值税，有进项时实际到手更多、报价可更低。'],
  ),

  // 14. 目标税负率倒推进项
  CalculatorDef(
    id: 'reverseBurden',
    name: '倒推进项',
    subtitle: '要做到某个税负率，需要多少进项',
    category: CalcCategory.reverse,
    iconKey: 'reverseBurden',
    fields: [
      const CalcField(key: 'salesEx', label: '不含税销售额', kind: CalcFieldKind.money, unit: '元', group: '销售'),
      CalcField(
        key: 'outRate',
        label: '销项税率',
        kind: CalcFieldKind.choice,
        choices: kOutRateChoices,
        initial: 0.13,
        group: '销售',
      ),
      CalcField(key: 'targetBurden', label: '目标增值税税负率', kind: CalcFieldKind.percent, initial: 0.02, group: '目标'),
      CalcField(
        key: 'inRate',
        label: '进项税率',
        kind: CalcFieldKind.choice,
        choices: kInRateChoices,
        initial: 0.13,
        group: '进项',
      ),
    ],
    compute: computeReverseBurden,
    tips: ['为压税负去找票、虚开进项是违法行为，这里只做纯数学测算。'],
  ),
];

// ── 场景模板 ─────────────────────────────────────────────

class TaxPreset {
  const TaxPreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.calcId,
    required this.values,
    required this.note,
    required this.iconKey,
  });

  final String id;
  final String name;
  final String subtitle;

  /// 点开后进入哪个计算器
  final String calcId;

  /// 预填参数（覆盖计算器默认值）
  final Map<String, double> values;

  /// 一句使用说明
  final String note;
  final String iconKey;
}

/// 找计算器
CalculatorDef calculatorById(String id) =>
    kCalculators.firstWhere((CalculatorDef c) => c.id == id, orElse: () => kCalculators.first);

final List<TaxPreset> kPresets = [
  const TaxPreset(
    id: 'shop',
    name: '个体户 / 线下小店',
    subtitle: '小规模 · 1% · 经营所得',
    calcId: 'comprehensive',
    iconKey: 'shop',
    note: '按季申报的小店：征收率 1%、六税两费减半、所得税按经营所得五级累进。把销售额与成本改成自己的即可。',
    values: {
      'taxpayer': 0,
      'period': 1,
      'levy': 0.01,
      'half': 1,
      'cityRate': 0.05,
      'subject': 2,
      'sales': 90000,
      'cost': 30000,
      'special': 0,
    },
  ),
  const TaxPreset(
    id: 'ecom',
    name: '电商卖家',
    subtitle: '含佣金 / 快递 / 推广',
    calcId: 'profit',
    iconKey: 'ecom',
    note: '把平台佣金、快递、推广费都算进变动成本，看真实净利与单位利润。',
    values: {
      'revenue': 100000,
      'qty': 500,
      'purchase': 40000,
      'shipping': 5000,
      'commission': 10000,
      'promo': 8000,
      'rent': 3000,
      'payroll': 8000,
      'otherFixed': 500,
      'vat': 0,
      'surtax': 0,
      'incomeTax': 0,
    },
  ),
  const TaxPreset(
    id: 'smallco',
    name: '小微企业',
    subtitle: '一般纳税人 · 13% · 小微 5%',
    calcId: 'comprehensive',
    iconKey: 'company',
    note: '一般纳税人销项 13%、进项抵扣后缴增值税，所得税按小型微利实际 5%。',
    values: {
      'taxpayer': 1,
      'outRate': 0.13,
      'inRate': 0.13,
      'sales': 1000000,
      'purchase': 600000,
      'half': 1,
      'cityRate': 0.07,
      'subject': 0,
      'cost': 200000,
    },
  ),
  const TaxPreset(
    id: 'freelance',
    name: '自由职业者',
    subtitle: '劳务报酬 · 预扣 20% 起',
    calcId: 'labor',
    iconKey: 'freelance',
    note: '劳务报酬按次预扣 20/30/40%，年度汇算并入综合所得，多数会退税。',
    values: {'income': 8000, 'times': 12},
  ),
];
