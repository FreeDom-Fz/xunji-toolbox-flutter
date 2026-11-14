import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../engine/salary_engine.dart';

/// 工资到手：税前月薪 → 五险一金 → 个税 → 到手，外加年终奖两种计税对比
class SalaryPage extends StatefulWidget {
  const SalaryPage({super.key});

  @override
  State<SalaryPage> createState() => _SalaryPageState();
}

class _SalaryPageState extends State<SalaryPage> {
  final TextEditingController _grossCtrl = TextEditingController(text: '20000');
  final TextEditingController _socialBaseCtrl = TextEditingController(text: '20000');
  final TextEditingController _fundBaseCtrl = TextEditingController(text: '20000');
  final TextEditingController _pensionCtrl = TextEditingController(text: '8');
  final TextEditingController _medicalCtrl = TextEditingController(text: '2');
  final TextEditingController _unemploymentCtrl = TextEditingController(text: '0.5');
  final TextEditingController _fundCtrl = TextEditingController(text: '7');
  final TextEditingController _additionalCtrl = TextEditingController(text: '0');
  final TextEditingController _otherCtrl = TextEditingController(text: '0');
  final TextEditingController _monthCtrl = TextEditingController(text: '1');
  final TextEditingController _companySocialCtrl = TextEditingController(text: '24.7');
  final TextEditingController _companyFundCtrl = TextEditingController(text: '7');
  final TextEditingController _bonusCtrl = TextEditingController(text: '0');

  SalaryBreakdown _monthly = computeSalaryBreakdown(gross: 20000, socialBase: 20000, fundBase: 20000);
  BonusCompare _bonus = compareBonus(
    monthly: computeSalaryBreakdown(gross: 20000, socialBase: 20000, fundBase: 20000),
    bonus: 0,
  );

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _grossCtrl,
      _socialBaseCtrl,
      _fundBaseCtrl,
      _pensionCtrl,
      _medicalCtrl,
      _unemploymentCtrl,
      _fundCtrl,
      _additionalCtrl,
      _otherCtrl,
      _monthCtrl,
      _companySocialCtrl,
      _companyFundCtrl,
      _bonusCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _recompute() {
    _monthly = computeSalaryBreakdown(
      gross: Fmt.parse(_grossCtrl.text),
      socialBase: Fmt.parse(_socialBaseCtrl.text),
      fundBase: Fmt.parse(_fundBaseCtrl.text),
      pensionRate: Fmt.parse(_pensionCtrl.text) / 100,
      medicalRate: Fmt.parse(_medicalCtrl.text) / 100,
      unemploymentRate: Fmt.parse(_unemploymentCtrl.text) / 100,
      fundRate: Fmt.parse(_fundCtrl.text) / 100,
      additional: Fmt.parse(_additionalCtrl.text),
      other: Fmt.parse(_otherCtrl.text),
      monthIndex: Fmt.parse(_monthCtrl.text).round(),
      companySocialRate: Fmt.parse(_companySocialCtrl.text) / 100,
      companyFundRate: Fmt.parse(_companyFundCtrl.text) / 100,
    );
    _bonus = compareBonus(monthly: _monthly, bonus: Fmt.parse(_bonusCtrl.text));
  }

  void _update() {
    setState(_recompute);
  }

  void _applyPreset(double gross) {
    setState(() {
      final String text = gross.toStringAsFixed(0);
      _grossCtrl.text = text;
      _socialBaseCtrl.text = text;
      _fundBaseCtrl.text = text;
      _recompute();
    });
  }

