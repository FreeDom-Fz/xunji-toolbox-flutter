import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/interest_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 存款 / 理财利息：一次性存入，单利或按年/月/日复利，算到期本息
class InterestPage extends StatefulWidget {
  const InterestPage({super.key});

  @override
  State<InterestPage> createState() => _InterestPageState();
}

class _InterestPageState extends State<InterestPage> {
  InterestMode _mode = InterestMode.simple;

  final TextEditingController _principalCtrl = TextEditingController(text: '100000');
  final TextEditingController _rateCtrl = TextEditingController(text: '2.5');
  final TextEditingController _yearsCtrl = TextEditingController(text: '3');

  InterestResult _result = computeInterest(principal: 100000, annualRate: 0.025, years: 3);

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[_principalCtrl, _rateCtrl, _yearsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _recompute() {
    _result = computeInterest(
      principal: Fmt.parse(_principalCtrl.text),
      annualRate: Fmt.parse(_rateCtrl.text) / 100,
      years: Fmt.parse(_yearsCtrl.text),
      mode: _mode,
    );
  }

  void _update() {
    setState(_recompute);
  }

  void _applyYears(double years) {
    setState(() {
      _yearsCtrl.text = years.toStringAsFixed(0);
      _recompute();
    });
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult get _calcResult {
    final InterestResult r = _result;
    return CalcResult(
      headline: _s('到期本息合计', 'Value at maturity'),
      headlineValue: r.maturity,
      lines: <CalcLine>[
        CalcLine(_s('本金', 'Principal'), r.principal),
        CalcLine(_s('利息', 'Interest'), r.interest, emphasis: true),
        CalcLine(_s('平均每年利息', 'Average interest per year'), r.interestPerYear),
        CalcLine(_s('计息方式', 'Interest method'), 0, textOverride: r.mode.label),
        CalcLine(
          _s('期限（年）', 'Term (years)'),
          r.years,
          textOverride: _s('${Fmt.number(r.years)} 年', '${Fmt.number(r.years)} years'),
        ),
        CalcLine(_s('名义年利率', 'Nominal annual rate'), r.rate, kind: CalcFieldKind.percent),
        CalcLine(_s('等效年化（复利折算）', 'Effective annual rate'), r.effectiveRate, kind: CalcFieldKind.percent),
      ],
      steps: <String>[
        if (r.mode == InterestMode.simple)
          _s(
            '单利：${Fmt.money(r.principal)} × ${Fmt.percent(r.rate)} × ${Fmt.number(r.years)} 年 = ${Fmt.money(r.interest)}',
            'Simple: ${Fmt.money(r.principal)} × ${Fmt.percent(r.rate)} × ${Fmt.number(r.years)} years = ${Fmt.money(r.interest)}',
          )
        else if (r.mode == InterestMode.yearly)
          _s(
            '按年复利：${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate)})^${Fmt.number(r.years)} = ${Fmt.money(r.maturity)}',
            'Yearly compound: ${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate)})^${Fmt.number(r.years)} = ${Fmt.money(r.maturity)}',
          )
        else if (r.mode == InterestMode.monthly)
          _s(
            '按月复利：${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate / 12)})^${(r.years * 12).round()} 期 = ${Fmt.money(r.maturity)}',
            'Monthly compound: ${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate / 12)})^${(r.years * 12).round()} periods = ${Fmt.money(r.maturity)}',
          )
        else
          _s(
            '按日复利：${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate / 365)})^${(r.years * 365).round()} 天 = ${Fmt.money(r.maturity)}',
            'Daily compound: ${Fmt.money(r.principal)} × (1 + ${Fmt.percent(r.rate / 365)})^${(r.years * 365).round()} days = ${Fmt.money(r.maturity)}',
          ),
        _s(
          '利息 = 本息 ${Fmt.money(r.maturity)} - 本金 ${Fmt.money(r.principal)} = ${Fmt.money(r.interest)}',
          'Interest = value ${Fmt.money(r.maturity)} − principal ${Fmt.money(r.principal)} = ${Fmt.money(r.interest)}',
        ),
      ],
      notes: <String>[
        _s(
          '银行整存整取一般是单利；货币基金、理财的「七日年化 / 成立以来年化」更接近按日复利，但收益不保证。',
          'Bank term deposits are usually simple interest; the seven-day or since-inception yield quoted by funds is closer to daily compounding, but returns are not guaranteed.',
        ),
        _s(
          '这里不含利息税、申购赎回费、管理费，也不含定投（每月追加）；实际到手以产品合同为准。',
          'Interest tax, subscription and redemption fees, management fees and regular top-ups are not included; the product contract decides the actual payout.',
        ),
        _s('期限不满一年直接填小数，例如 8 个月填 0.67。', 'For terms under a year, enter a decimal: 8 months is 0.67.'),
      ],
      summary: _s(
        '到期 ${Fmt.money(r.maturity)} · 利息 ${Fmt.money(r.interest)}',
        'Maturity ${Fmt.money(r.maturity)} · interest ${Fmt.money(r.interest)}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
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
                    TaxSectionHeader(
                      title: _s('计息方式', 'Interest method'),
                      subtitle: _s('定期存款多为单利，理财年化更接近复利', 'Term deposits usually use simple interest; fund yields are closer to compounding'),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final InterestMode m in InterestMode.values)
                          _chip(
                            palette,
                            key: ValueKey<String>('interest_mode_${m.name}'),
                            label: m.label,
                            selected: _mode == m,
                            onTap: () {
                              _mode = m;
                              _update();
                            },
                          ),
                      ],
                    ),
                    TaxSectionHeader(title: _s('本金与利率', 'Principal and rate')),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'interest_field_principal', _s('本金', 'Principal'), _s('存入金额', 'Amount deposited'), _principalCtrl, _s('元', 'CNY')),
                          _divider(palette),
                          _row(palette, 'interest_field_rate', _s('年利率', 'Annual rate'), _s('如 2.5 表示 2.5%', '2.5 means 2.5%'), _rateCtrl, '%'),
                          _divider(palette),
                          _row(
                            palette,
                            'interest_field_years',
                            _s('期限', 'Term'),
                            _s('不满一年填小数，0.67 约等于 8 个月', 'Under a year, use a decimal: 0.67 is about 8 months'),
                            _yearsCtrl,
                            _s('年', 'yr'),
                          ),
                        ],
                      ),
                    ),
                    TaxSectionHeader(title: _s('常见期限', 'Common terms')),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final double y in <double>[1, 3, 5, 10])
                          _chip(
                            palette,
                            key: ValueKey<String>('interest_years_${y.toInt()}'),
                            label: _s('${y.toInt()} 年', '${y.toInt()} yr'),
                            selected: false,
                            onTap: () => _applyYears(y),
                          ),
                      ],
                    ),
                    TaxSectionHeader(title: _s('算下来', 'Results')),
                    TaxResultCard(
                      key: const ValueKey<String>('interest_result'),
                      result: _calcResult,
                      onCopy: () {
                        final InterestResult r = _result;
                        _copy(
                          _s(
                            '本金 ${Fmt.money(r.principal)}，${r.mode.label}，${Fmt.number(r.years)} 年，'
                                '到期本息 ${Fmt.money(r.maturity)}，利息 ${Fmt.money(r.interest)}',
                            'Principal ${Fmt.money(r.principal)}, ${r.mode.label}, ${Fmt.number(r.years)} years, '
                                'value at maturity ${Fmt.money(r.maturity)}, interest ${Fmt.money(r.interest)}',
                          ),
                        );
                      },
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
                  _s('存款 / 理财利息', 'Savings interest'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('单利 · 复利 · 到期本息', 'Simple · compound · value at maturity'),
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

  Widget _chip(
    AppPalette palette, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? palette.brandBlue.withValues(alpha: 0.55) : palette.cardStroke),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.brandBlueDark : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}
