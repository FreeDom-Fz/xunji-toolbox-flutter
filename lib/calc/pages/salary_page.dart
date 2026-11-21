import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/salary_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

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
    AppToast.show(context,
      SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult _monthlyResult() {
    final SalaryBreakdown m = _monthly;
    final double priorTax = m.cumulativeTax - m.monthTax;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine(_s('税前月薪', 'Gross salary'), m.gross),
      CalcLine(
        _s('养老（个人 ${Fmt.number(Fmt.parse(_pensionCtrl.text))}%）', 'Pension (personal ${Fmt.number(Fmt.parse(_pensionCtrl.text))}%)'),
        m.pension,
      ),
      CalcLine(
        _s('医疗（个人 ${Fmt.number(Fmt.parse(_medicalCtrl.text))}%）', 'Medical (personal ${Fmt.number(Fmt.parse(_medicalCtrl.text))}%)'),
        m.medical,
      ),
      CalcLine(
        _s(
          '失业（个人 ${Fmt.number(Fmt.parse(_unemploymentCtrl.text))}%）',
          'Unemployment (personal ${Fmt.number(Fmt.parse(_unemploymentCtrl.text))}%)',
        ),
        m.unemployment,
      ),
      CalcLine(
        _s(
          '住房公积金（个人 ${Fmt.number(Fmt.parse(_fundCtrl.text))}%）',
          'Housing fund (personal ${Fmt.number(Fmt.parse(_fundCtrl.text))}%)',
        ),
        m.fundPersonal,
      ),
      CalcLine(_s('本月个税', 'Income tax this month'), m.monthTax, emphasis: true),
      CalcLine(_s('个人扣款合计', 'Total deducted from you'), m.personalTotal, emphasis: true),
      CalcLine(_s('占税前比例', 'Share of gross'), m.personalRate, kind: CalcFieldKind.percent),
      CalcLine(_s('单位缴纳（五险 + 公积金，参考）', 'Employer contributions (insurance + fund, reference)'), m.companySocial + m.companyFund),
      CalcLine(_s('单位总成本', 'Total employer cost'), m.companyCost),
    ];
    return CalcResult(
      headline: _s('本月到手', 'Take-home this month'),
      headlineValue: m.takeHome,
      lines: lines,
      steps: <String>[
        _s(
          '应纳税所得额 = 税前 ${Fmt.money(m.gross)} - 5,000 - 五险 ${Fmt.money(m.socialPersonal)} - 公积金 ${Fmt.money(m.fundPersonal)} - 专项附加 ${Fmt.money(m.additional)} - 其他 ${Fmt.money(m.other)} = ${Fmt.money(m.monthTaxable)}',
          'Taxable income = gross ${Fmt.money(m.gross)} − 5,000 − insurance ${Fmt.money(m.socialPersonal)} − housing fund ${Fmt.money(m.fundPersonal)} − special deductions ${Fmt.money(m.additional)} − other ${Fmt.money(m.other)} = ${Fmt.money(m.monthTaxable)}',
        ),
        _s(
          '累计应纳税所得额 = 本月 ${Fmt.money(m.monthTaxable)} × ${m.monthIndex} 个月 = ${Fmt.money(m.cumulativeTaxable)}',
          'Cumulative taxable income = ${Fmt.money(m.monthTaxable)} × ${m.monthIndex} months = ${Fmt.money(m.cumulativeTaxable)}',
        ),
        _s(
          '累计应纳税额 = ${Fmt.money(m.cumulativeTax)}，前 ${m.monthIndex - 1} 个月已预缴 ${Fmt.money(priorTax)}',
          'Cumulative tax = ${Fmt.money(m.cumulativeTax)}; ${Fmt.money(priorTax)} withheld over the previous ${m.monthIndex - 1} months',
        ),
        _s(
          '本月个税 = 累计应纳税额 - 已预缴 = ${Fmt.money(m.monthTax)}',
          'Tax this month = cumulative tax − tax already withheld = ${Fmt.money(m.monthTax)}',
        ),
        _s(
          '到手 = 税前 ${Fmt.money(m.gross)} - 五险 ${Fmt.money(m.socialPersonal)} - 公积金 ${Fmt.money(m.fundPersonal)} - 个税 ${Fmt.money(m.monthTax)} = ${Fmt.money(m.takeHome)}',
          'Take-home = gross ${Fmt.money(m.gross)} − insurance ${Fmt.money(m.socialPersonal)} − housing fund ${Fmt.money(m.fundPersonal)} − tax ${Fmt.money(m.monthTax)} = ${Fmt.money(m.takeHome)}',
        ),
      ],
      notes: <String>[
        _s(
          '工资薪金按累计预扣预缴：同样的月薪，第 1 个月和第 12 个月的个税不一样，越往后跨档越多，这是正常现象。',
          'Salary tax uses cumulative withholding: the same salary yields a different tax in month 1 and month 12, with more higher brackets later; this is expected.',
        ),
        _s(
          '社保、公积金比例各地不同，有上下限（基数通常为当地社平工资的 60%~300%），这里的比例按你所在城市改。',
          'Social insurance and housing fund rates vary by city and have floors and caps (usually 60%–300% of the local average wage); change the rates here to match your city.',
        ),
        _s(
          '单位缴纳按「五险合计比例 + 公积金比例」参考估算，只用于看公司成本，不代表实际申报数。',
          'Employer contributions are estimated from the combined insurance rate plus the fund rate; they show company cost and are not the filed figures.',
        ),
      ],
      summary: _s(
        '到手 ${Fmt.money(m.takeHome)} · 个税 ${Fmt.money(m.monthTax)}',
        'Take-home ${Fmt.money(m.takeHome)} · tax ${Fmt.money(m.monthTax)}',
      ),
      warning: m.gross > 0 && m.monthTax <= 0
          ? _s('本月应纳税所得额不到起征点，不用预扣个税。', 'Taxable income is below the threshold this month, so no tax is withheld.')
          : null,
    );
  }

  CalcResult _bonusResult() {
    final BonusCompare b = _bonus;
    return CalcResult(
      headline: _s('年终奖更优方案', 'Better bonus method'),
      headlineValue: b.betterSeparate ? b.separateTax : b.mergedExtraTax,
      headlineTextOverride: b.betterSeparate ? _s('单独计税', 'Taxed separately') : _s('并入综合所得', 'Merged into annual income'),
      lines: <CalcLine>[
        CalcLine(_s('年终奖金额', 'Bonus amount'), b.bonus),
        CalcLine(
          _s('单独计税税额（${Fmt.percent(b.bracketRate)} 档）', 'Taxed separately (${Fmt.percent(b.bracketRate)} bracket)'),
          b.separateTax,
        ),
        CalcLine(_s('并入后多缴税额', 'Extra tax if merged'), b.mergedExtraTax),
        CalcLine(_s('少缴税额', 'Tax saved'), b.saving, emphasis: true),
        CalcLine(_s('单独计税合计（工资 + 奖金）', 'Separate method total (salary + bonus)'), b.separateTotal),
        CalcLine(_s('合并计税合计', 'Merged method total'), b.mergedTotal),
      ],
      steps: <String>[
        _s(
          '单独计税：${Fmt.money(b.bonus)} ÷ 12 = ${Fmt.money(b.bonus / 12)}，落 ${Fmt.percent(b.bracketRate)} 档，税额 = ${Fmt.money(b.separateTax)}',
          'Separate: ${Fmt.money(b.bonus)} ÷ 12 = ${Fmt.money(b.bonus / 12)}, in the ${Fmt.percent(b.bracketRate)} bracket, tax = ${Fmt.money(b.separateTax)}',
        ),
        _s(
          '合并计税：全年应纳税所得额加上奖金后，税额增量 = ${Fmt.money(b.mergedExtraTax)}',
          'Merged: adding the bonus to annual taxable income raises the tax by ${Fmt.money(b.mergedExtraTax)}',
        ),
        _s(
          '对比：单独 ${Fmt.money(b.separateTax)} vs 合并 ${Fmt.money(b.mergedExtraTax)}，选${b.betterSeparate ? '单独计税' : '并入综合所得'}，少缴 ${Fmt.money(b.saving)}',
          'Compare: separate ${Fmt.money(b.separateTax)} vs merged ${Fmt.money(b.mergedExtraTax)}; choose ${b.betterSeparate ? 'separate' : 'merged'}, saving ${Fmt.money(b.saving)}',
        ),
      ],
      notes: <String>[
        _s('对比按「这份月薪发满 12 个月」估算全年，实际按你全年收入算。', 'The comparison assumes this salary for all 12 months; your actual annual income decides the result.'),
        _s('年终奖单独计税政策执行至 2027-12-31，一个纳税年度内只能用一次。', 'The separate bonus tax option runs until 31 December 2027 and can be used once per tax year.'),
        _s(
          '奖金在临界点附近（3.6 万、14.4 万、30 万、42 万、66 万、96 万）多发一元可能多缴一大截，值得单独试。',
          'Near the thresholds (36k, 144k, 300k, 420k, 660k, 960k), one extra unit of bonus can trigger a much larger tax bill; worth testing separately.',
        ),
      ],
      summary: b.betterSeparate
          ? _s('单独计税更省 ${Fmt.money(b.saving)}', 'Taxed separately saves ${Fmt.money(b.saving)}')
          : _s('并入综合所得更省 ${Fmt.money(b.saving)}', 'Merging saves ${Fmt.money(b.saving)}'),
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
                    TaxSectionHeader(title: _s('收入与缴费基数', 'Salary and contribution bases')),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'salary_field_gross', _s('税前月薪', 'Gross monthly salary'), _s('应发工资，含绩效奖金', 'Salary before tax, including performance pay'), _grossCtrl, _s('元', 'CNY')),
                          _divider(palette),
                          _row(palette, 'salary_field_socialBase', _s('社保基数', 'Insurance base'), _s('一般等于月薪，受当地上下限约束', 'Usually equals the salary, capped by local limits'), _socialBaseCtrl, _s('元', 'CNY')),
                          _divider(palette),
                          _row(palette, 'salary_field_fundBase', _s('公积金基数', 'Housing fund base'), _s('通常与社保基数一致', 'Usually the same as the insurance base'), _fundBaseCtrl, _s('元', 'CNY')),
                        ],
                      ),
                    ),
                    TaxSectionHeader(
                      title: _s('个人缴费比例', 'Your contribution rates'),
                      subtitle: _s('按你所在城市改，默认是常见比例', 'Adjust to your city; defaults are common rates'),
                    ),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'salary_field_pension', _s('养老保险', 'Pension'), _s('个人比例，常见 8%', 'Personal rate, commonly 8%'), _pensionCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_medical', _s('医疗保险', 'Medical insurance'), _s('个人比例，常见 2%', 'Personal rate, commonly 2%'), _medicalCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_unemployment', _s('失业保险', 'Unemployment insurance'), _s('个人比例，常见 0.5%', 'Personal rate, commonly 0.5%'), _unemploymentCtrl, '%'),
                          _divider(palette),
                          _row(palette, 'salary_field_fund', _s('住房公积金', 'Housing fund'), _s('个人比例，5%~12%', 'Personal rate, 5%–12%'), _fundCtrl, '%'),
                        ],
                      ),
                    ),
                    TaxSectionHeader(title: _s('扣除与月份', 'Deductions and month')),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(
                            palette,
                            'salary_field_additional',
                            _s('专项附加扣除', 'Special deductions'),
                            _s(
                              '子女教育 2000/孩、赡养老人 3000、房贷 1000、租金 1500 等合计',
                              'Child education 2,000 per child, elderly care 3,000, mortgage 1,000, rent 1,500, and so on',
                            ),
                            _additionalCtrl,
                            _s('元', 'CNY'),
                          ),
                          _divider(palette),
                          _row(palette, 'salary_field_other', _s('其他扣除', 'Other deductions'), _s('企业年金、商业健康险等', 'Corporate pension, private health insurance, and so on'), _otherCtrl, _s('元', 'CNY')),
                          _divider(palette),
                          _row(palette, 'salary_field_monthIndex', _s('本年度第几个月', 'Month of the year'), _s('累计预扣用，1 = 一月', 'Used for cumulative withholding; 1 = January'), _monthCtrl, _s('月', 'mo')),
                        ],
                      ),
                    ),
                    TaxSectionHeader(
                      title: _s('单位成本（可选）', 'Employer cost (optional)'),
                      subtitle: _s('看公司为你花了多少，按当地费率改', 'See what the company spends on you; adjust to local rates'),
                    ),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(
                            palette,
                            'salary_field_companySocial',
                            _s('单位五险合计比例', 'Combined employer insurance rate'),
                            _s('养老16 + 医疗8 + 失业0.5 + 工伤0.2，各地略异', 'Pension 16 + medical 8 + unemployment 0.5 + injury 0.2; local rates vary'),
                            _companySocialCtrl,
                            '%',
                          ),
                          _divider(palette),
                          _row(palette, 'salary_field_companyFund', _s('单位公积金比例', 'Employer housing fund rate'), _s('常见与个人同比例', 'Usually the same as the personal rate'), _companyFundCtrl, '%'),
                        ],
                      ),
                    ),
                    TaxSectionHeader(
                      title: _s('年终奖（可选）', 'Year-end bonus (optional)'),
                      subtitle: _s('填 0 就只看月薪', 'Leave 0 to look at salary only'),
                    ),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: _row(palette, 'salary_field_bonus', _s('年终奖金额', 'Bonus amount'), _s('全年一次性奖金', 'One-off annual bonus'), _bonusCtrl, _s('元', 'CNY')),
                    ),
                    TaxSectionHeader(title: _s('算下来', 'Results')),
                    TaxResultCard(
                      key: const ValueKey<String>('salary_result'),
                      result: _monthlyResult(),
                      onCopy: () {
                        final SalaryBreakdown m = _monthly;
                        _copy(
                          _s(
                            '税前 ${Fmt.money(m.gross)}，五险 ${Fmt.money(m.socialPersonal)}，'
                                '公积金 ${Fmt.money(m.fundPersonal)}，个税 ${Fmt.money(m.monthTax)}，'
                                '到手 ${Fmt.money(m.takeHome)}',
                            'Gross ${Fmt.money(m.gross)}, insurance ${Fmt.money(m.socialPersonal)}, '
                                'housing fund ${Fmt.money(m.fundPersonal)}, tax ${Fmt.money(m.monthTax)}, '
                                'take-home ${Fmt.money(m.takeHome)}',
                          ),
                          _s('结果已复制', 'Result copied'),
                        );
                      },
                    ),
                    if (hasBonus) ...<Widget>[
                      TaxSectionHeader(title: _s('年终奖怎么发更划算', 'Which bonus method costs less')),
                      TaxResultCard(
                        key: const ValueKey<String>('salary_bonus_result'),
                        result: _bonusResult(),
                        compact: true,
                        onCopy: () {
                          final BonusCompare b = _bonus;
                          _copy(
                            _s(
                              '年终奖 ${Fmt.money(b.bonus)}：单独计税 ${Fmt.money(b.separateTax)}，'
                                  '并入多缴 ${Fmt.money(b.mergedExtraTax)}，'
                                  '选${b.betterSeparate ? '单独计税' : '并入综合所得'}，少缴 ${Fmt.money(b.saving)}',
                              'Bonus ${Fmt.money(b.bonus)}: separate ${Fmt.money(b.separateTax)}, '
                                  'merged adds ${Fmt.money(b.mergedExtraTax)}; '
                                  'choose ${b.betterSeparate ? 'separate' : 'merged'}, saving ${Fmt.money(b.saving)}',
                            ),
                            _s('结果已复制', 'Result copied'),
                          );
                        },
                      ),
                    ],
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
            tooltip: _s('返回', 'Back'),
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
                  _s('工资到手', 'Take-home pay'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('五险一金 · 个税 · 年终奖对比', 'Insurance · tax · bonus comparison'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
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
              label: _s('月薪 ${Fmt.number(v, decimals: 0)}', 'Salary ${Fmt.number(v, decimals: 0)}'),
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
