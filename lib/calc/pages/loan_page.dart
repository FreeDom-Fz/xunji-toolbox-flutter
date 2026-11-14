import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../engine/loan_engine.dart';

/// 贷款计算：房贷 / 车贷，等额本息与等额本金，逐月明细 + 提前还款测算
class LoanPage extends StatefulWidget {
  const LoanPage({super.key});

  @override
  State<LoanPage> createState() => _LoanPageState();
}

class _LoanPageState extends State<LoanPage> {
  static const List<_LoanPreset> _presets = <_LoanPreset>[
    _LoanPreset('房贷 100 万 · 30 年 · 3.1%', 1000000, '3.1', 30),
    _LoanPreset('车贷 15 万 · 3 年 · 4.5%', 150000, '4.5', 3),
    _LoanPreset('消费贷 5 万 · 2 年 · 7.2%', 50000, '7.2', 2),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  void _copy() {
    final LoanSchedule? base = _base;
    if (base == null) {
      _toast('先填贷款金额和年限');
      return;
    }
    final StringBuffer buf = StringBuffer(
      '贷款 ${Fmt.money(_principal)} · ${Fmt.number(_years, decimals: 0)} 年 · 年利率 ${Fmt.percent(_annualRate)}'
      ' · ${_method == RepayMethod.equalPayment ? '等额本息' : '等额本金'}',
    );
    buf.write('\n${_method == RepayMethod.equalPayment ? '月供' : '首月月供'}：${Fmt.money(base.monthlyPayment)}');
    if (_method == RepayMethod.equalPrincipal) {
      buf.write('\n末月月供：${Fmt.money(base.lastPayment)}');
    }
    buf.write('\n总利息：${Fmt.money(base.totalInterest)}');
    buf.write('\n总还款：${Fmt.money(base.totalPayment)}');
    final PrepayOutcome? o = _prepay;
    if (o != null && o.prepayAmount > 0) {
      buf.write('\n提前还款 ${Fmt.money(o.prepayAmount)}（第 ${o.paidPeriods} 期后）');
      buf.write('\n可省利息：${Fmt.money(o.interestSaved)}');
      if (o.settled) {
        buf.write('\n已一次性结清');
      } else {
        buf.write(
          '\n${_strategy == PrepayStrategy.shortenTerm ? '缩短至 ${o.newRemainingMonths} 期' : '新月供 ${Fmt.money(o.newMonthlyPayment)}'}',
        );
      }
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    _toast('结果已复制');
  }

  CalcResult? get _result {
    final LoanSchedule? base = _base;
    if (base == null) return null;
    final List<CalcLine> lines = <CalcLine>[];
    if (_method == RepayMethod.equalPrincipal) {
      lines.add(CalcLine('末月月供', base.lastPayment));
      lines.add(CalcLine('月供递减', base.firstPayment - base.lastPayment));
    }
    lines.add(CalcLine('总还款', base.totalPayment));
    lines.add(CalcLine('利息占本金', base.interestRatio, kind: CalcFieldKind.percent));
    lines.add(CalcLine('还款期数', base.rows.length.toDouble(), kind: CalcFieldKind.count, note: '期'));
    final double fee = _fee;
    if (fee > 0) {
      lines.add(CalcLine('手续费 / 服务费', fee));
      lines.add(
        CalcLine(
          '手续费折合年化',
          feeToAnnualRate(principal: _principal, fee: fee, months: base.rows.length),
          kind: CalcFieldKind.percent,
          note: '单利近似，非银行挂牌利率',
        ),
      );
    }

    final List<String> steps = _method == RepayMethod.equalPayment
        ? <String>[
            '月利率 = 年利率 ÷ 12 = ${Fmt.percent(_annualRate / 12)}',
            '月供 = 本金 × 月利率 × (1+月利率)^期数 ÷ ((1+月利率)^期数 − 1)',
            '总利息 = 月供 × 期数 − 本金',
          ]
        : <String>[
            '每期本金 = 本金 ÷ 期数 = ${Fmt.money(_principal / base.rows.length)}',
            '每期利息 = 剩余本金 × 月利率',
            '每期月供 = 当期本金 + 当期利息，逐月递减',
          ];

    String? warning;
    if (_years * 12 > 600) {
      warning = '年限超过 50 年，已按 50 年（600 期）计算';
    } else if (_prepayOn && _prepay != null && _prepay!.prepayAmount <= 0) {
      warning = '已开启提前还款，填上金额才会出对比结果';
    }

    return CalcResult(
      headline: '总利息',
      headlineValue: base.totalInterest,
      lines: lines,
      steps: steps,
      notes: const <String>['年利率按名义年利率、按月计息；银行实际按日计息，结果会有几元差异。', '不含保险费、评估费、担保费等；提前还款是否收违约金以合同为准。'],
      summary: '${Fmt.count(_years)} 年 · 月供 ${Fmt.money(base.monthlyPayment)} · 总利息 ${Fmt.money(base.totalInterest)}',
      warning: warning,
    );
  }

  CalcResult? get _prepayResult {
    final PrepayOutcome? o = _prepay;
    if (o == null || o.prepayAmount <= 0) return null;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine('冲减本金', o.prepayAmount, emphasis: true),
      CalcLine('已还期数', o.paidPeriods.toDouble(), kind: CalcFieldKind.count),
      CalcLine('已付利息', o.paidInterest),
      CalcLine('剩余期数', o.newRemainingMonths.toDouble(), kind: CalcFieldKind.count),
      if (!o.settled)
        CalcLine(_method == RepayMethod.equalPayment ? '新月供' : '新月供（首月）', o.newMonthlyPayment, emphasis: true),
      CalcLine('剩余利息', o.after.totalInterest),
    ];
    return CalcResult(
      headline: o.settled ? '结清可省利息' : '提前还款可省利息',
      headlineValue: o.interestSaved,
      lines: lines,
      steps: <String>[
        '先按原计划还到第 ${o.paidPeriods} 期，取出剩余本金',
        '用 ${Fmt.money(o.prepayAmount)} 冲减本金后再重算剩余还款',
        '省下的利息 = 原计划总利息 − 已付利息 − 剩余利息',
      ],
      notes: <String>[
        if (_strategy == PrepayStrategy.shortenTerm) '缩短期限：月供不变，还款期数变少，总利息省得更多。' else '降低月供：期限不变，月供变小，手头现金流更宽松。',
        '提前还款可能收取违约金或手续费，实际以贷款合同为准。',
      ],
      summary: '省利息 ${Fmt.money(o.interestSaved)}${o.settled ? ' · 已结清' : ''}',
      warning: o.settled ? '本次提前还款已结清，之后不再有月供。' : null,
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
                    const TaxSectionHeader(title: '贷款参数', subtitle: '改动即重算，不用点计算按钮'),
                    _buildLoanCard(palette),
                    const TaxSectionHeader(title: '提前还款', subtitle: '一次性还一笔，看看能省多少'),
                    _buildPrepayCard(palette),
                    if (_result != null) ...[
                      const TaxSectionHeader(title: '测算结果'),
                      TaxResultCard(result: _result!, onCopy: _copy),
                    ],
                    if (_prepayResult != null) ...[
                      const TaxSectionHeader(title: '提前还款对比'),
                      TaxResultCard(result: _prepayResult!, compact: true),
                    ],
                    if (_base != null) ...[
                      TaxSectionHeader(
                        title: '还款明细',
                        subtitle: '共 ${_base!.rows.length} 期 · 单位：元',
                        trailing: TextButton(
                          onPressed: () => setState(() => _showAllRows = !_showAllRows),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: palette.brandBlueDark,
                          ),
                          child: Text(
                            _showAllRows ? '只看前 12 期' : '展开全部',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      _buildScheduleTable(palette, _base!),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      '口径：年利率为名义年利率，按月计息（月利率 = 年利率 ÷ 12），'
                      '与实际银行按日计息会有几元差异；不含保险费、评估费、担保费。\n'
                      '提前还款结果按「先还到指定期数、再冲减本金」模拟，实际以银行还款计划为准。\n'
                      '计算结果仅供参考，不构成贷款或投资建议。',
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
        children: [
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
              children: [
                Text(
                  '贷款计算',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text('房贷 / 车贷 · 等额本息·本金 · 提前还款', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
          IconButton(
            onPressed: _reset,
            tooltip: '重置',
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
                  base == null ? '结果' : (_method == RepayMethod.equalPayment ? '每月月供' : '首月月供'),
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
                      ? '填入金额、利率、年限'
                      : '总利息 ${Fmt.money(base.totalInterest)} · 总还款 ${Fmt.money(base.totalPayment)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _copy,
            tooltip: '复制结果',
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
            label: '贷款金额',
            hint: '车贷、消费贷填实际放款额',
            controller: _principalCtrl,
            suffix: '元',
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_rate',
            label: '年利率',
            hint: '名义年利率，如 3.1',
            controller: _rateCtrl,
            suffix: '%',
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_years',
            label: '贷款年限',
            hint: '月供按期数算，年限 × 12 = 期数',
            controller: _yearsCtrl,
            suffix: '年',
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          _numberRow(
            palette,
            fieldKey: 'loan_field_fee',
            label: '手续费 / 服务费',
            hint: '免息车贷填这里，折算年化便于比价',
            controller: _feeCtrl,
            suffix: '元',
            onChanged: (_) => _update(),
          ),
          _divider(palette),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '还款方式',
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
                      label: '等额本息',
                      selected: _method == RepayMethod.equalPayment,
                      onTap: () {
                        _method = RepayMethod.equalPayment;
                        _update();
                      },
                    ),
                    _choice(
                      palette,
                      key: const ValueKey<String>('loan_method_equalPrincipal'),
                      label: '等额本金',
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
                      Text('计算提前还款', style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                      Text('一次性还一笔，看省多少利息', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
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
              label: '提前还款金额',
              hint: '一次还多少本金',
              controller: _prepayCtrl,
              suffix: '元',
              onChanged: (_) => _update(),
            ),
            _divider(palette),
            _numberRow(
              palette,
              fieldKey: 'loan_field_period',
              label: '第几期后提前还',
              hint: '已经正常还了几个月',
              controller: _prepayPeriodCtrl,
              suffix: '期',
              onChanged: (_) => _update(),
            ),
            _divider(palette),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '还完之后',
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
                        label: '缩短期限',
                        selected: _strategy == PrepayStrategy.shortenTerm,
                        onTap: () {
                          _strategy = PrepayStrategy.shortenTerm;
                          _update();
                        },
                      ),
                      _choice(
                        palette,
                        key: const ValueKey<String>('loan_prepay_reduce'),
                        label: '降低月供',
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
          _tableRow(palette, cells: const <String>['期', '月供', '本金', '利息', '剩余'], isHeader: true),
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
                '已显示前 ${rows.length} 期，另有 ${schedule.rows.length - rows.length} 期',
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
