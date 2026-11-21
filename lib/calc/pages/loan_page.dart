import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/loan_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 贷款计算：房贷 / 车贷，等额本息与等额本金，逐月明细 + 提前还款测算
class LoanPage extends StatefulWidget {
  const LoanPage({super.key});

  @override
  State<LoanPage> createState() => _LoanPageState();
}

class _LoanPageState extends State<LoanPage> {
  static final List<_LoanPreset> _presets = <_LoanPreset>[
    _LoanPreset(_s('房贷 100 万 · 30 年 · 3.1%', 'Mortgage 1M · 30 yr · 3.1%'), 1000000, '3.1', 30),
    _LoanPreset(_s('车贷 15 万 · 3 年 · 4.5%', 'Car loan 150k · 3 yr · 4.5%'), 150000, '4.5', 3),
    _LoanPreset(_s('消费贷 5 万 · 2 年 · 7.2%', 'Personal loan 50k · 2 yr · 7.2%'), 50000, '7.2', 2),
  ];

  final TextEditingController _principalCtrl = TextEditingController(text: '1000000');
  final TextEditingController _rateCtrl = TextEditingController(text: '3.1');
  final TextEditingController _yearsCtrl = TextEditingController(text: '30');
  final TextEditingController _feeCtrl = TextEditingController();
  final TextEditingController _prepayCtrl = TextEditingController();
  final TextEditingController _prepayPeriodCtrl = TextEditingController(text: '12');

  RepayMethod _method = RepayMethod.equalPayment;
  PrepayStrategy _strategy = PrepayStrategy.shortenTerm;
  bool _prepayOn = false;
  bool _showAllRows = false;

  LoanSchedule? _base;
  PrepayOutcome? _prepay;

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void dispose() {
    _principalCtrl.dispose();
    _rateCtrl.dispose();
    _yearsCtrl.dispose();
    _feeCtrl.dispose();
    _prepayCtrl.dispose();
    _prepayPeriodCtrl.dispose();
    super.dispose();
  }

  double get _principal => Fmt.parse(_principalCtrl.text);

  double get _annualRate => Fmt.parse(_rateCtrl.text) / 100;

  double get _years => Fmt.parse(_yearsCtrl.text);

  double get _fee => Fmt.parse(_feeCtrl.text);

  void _recompute() {
    int months = (_years * 12).round();
    if (months > 600) months = 600;
    final double principal = _principal;
    if (principal <= 0 || months <= 0) {
      _base = null;
      _prepay = null;
      return;
    }
    final LoanSchedule base = buildLoanSchedule(
      principal: principal,
      annualRate: _annualRate,
      months: months,
      method: _method,
    );
    _base = base;
    if (_prepayOn) {
      _prepay = simulatePrepayment(
        principal: principal,
        annualRate: _annualRate,
        months: months,
        method: _method,
        prepayAmount: Fmt.parse(_prepayCtrl.text),
        afterPeriod: Fmt.parse(_prepayPeriodCtrl.text).round(),
        strategy: _strategy,
      );
    } else {
      _prepay = null;
    }
  }

  void _update() {
    setState(() {
      _showAllRows = false;
      _recompute();
    });
  }

  void _applyPreset(_LoanPreset preset) {
    _principalCtrl.text = preset.principal.toStringAsFixed(0);
    _rateCtrl.text = preset.rateText;
    _yearsCtrl.text = preset.years.toString();
    _update();
  }

  void _reset() {
    _applyPreset(_presets.first);
    _feeCtrl.text = '';
    _prepayCtrl.text = '';
    _prepayPeriodCtrl.text = '12';
    _prepayOn = false;
    setState(_recompute);
  }

