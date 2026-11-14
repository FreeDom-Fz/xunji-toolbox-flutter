import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../engine/date_engine.dart';

enum _DateMode { diff, shift, business }

enum _Span { day, month, year }

/// 日期计算：相差天数 / 推算日期 / 工作日
class DatePage extends StatefulWidget {
  const DatePage({super.key});

  @override
  State<DatePage> createState() => _DatePageState();
}

class _DatePageState extends State<DatePage> {
  _DateMode _mode = _DateMode.diff;
  _Span _span = _Span.month;
  bool _inclusive = false;

  final TextEditingController _startCtrl = TextEditingController();
  final TextEditingController _endCtrl = TextEditingController();
  final TextEditingController _daysCtrl = TextEditingController(text: '30');

  @override
  void initState() {
    super.initState();
    final DateTime today = DateTime.now();
    _startCtrl.text = formatDate(today);
    _endCtrl.text = formatDate(today);
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  DateTime? get _start => parseDate(_startCtrl.text);
  DateTime? get _end => parseDate(_endCtrl.text);
  int get _days => Fmt.parse(_daysCtrl.text).round();

  void _today(TextEditingController c) {
    setState(() => c.text = formatDate(DateTime.now()));
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult _diffResult() {
    final DateTime? a = _start;
    final DateTime? b = _end;
    if (a == null || b == null) {
      return _badResult('相差天数', '日期格式写成 2026-11-13 这样的 8 位数，或直接点「今天」。');
    }
    final int raw = daysBetween(a, b);
    final int inc = daysBetween(a, b, inclusive: true);
    final int work = businessDaysBetween(a, b);
    final int nature = inc;
    final int shown = _inclusive ? inc.abs() : raw.abs();
    return CalcResult(
      headline: _inclusive ? '相差天数（含首尾）' : '相差天数',
      headlineValue: shown.toDouble(),
      headlineTextOverride: '$shown 天',
      lines: <CalcLine>[
        CalcLine('起始日期', 0, textOverride: '${formatDate(a)} ${weekdayLabel(a)}'),
        CalcLine('结束日期', 0, textOverride: '${formatDate(b)} ${weekdayLabel(b)}'),
        CalcLine('不含首尾', raw.abs().toDouble(), textOverride: '${raw.abs()} 天', emphasis: !_inclusive),
        CalcLine('含首尾', inc.abs().toDouble(), textOverride: '${inc.abs()} 天', emphasis: _inclusive),
        CalcLine('其中工作日', work.toDouble(), textOverride: '$work 天'),
        CalcLine('其中周末', (nature - work).toDouble(), textOverride: '${nature - work} 天'),
      ],
      steps: <String>[
        '相隔天数 = 结束日 - 起始日 = ${raw.abs()} 天（${raw < 0 ? '结束早于起始，取绝对值' : '结束晚于起始'}）',
        '含首尾 = ${raw.abs()} + 1 = ${inc.abs()} 天',
        '工作日只跳过周六周日，不认法定节假日与调休',
      ],
      notes: <String>[
        '「不含首尾」是纯间隔，1 号到 3 号算 2 天；「含首尾」头尾都算，1 号到 3 号算 3 天。',
        '工作日统计不含春节、国庆等法定节假日，也不算调休上班的周末，签合同、算工期请以官方日历为准。',
      ],
      summary: '$shown 天 · 工作日 $work 天',
    );
  }

  CalcResult _shiftResult() {
    final DateTime? a = _start;
    if (a == null) {
      return _badResult('推算日期', '起始日期格式写成 2026-11-13 这样的 8 位数，或直接点「今天」。');
    }
    final DateTime target = switch (_span) {
      _Span.day => a.add(Duration(days: _days)),
      _Span.month => addMonths(a, _days),
      _Span.year => addYears(a, _days),
    };
    final String spanName = switch (_span) {
      _Span.day => '天',
      _Span.month => '个月',
      _Span.year => '年',
    };
    return CalcResult(
      headline: '推算结果',
      headlineValue: 0,
      headlineTextOverride: '${formatDate(target)} ${weekdayLabel(target)}',
      lines: <CalcLine>[
        CalcLine('起始日期', 0, textOverride: '${formatDate(a)} ${weekdayLabel(a)}'),
        CalcLine('跨度', 0, textOverride: '${_days >= 0 ? '+' : '-'}${_days.abs()} $spanName'),
        CalcLine('结果日期', 0, textOverride: formatDate(target), emphasis: true),
        CalcLine('星期', 0, textOverride: weekdayLabel(target)),
        CalcLine('相隔天数', daysBetween(a, target).abs().toDouble(), textOverride: '${daysBetween(a, target).abs()} 天'),
      ],
      steps: <String>[
        '${formatDate(a)} ${_days >= 0 ? '+' : '-'} ${_days.abs()} $spanName = ${formatDate(target)} ${weekdayLabel(target)}',
        if (_span != _Span.day) '按月/年推进时遇到月底自动取当月最后一天（如 1 月 31 日 + 1 月 = 2 月 28/29 日）',
      ],
      notes: <String>['按天推进是自然日加减，按月/年推进只做日期钳制，不会补齐到月末。', '结果日期不含起算当天：起始日 +1 个月即下个月同一天。'],
      summary: '${formatDate(target)} ${weekdayLabel(target)}',
    );
  }

  CalcResult _businessResult() {
    final DateTime? a = _start;
    final DateTime? b = _end;
    if (a == null || b == null) {
      return _badResult('工作日', '起止日期格式写成 2026-11-13 这样的 8 位数。');
    }
    final int work = businessDaysBetween(a, b);
    final DateTime after = addBusinessDays(a, _days);
    return CalcResult(
      headline: '区间工作日',
      headlineValue: work.toDouble(),
      headlineTextOverride: '$work 个工作日',
      lines: <CalcLine>[
        CalcLine('区间', 0, textOverride: '${formatDate(a)} → ${formatDate(b)}'),
        CalcLine(
          '自然日数',
          daysBetween(a, b, inclusive: true).abs().toDouble(),
          textOverride: '${daysBetween(a, b, inclusive: true).abs()} 天',
        ),
        CalcLine('工作日数', work.toDouble(), textOverride: '$work 天', emphasis: true),
        CalcLine(
          '周末天数',
          (daysBetween(a, b, inclusive: true).abs() - work).toDouble(),
          textOverride: '${daysBetween(a, b, inclusive: true).abs() - work} 天',
        ),
        CalcLine('从起始日数 $_days 个工作日', 0, textOverride: '${formatDate(after)} ${weekdayLabel(after)}'),
      ],
      steps: <String>[
        '区间内逐日判断，周六周日不计入，得到 $work 个工作日',
        '${formatDate(a)} 起算 $_days 个工作日 → ${formatDate(after)} ${weekdayLabel(after)}',
      ],
      notes: <String>['只跳过周六周日，不认法定节假日与调休；跨春节、国庆的实际工作日会少一截。', '「数 N 个工作日」从起始日之后的第一个工作日起算。'],
      summary: '$work 个工作日',
    );
  }

  CalcResult _badResult(String headline, String message) => CalcResult(
    headline: headline,
    headlineValue: 0,
    headlineTextOverride: '—',
    lines: const <CalcLine>[],
    steps: const <String>[],
    notes: <String>[message],
    summary: '日期没填对',
    warning: message,
  );

  CalcResult get _result => switch (_mode) {
    _DateMode.diff => _diffResult(),
    _DateMode.shift => _shiftResult(),
    _DateMode.business => _businessResult(),
  };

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
                    const TaxSectionHeader(title: '要算什么'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _chip(palette, 'date_mode_diff', '相差几天', _mode == _DateMode.diff, () {
                          setState(() => _mode = _DateMode.diff);
                        }),
                        _chip(palette, 'date_mode_shift', '推算日期', _mode == _DateMode.shift, () {
                          setState(() => _mode = _DateMode.shift);
                        }),
                        _chip(palette, 'date_mode_business', '工作日', _mode == _DateMode.business, () {
                          setState(() => _mode = _DateMode.business);
                        }),
                      ],
                    ),
                    if (_mode == _DateMode.shift) ...<Widget>[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _chip(palette, 'date_span_day', '按天', _span == _Span.day, () {
                            setState(() => _span = _Span.day);
                          }),
                          _chip(palette, 'date_span_month', '按月', _span == _Span.month, () {
                            setState(() => _span = _Span.month);
                          }),
                          _chip(palette, 'date_span_year', '按年', _span == _Span.year, () {
                            setState(() => _span = _Span.year);
                          }),
                        ],
                      ),
                    ],
                    const TaxSectionHeader(title: '填日期'),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _dateRow(palette, 'date_field_start', '起始日期', _startCtrl),
                          if (_mode != _DateMode.shift) ...<Widget>[
                            _divider(palette),
                            _dateRow(palette, 'date_field_end', '结束日期', _endCtrl),
                          ],
                          if (_mode != _DateMode.diff) ...<Widget>[_divider(palette), _daysRow(palette)],
                        ],
                      ),
                    ),
                    if (_mode == _DateMode.diff)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '首尾都算（1 号到 3 号记 3 天）',
                                style: TextStyle(fontSize: 13, color: palette.textSecondary),
                              ),
                            ),
                            Switch(
                              key: const ValueKey<String>('date_inclusive'),
                              value: _inclusive,
                              onChanged: (bool v) => setState(() => _inclusive = v),
                            ),
                          ],
                        ),
                      ),
                    const TaxSectionHeader(title: '算下来'),
                    TaxResultCard(
                      key: const ValueKey<String>('date_result'),
                      result: _result,
                      onCopy: () {
                        final CalcResult r = _result;
                        _copy(r.summary);
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '口径：按自然日与星期算，工作日只跳过周六周日，不认法定节假日和调休；\n'
                      '「加 N 个月」遇到月底自动取当月最后一天。',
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
                  '日期计算',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text('相差几天 · 推算日期 · 工作日', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _dateRow(AppPalette palette, String fieldKey, String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: ValueKey<String>(fieldKey),
              controller: controller,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.datetime,
              cursorColor: palette.brandBlue,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                hintText: 'YYYY-MM-DD',
                hintStyle: TextStyle(fontSize: 14, color: palette.textTertiary),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          TextButton(
            key: ValueKey<String>('${fieldKey}_today'),
            onPressed: () => _today(controller),
            style: TextButton.styleFrom(
              foregroundColor: palette.brandBlueDark,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('今天', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _daysRow(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _mode == _DateMode.diff ? '天数（仅推算 / 工作日用）' : (_mode == _DateMode.shift ? '加减数量' : '数几个工作日'),
                  style: TextStyle(fontSize: 14, color: palette.textPrimary),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    _mode == _DateMode.shift ? '正数往后，负数往前' : '正数往后数',
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: TaxNumberField(
              key: const ValueKey<String>('date_field_days'),
              controller: _daysCtrl,
              suffix: _mode == _DateMode.shift
                  ? switch (_span) {
                      _Span.day => '天',
                      _Span.month => '月',
                      _Span.year => '年',
                    }
                  : '天',
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppPalette palette) => Container(height: 1, color: palette.cardStroke);

  Widget _chip(AppPalette palette, String key, String label, bool selected, VoidCallback onTap) {
    return InkWell(
      key: ValueKey<String>(key),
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