  void _copy(String text, String toast) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult _monthlyResult() {
    final SalaryBreakdown m = _monthly;
    final double priorTax = m.cumulativeTax - m.monthTax;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine('税前月薪', m.gross),
      CalcLine('养老（个人 ${Fmt.number(Fmt.parse(_pensionCtrl.text))}%）', m.pension),
      CalcLine('医疗（个人 ${Fmt.number(Fmt.parse(_medicalCtrl.text))}%）', m.medical),
      CalcLine('失业（个人 ${Fmt.number(Fmt.parse(_unemploymentCtrl.text))}%）', m.unemployment),
      CalcLine('住房公积金（个人 ${Fmt.number(Fmt.parse(_fundCtrl.text))}%）', m.fundPersonal),
      CalcLine('本月个税', m.monthTax, emphasis: true),
      CalcLine('个人扣款合计', m.personalTotal, emphasis: true),
      CalcLine('占税前比例', m.personalRate, kind: CalcFieldKind.percent),
      CalcLine('单位缴纳（五险 + 公积金，参考）', m.companySocial + m.companyFund),
      CalcLine('单位总成本', m.companyCost),
    ];
    return CalcResult(
      headline: '本月到手',
      headlineValue: m.takeHome,
      lines: lines,
      steps: <String>[
        '应纳税所得额 = 税前 ${Fmt.money(m.gross)} - 5,000 - 五险 ${Fmt.money(m.socialPersonal)} - 公积金 ${Fmt.money(m.fundPersonal)} - 专项附加 ${Fmt.money(m.additional)} - 其他 ${Fmt.money(m.other)} = ${Fmt.money(m.monthTaxable)}',
        '累计应纳税所得额 = 本月 ${Fmt.money(m.monthTaxable)} × ${m.monthIndex} 个月 = ${Fmt.money(m.cumulativeTaxable)}',
        '累计应纳税额 = ${Fmt.money(m.cumulativeTax)}，前 ${m.monthIndex - 1} 个月已预缴 ${Fmt.money(priorTax)}',
        '本月个税 = 累计应纳税额 - 已预缴 = ${Fmt.money(m.monthTax)}',
        '到手 = 税前 ${Fmt.money(m.gross)} - 五险 ${Fmt.money(m.socialPersonal)} - 公积金 ${Fmt.money(m.fundPersonal)} - 个税 ${Fmt.money(m.monthTax)} = ${Fmt.money(m.takeHome)}',
      ],
      notes: <String>[
        '工资薪金按累计预扣预缴：同样的月薪，第 1 个月和第 12 个月的个税不一样，越往后跨档越多，这是正常现象。',
        '社保、公积金比例各地不同，有上下限（基数通常为当地社平工资的 60%~300%），这里的比例按你所在城市改。',
        '单位缴纳按「五险合计比例 + 公积金比例」参考估算，只用于看公司成本，不代表实际申报数。',
      ],
      summary: '到手 ${Fmt.money(m.takeHome)} · 个税 ${Fmt.money(m.monthTax)}',
      warning: m.gross > 0 && m.monthTax <= 0 ? '本月应纳税所得额不到起征点，不用预扣个税。' : null,
    );
  }

  CalcResult _bonusResult() {
    final BonusCompare b = _bonus;
    return CalcResult(
      headline: '年终奖更优方案',
      headlineValue: b.betterSeparate ? b.separateTax : b.mergedExtraTax,
      headlineTextOverride: b.betterSeparate ? '单独计税' : '并入综合所得',
      lines: <CalcLine>[
        CalcLine('年终奖金额', b.bonus),
        CalcLine('单独计税税额（${Fmt.percent(b.bracketRate)} 档）', b.separateTax),
        CalcLine('并入后多缴税额', b.mergedExtraTax),
        CalcLine('少缴税额', b.saving, emphasis: true),
        CalcLine('单独计税合计（工资 + 奖金）', b.separateTotal),
        CalcLine('合并计税合计', b.mergedTotal),
      ],
      steps: <String>[
        '单独计税：${Fmt.money(b.bonus)} ÷ 12 = ${Fmt.money(b.bonus / 12)}，落 ${Fmt.percent(b.bracketRate)} 档，税额 = ${Fmt.money(b.separateTax)}',
        '合并计税：全年应纳税所得额加上奖金后，税额增量 = ${Fmt.money(b.mergedExtraTax)}',
        '对比：单独 ${Fmt.money(b.separateTax)} vs 合并 ${Fmt.money(b.mergedExtraTax)}，选${b.betterSeparate ? '单独计税' : '并入综合所得'}，少缴 ${Fmt.money(b.saving)}',
      ],
      notes: <String>[
        '对比按「这份月薪发满 12 个月」估算全年，实际按你全年收入算。',
        '年终奖单独计税政策执行至 2027-12-31，一个纳税年度内只能用一次。',
        '奖金在临界点附近（3.6 万、14.4 万、30 万、42 万、66 万、96 万）多发一元可能多缴一大截，值得单独试。',
      ],
      summary: '${b.betterSeparate ? '单独计税' : '并入综合所得'}更省 ${Fmt.money(b.saving)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool hasBonus = Fmt.parse(_bonusCtrl.text) > 0;
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildTopBar(palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildPresets(palette),
                    const TaxSectionHeader(title: '收入与缴费基数'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'salary_field_gross', '税前月薪', '应发工资，含绩效奖金', _grossCtrl, '元'),
                          _divider(palette),
                          _row(palette, 'salary_field_socialBase', '社保基数', '一般等于月薪，受当地上下限约束', _socialBaseCtrl, '元'),
                          _divider(palette),
                          _row(palette, 'salary_field_fundBase', '公积金基数', '通常与社保基数一致', _fundBaseCtrl, '元'),
                        ],
                      ),
                    ),
                    const TaxSectionHeader(title: '个人缴费比例', subtitle: '按你所在城市改，默认是常见比例'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'salary_field_pension', '养老保险', '个人比例，常见 8%', _pensionCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_medical', '医疗保险', '个人比例，常见 2%', _medicalCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_unemployment', '失业保险', '个人比例，常见 0.5%', _unemploymentCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_fund', '住房公积金', '个人比例，5%~12%', _fundCtrl, '%'),
                        ],
                      ),
                    ),
                    const TaxSectionHeader(title: '扣除与月份'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(
                            palette,
                            'salary_field_additional',
                            '专项附加扣除',
                            '子女教育 2000/孩、赡养老人 3000、房贷 1000、租金 1500 等合计',
                            _additionalCtrl,
                            '元',
                          ),
                          _divider(palette),
                          _row(palette, 'salary_field_other', '其他扣除', '企业年金、商业健康险等', _otherCtrl, '元'),
                          _divider(palette),
                          _row(palette, 'salary_field_monthIndex', '本年度第几个月', '累计预扣用，1 = 一月', _monthCtrl, '月'),
                        ],
                      ),
                    ),
                    const TaxSectionHeader(title: '单位成本（可选）', subtitle: '看公司为你花了多少，按当地费率改'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(
                            palette,
                            'salary_field_companySocial',
                            '单位五险合计比例',
                            '养老16 + 医疗8 + 失业0.5 + 工伤0.2，各地略异',
                            _companySocialCtrl,
                            '%',
                          ),
                          _divider(palette),
                          _row(palette, 'salary_field_companyFund', '单位公积金比例', '常见与个人同比例', _companyFundCtrl, '%'),
                        ],
                      ),
                    ),
                    const TaxSectionHeader(title: '年终奖（可选）', subtitle: '填 0 就只看月薪'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: _row(palette, 'salary_field_bonus', '年终奖金额', '全年一次性奖金', _bonusCtrl, '元'),
                    ),
                    const TaxSectionHeader(title: '算下来'),
                    TaxResultCard(
                      key: const ValueKey<String>('salary_result'),
                      result: _monthlyResult(),
                      onCopy: () {
                        final SalaryBreakdown m = _monthly;
                        _copy(
                          '税前 ${Fmt.money(m.gross)}，五险 ${Fmt.money(m.socialPersonal)}，'
                              '公积金 ${Fmt.money(m.fundPersonal)}，个税 ${Fmt.money(m.monthTax)}，'
                              '到手 ${Fmt.money(m.takeHome)}',
                          '结果已复制',
                        );
                      },
                    ),
                    if (hasBonus) ...<Widget>[
                      const TaxSectionHeader(title: '年终奖怎么发更划算'),
                      TaxResultCard(
                        key: const ValueKey<String>('salary_bonus_result'),
                        result: _bonusResult(),
                        compact: true,
                        onCopy: () {
                          final BonusCompare b = _bonus;
                          _copy(
                            '年终奖 ${Fmt.money(b.bonus)}：单独计税 ${Fmt.money(b.separateTax)}，'
                                '并入多缴 ${Fmt.money(b.mergedExtraTax)}，'
                                '选${b.betterSeparate ? '单独计税' : '并入综合所得'}，少缴 ${Fmt.money(b.saving)}',
                            '结果已复制',
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      '口径：五险一金个人部分 = 基数 × 比例；个税按累计预扣预缴法，'
                      '把同样的月薪推到第 N 个月；年终奖对比按发满 12 个月估算。\n'
                      '各地社保、公积金比例与上下限不同，结果只作估算，实际以工资条和申报为准。',
                      style: TextStyle(fontSize: 11, height: 1.65, color: palette.textTertiary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(AppPalette palette) {
    return SizedBox(
      height: 56,
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '返回',
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '工资到手',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text('五险一金 · 个税 · 年终奖对比', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildPresets(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final double v in <double>[8000, 15000, 30000])
            _chip(
              palette,
              key: ValueKey<String>('salary_preset_${v.toInt()}'),
              label: '月薪 ${Fmt.number(v, decimals: 0)}',
              onTap: () => _applyPreset(v),
            ),
        ],
      ),
    );
  }

  Widget _row(
    AppPalette palette,
    String fieldKey,
    String label,
    String hint,
    TextEditingController controller,
    String suffix,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(hint, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: TaxNumberField(
              key: ValueKey<String>(fieldKey),
              controller: controller,
              suffix: suffix,
              onChanged: (_) => _update(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppPalette palette) => Container(height: 1, color: palette.cardStroke);

  Widget _chip(AppPalette palette, {required Key key, required String label, required VoidCallback onTap}) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.cardStroke),
        ),
        child: Text(label, style: TextStyle(fontSize: 12.5, color: palette.textSecondary)),
      ),
    );
  }
}