  void _toast(String text) {
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  void _copy() {
    final LoanSchedule? base = _base;
    if (base == null) {
      _toast(_s('先填贷款金额和年限', 'Fill in the loan amount and term first'));
      return;
    }
    final StringBuffer buf = StringBuffer(
      _s(
        '贷款 ${Fmt.money(_principal)} · ${Fmt.number(_years, decimals: 0)} 年 · 年利率 ${Fmt.percent(_annualRate)}'
            ' · ${_method == RepayMethod.equalPayment ? '等额本息' : '等额本金'}',
        'Loan ${Fmt.money(_principal)} · ${Fmt.number(_years, decimals: 0)} years · rate ${Fmt.percent(_annualRate)}'
            ' · ${_method == RepayMethod.equalPayment ? 'equal payment' : 'equal principal'}',
      ),
    );
    buf.write(_s(
      '\n${_method == RepayMethod.equalPayment ? '月供' : '首月月供'}：${Fmt.money(base.monthlyPayment)}',
      '\n${_method == RepayMethod.equalPayment ? 'Monthly payment' : 'First month payment'}: ${Fmt.money(base.monthlyPayment)}',
    ));
    if (_method == RepayMethod.equalPrincipal) {
      buf.write(_s(
        '\n末月月供：${Fmt.money(base.lastPayment)}',
        '\nLast month payment: ${Fmt.money(base.lastPayment)}',
      ));
    }
    buf.write(_s(
      '\n总利息：${Fmt.money(base.totalInterest)}',
      '\nTotal interest: ${Fmt.money(base.totalInterest)}',
    ));
    buf.write(_s(
      '\n总还款：${Fmt.money(base.totalPayment)}',
      '\nTotal payment: ${Fmt.money(base.totalPayment)}',
    ));
    final PrepayOutcome? o = _prepay;
    if (o != null && o.prepayAmount > 0) {
      buf.write(_s(
        '\n提前还款 ${Fmt.money(o.prepayAmount)}（第 ${o.paidPeriods} 期后）',
        '\nPrepayment ${Fmt.money(o.prepayAmount)} (after period ${o.paidPeriods})',
      ));
      buf.write(_s(
        '\n可省利息：${Fmt.money(o.interestSaved)}',
        '\nInterest saved: ${Fmt.money(o.interestSaved)}',
      ));
      if (o.settled) {
        buf.write(_s('\n已一次性结清', '\nPaid off in full'));
      } else {
        buf.write(
          _s(
            '\n${_strategy == PrepayStrategy.shortenTerm ? '缩短至 ${o.newRemainingMonths} 期' : '新月供 ${Fmt.money(o.newMonthlyPayment)}'}',
            '\n${_strategy == PrepayStrategy.shortenTerm ? 'Shortened to ${o.newRemainingMonths} periods' : 'New payment ${Fmt.money(o.newMonthlyPayment)}'}',
          ),
        );
      }
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    _toast(_s('结果已复制', 'Result copied'));
  }

  CalcResult? get _result {
    final LoanSchedule? base = _base;
    if (base == null) return null;
    final List<CalcLine> lines = <CalcLine>[];
    if (_method == RepayMethod.equalPrincipal) {
      lines.add(CalcLine(_s('末月月供', 'Last month payment'), base.lastPayment));
      lines.add(CalcLine(_s('月供递减', 'Monthly decrease'), base.firstPayment - base.lastPayment));
    }
    lines.add(CalcLine(_s('总还款', 'Total payment'), base.totalPayment));
    lines.add(CalcLine(_s('利息占本金', 'Interest share of principal'), base.interestRatio, kind: CalcFieldKind.percent));
    lines.add(CalcLine(_s('还款期数', 'Number of periods'), base.rows.length.toDouble(), kind: CalcFieldKind.count, note: _s('期', 'periods')));
    final double fee = _fee;
    if (fee > 0) {
      lines.add(CalcLine(_s('手续费 / 服务费', 'Fee / service charge'), fee));
      lines.add(
        CalcLine(
          _s('手续费折合年化', 'Fee as annual rate'),
          feeToAnnualRate(principal: _principal, fee: fee, months: base.rows.length),
          kind: CalcFieldKind.percent,
          note: _s('单利近似，非银行挂牌利率', 'Simple-interest approximation, not a posted bank rate'),
        ),
      );
    }

    final List<String> steps = _method == RepayMethod.equalPayment
        ? <String>[
            _s(
              '月利率 = 年利率 ÷ 12 = ${Fmt.percent(_annualRate / 12)}',
              'Monthly rate = annual rate ÷ 12 = ${Fmt.percent(_annualRate / 12)}',
            ),
            _s(
              '月供 = 本金 × 月利率 × (1+月利率)^期数 ÷ ((1+月利率)^期数 − 1)',
              'Payment = principal × monthly rate × (1 + monthly rate)^periods ÷ ((1 + monthly rate)^periods − 1)',
            ),
            _s('总利息 = 月供 × 期数 − 本金', 'Total interest = payment × periods − principal'),
          ]
        : <String>[
            _s(
              '每期本金 = 本金 ÷ 期数 = ${Fmt.money(_principal / base.rows.length)}',
              'Principal per period = principal ÷ periods = ${Fmt.money(_principal / base.rows.length)}',
            ),
            _s('每期利息 = 剩余本金 × 月利率', 'Interest per period = remaining principal × monthly rate'),
            _s('每期月供 = 当期本金 + 当期利息，逐月递减', 'Payment per period = principal + interest, falling each month'),
          ];

    String? warning;
    if (_years * 12 > 600) {
      warning = _s('年限超过 50 年，已按 50 年（600 期）计算', 'The term exceeds 50 years; capped at 50 years (600 periods)');
    } else if (_prepayOn && _prepay != null && _prepay!.prepayAmount <= 0) {
      warning = _s('已开启提前还款，填上金额才会出对比结果', 'Prepayment is on; enter an amount to see the comparison');
    }

    return CalcResult(
      headline: _s('总利息', 'Total interest'),
      headlineValue: base.totalInterest,
      lines: lines,
      steps: steps,
      notes: <String>[
        _s(
          '年利率按名义年利率、按月计息；银行实际按日计息，结果会有几元差异。',
          'The annual rate is nominal and compounded monthly; banks count by day, so results may differ by a few currency units.',
        ),
        _s(
          '不含保险费、评估费、担保费等；提前还款是否收违约金以合同为准。',
          'Insurance, appraisal and guarantee fees are excluded; whether prepayment is penalised follows the contract.',
        ),
      ],
      summary: _s(
        '${Fmt.count(_years)} 年 · 月供 ${Fmt.money(base.monthlyPayment)} · 总利息 ${Fmt.money(base.totalInterest)}',
        '${Fmt.count(_years)} years · payment ${Fmt.money(base.monthlyPayment)} · total interest ${Fmt.money(base.totalInterest)}',
      ),
      warning: warning,
    );
  }

  CalcResult? get _prepayResult {
    final PrepayOutcome? o = _prepay;
    if (o == null || o.prepayAmount <= 0) return null;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine(_s('冲减本金', 'Principal reduced'), o.prepayAmount, emphasis: true),
      CalcLine(_s('已还期数', 'Periods paid'), o.paidPeriods.toDouble(), kind: CalcFieldKind.count),
      CalcLine(_s('已付利息', 'Interest paid'), o.paidInterest),
      CalcLine(_s('剩余期数', 'Remaining periods'), o.newRemainingMonths.toDouble(), kind: CalcFieldKind.count),
      if (!o.settled)
        CalcLine(
          _method == RepayMethod.equalPayment ? _s('新月供', 'New payment') : _s('新月供（首月）', 'New payment (first month)'),
          o.newMonthlyPayment,
          emphasis: true,
        ),
      CalcLine(_s('剩余利息', 'Remaining interest'), o.after.totalInterest),
    ];
    return CalcResult(
      headline: o.settled ? _s('结清可省利息', 'Interest saved by paying off') : _s('提前还款可省利息', 'Interest saved by prepaying'),
      headlineValue: o.interestSaved,
      lines: lines,
      steps: <String>[
        _s(
          '先按原计划还到第 ${o.paidPeriods} 期，取出剩余本金',
          'Pay the original plan up to period ${o.paidPeriods}, then take the remaining principal',
        ),
        _s(
          '用 ${Fmt.money(o.prepayAmount)} 冲减本金后再重算剩余还款',
          'Reduce the principal by ${Fmt.money(o.prepayAmount)} and recalculate what is left',
        ),
        _s(
          '省下的利息 = 原计划总利息 − 已付利息 − 剩余利息',
          'Interest saved = original total interest − interest paid − remaining interest',
        ),
      ],
      notes: <String>[
        if (_strategy == PrepayStrategy.shortenTerm)
          _s('缩短期限：月供不变，还款期数变少，总利息省得更多。', 'Shorten the term: the payment stays the same, periods fall, and more interest is saved.')
        else
          _s('降低月供：期限不变，月供变小，手头现金流更宽松。', 'Lower the payment: the term stays the same, the payment drops, and cash flow is easier.'),
        _s('提前还款可能收取违约金或手续费，实际以贷款合同为准。', 'Prepayment may carry a penalty or fee; the loan contract is the final word.'),
      ],
      summary: _s(
        '省利息 ${Fmt.money(o.interestSaved)}${o.settled ? ' · 已结清' : ''}',
        'Interest saved ${Fmt.money(o.interestSaved)}${o.settled ? ' · paid off' : ''}',
      ),
      warning: o.settled ? _s('本次提前还款已结清，之后不再有月供。', 'This prepayment cleared the loan; no further payments are due.') : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(palette),
            _buildSummary(palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPresets(palette),
                    TaxSectionHeader(title: _s('贷款参数', 'Loan details'), subtitle: _s('改动即重算，不用点计算按钮', 'Recalculates as you type; no button to press')),
                    _buildLoanCard(palette),
                    TaxSectionHeader(title: _s('提前还款', 'Prepayment'), subtitle: _s('一次性还一笔，看看能省多少', 'Pay a lump sum and see what it saves')),
                    _buildPrepayCard(palette),
                    if (_result != null) ...[
                      TaxSectionHeader(title: _s('测算结果', 'Results')),
                      TaxResultCard(result: _result!, onCopy: _copy),
                    ],
                    if (_prepayResult != null) ...[
                      TaxSectionHeader(title: _s('提前还款对比', 'Prepayment comparison')),
                      TaxResultCard(result: _prepayResult!, compact: true),
                    ],
                    if (_base != null) ...[
                      TaxSectionHeader(
                        title: _s('还款明细', 'Amortisation schedule'),
                        subtitle: _s('共 ${_base!.rows.length} 期 · 单位：元', '${_base!.rows.length} periods · unit: RMB'),
                        trailing: TextButton(
                          onPressed: () => setState(() => _showAllRows = !_showAllRows),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: palette.brandBlueDark,
                          ),
                          child: Text(
                            _showAllRows ? _s('只看前 12 期', 'First 12 only') : _s('展开全部', 'Show all'),
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      _buildScheduleTable(palette, _base!),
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
        children: [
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
              children: [
                Text(
                  _s('贷款计算', 'Loans'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('房贷 / 车贷 · 等额本息·本金 · 提前还款', 'Mortgage / car loan · equal payment or principal · prepayment'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _reset,
            tooltip: _s('重置', 'Reset'),
            icon: Icon(Icons.restart_alt_rounded, size: 20, color: palette.textSecondary),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildSummary(AppPalette palette) {
    final LoanSchedule? base = _base;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 10, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.cardStroke)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  base == null ? _s('结果', 'Result') : (_method == RepayMethod.equalPayment ? _s('每月月供', 'Monthly payment') : _s('首月月供', 'First month payment')),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
                const SizedBox(height: 1),
                Text(
                  base == null ? '—' : Fmt.money(base.monthlyPayment),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  base == null
                      ? _s('填入金额、利率、年限', 'Enter amount, rate and term')
                      : _s(
                          '总利息 ${Fmt.money(base.totalInterest)} · 总还款 ${Fmt.money(base.totalPayment)}',
                          'Interest ${Fmt.money(base.totalInterest)} · total ${Fmt.money(base.totalPayment)}',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _copy,
            tooltip: _s('复制结果', 'Copy result'),
            icon: Icon(Icons.copy_rounded, size: 18, color: palette.textSecondary),
            constraints: const BoxConstraints.tightFor(width: 38, height: 38),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _buildPresets(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final _LoanPreset preset in _presets)
            InkWell(
              key: ValueKey<String>('loan_preset_${preset.years}_${preset.principal.toInt()}'),
              onTap: () => _applyPreset(preset),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: palette.surfaceContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.cardStroke),
                ),
                child: Text(preset.label, style: TextStyle(fontSize: 12.5, color: palette.textSecondary)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoanCard(AppPalette palette) {
    return TaxCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _numberRow(
            palette,
            fieldKey: 'loan_field_principal',
            label: _s('贷款金额', 'Loan amount'),
            hint: _s('车贷、消费贷填实际放款额', 'For car and personal loans, enter the amount disbursed'),
            controller: _principalCtrl,
            suffix: _s('元', 'CNY'),
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_rate',
            label: _s('年利率', 'Annual rate'),
            hint: _s('名义年利率，如 3.1', 'Nominal annual rate, e.g. 3.1'),
            controller: _rateCtrl,
            suffix: '%',
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_years',
            label: _s('贷款年限', 'Loan term'),
            hint: _s('月供按期数算，年限 × 12 = 期数', 'Payments are counted in months: term × 12 = periods'),
            controller: _yearsCtrl,
            suffix: _s('年', 'yr'),
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_fee',
            label: _s('手续费 / 服务费', 'Fee / service charge'),
            hint: _s('免息车贷填这里，折算年化便于比价', 'For interest-free car loans, enter the fee; the annualised figure helps compare offers'),
            controller: _feeCtrl,
            suffix: _s('元', 'CNY'),
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s('还款方式', 'Repayment method'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _choice(
                      palette,
                      key: const ValueKey<String>('loan_method_equalPayment'),
                      label: _s('等额本息', 'Equal payment'),
                      selected: _method == RepayMethod.equalPayment,
                      onTap: () {
                        _method = RepayMethod.equalPayment;
                        _update();
                      },
                    ),
                    _choice(
                      palette,
                      key: const ValueKey<String>('loan_method_equalPrincipal'),
                      label: _s('等额本金', 'Equal principal'),
                      selected: _method == RepayMethod.equalPrincipal,
                      onTap: () {
                        _method = RepayMethod.equalPrincipal;
                        _update();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrepayCard(AppPalette palette) {
    return TaxCard(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_s('计算提前还款', 'Calculate prepayment'), style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                      Text(_s('一次性还一笔，看省多少利息', 'Pay a lump sum and see the interest saved'), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                    ],
                  ),
                ),
                Switch.adaptive(
                  key: const ValueKey<String>('loan_prepay_switch'),
                  value: _prepayOn,
                  activeTrackColor: palette.brandBlue,
                  onChanged: (bool v) {
                    _prepayOn = v;
                    _update();
                  },
                ),
              ],
            ),
          ),
          if (_prepayOn) ...[
            _divider(palette),
            _numberRow(
              palette,
              fieldKey: 'loan_field_prepay',
              label: _s('提前还款金额', 'Prepayment amount'),
              hint: _s('一次还多少本金', 'How much principal to repay at once'),
              controller: _prepayCtrl,
              suffix: _s('元', 'CNY'),
              onChanged: (_) => _update(),
            ),
            _divider(palette),
            _numberRow(
              palette,
              fieldKey: 'loan_field_period',
              label: _s('第几期后提前还', 'Prepay after which period'),
              hint: _s('已经正常还了几个月', 'How many payments have already been made'),
              controller: _prepayPeriodCtrl,
              suffix: _s('期', 'mo'),
              onChanged: (_) => _update(),
            ),
            _divider(palette),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _s('还完之后', 'After prepayment'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _choice(
                        palette,
                        key: const ValueKey<String>('loan_prepay_shorten'),
                        label: _s('缩短期限', 'Shorten the term'),
                        selected: _strategy == PrepayStrategy.shortenTerm,
                        onTap: () {
                          _strategy = PrepayStrategy.shortenTerm;
                          _update();
                        },
                      ),
                      _choice(
                        palette,
                        key: const ValueKey<String>('loan_prepay_reduce'),
                        label: _s('降低月供', 'Lower the payment'),
                        selected: _strategy == PrepayStrategy.reducePayment,
                        onTap: () {
                          _strategy = PrepayStrategy.reducePayment;
                          _update();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScheduleTable(AppPalette palette, LoanSchedule schedule) {
    final List<LoanPeriod> rows = _showAllRows ? schedule.rows : schedule.rows.take(12).toList();
    return TaxCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tableRow(
            palette,
            cells: <String>[
              _s('期', 'No'),
              _s('月供', 'Payment'),
              _s('本金', 'Principal'),
              _s('利息', 'Interest'),
              _s('剩余', 'Balance'),
            ],
            isHeader: true,
          ),
          Container(height: 1, color: palette.cardStroke),
          for (int i = 0; i < rows.length; i++)
            _tableRow(
              palette,
              cells: <String>[
                '${rows[i].index}',
                Fmt.number(rows[i].payment),
                Fmt.number(rows[i].principalPart),
                Fmt.number(rows[i].interest),
                Fmt.number(rows[i].balance),
              ],
              shaded: i.isOdd,
            ),
          if (!_showAllRows && schedule.rows.length > rows.length)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 2),
              child: Text(
                _s(
                  '已显示前 ${rows.length} 期，另有 ${schedule.rows.length - rows.length} 期',
                  'Showing the first ${rows.length} periods; ${schedule.rows.length - rows.length} more',
                ),
                style: TextStyle(fontSize: 11, color: palette.textTertiary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tableRow(AppPalette palette, {required List<String> cells, bool isHeader = false, bool shaded = false}) {
    const List<int> flexes = <int>[3, 7, 6, 6, 7];
    return Container(
      color: shaded ? palette.surfaceContainer.withValues(alpha: 0.5) : null,
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Row(
        children: [
          for (int i = 0; i < cells.length; i++)
            Expanded(
              flex: flexes[i],
              child: Text(
                cells[i],
                textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isHeader ? 11 : 11.5,
                  fontWeight: isHeader ? FontWeight.w600 : FontWeight.w400,
                  color: isHeader ? palette.textTertiary : palette.textSecondary,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _numberRow(
    AppPalette palette, {
    required String fieldKey,
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    String? hint,
    String? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                if (hint != null && hint.isNotEmpty)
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
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppPalette palette) => Container(height: 1, color: palette.cardStroke);

  Widget _choice(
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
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

class _LoanPreset {
  const _LoanPreset(this.label, this.principal, this.rateText, this.years);

  final String label;
  final double principal;

  /// 输入框里显示的利率文本（3.1 而不是 3.10）
  final String rateText;
  final int years;
}
