import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/date_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

String _daysText(int n) => _en ? '$n ${n == 1 || n == -1 ? 'day' : 'days'}' : '$n 天';

String _workdaysText(int n) => _en ? '$n ${n == 1 || n == -1 ? 'workday' : 'workdays'}' : '$n 个工作日';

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
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult _diffResult() {
    final DateTime? a = _start;
    final DateTime? b = _end;
    if (a == null || b == null) {
      return _badResult(
        _s('相差天数', 'Days between'),
        _s('日期格式写成 2026-11-13 这样的 8 位数，或直接点「今天」。', 'Enter a date like 2026-11-13, or tap Today.'),
      );
    }
    final int raw = daysBetween(a, b);
    final int inc = daysBetween(a, b, inclusive: true);
    final int work = businessDaysBetween(a, b);
    final int nature = inc;
    final int shown = _inclusive ? inc.abs() : raw.abs();
    return CalcResult(
      headline: _inclusive ? _s('相差天数（含首尾）', 'Days between (inclusive)') : _s('相差天数', 'Days between'),
      headlineValue: shown.toDouble(),
      headlineTextOverride: _daysText(shown),
      lines: <CalcLine>[
        CalcLine(_s('起始日期', 'Start date'), 0, textOverride: '${formatDate(a)} ${weekdayLabel(a)}'),
        CalcLine(_s('结束日期', 'End date'), 0, textOverride: '${formatDate(b)} ${weekdayLabel(b)}'),
        CalcLine(
          _s('不含首尾', 'Exclusive'),
          raw.abs().toDouble(),
          textOverride: _daysText(raw.abs()),
          emphasis: !_inclusive,
        ),
        CalcLine(
          _s('含首尾', 'Inclusive'),
          inc.abs().toDouble(),
          textOverride: _daysText(inc.abs()),
          emphasis: _inclusive,
        ),
        CalcLine(_s('其中工作日', 'Of which workdays'), work.toDouble(), textOverride: _daysText(work)),
        CalcLine(
          _s('其中周末', 'Of which weekends'),
          (nature - work).toDouble(),
          textOverride: _daysText(nature - work),
        ),
      ],
      steps: <String>[
        _s(
          '相隔天数 = 结束日 - 起始日 = ${raw.abs()} 天（${raw < 0 ? '结束早于起始，取绝对值' : '结束晚于起始'}）',
          'Days between = end − start = ${raw.abs()} days (${raw < 0 ? 'the end is earlier, so the absolute value is used' : 'the end is later'})',
        ),
        _s('含首尾 = ${raw.abs()} + 1 = ${inc.abs()} 天', 'Inclusive = ${raw.abs()} + 1 = ${inc.abs()} days'),
        _s('工作日只跳过周六周日，不认法定节假日与调休', 'Workdays skip only Saturday and Sunday; public holidays and make-up workdays are ignored'),
      ],
      notes: <String>[
        _s(
          '「不含首尾」是纯间隔，1 号到 3 号算 2 天；「含首尾」头尾都算，1 号到 3 号算 3 天。',
          'Exclusive is the plain gap: the 1st to the 3rd counts as 2 days. Inclusive counts both ends, so it is 3 days.',
        ),
        _s(
          '工作日统计不含春节、国庆等法定节假日，也不算调休上班的周末，签合同、算工期请以官方日历为准。',
          'The workday count ignores public holidays and weekend make-up workdays; for contracts and schedules, rely on the official calendar.',
        ),
      ],
      summary: _en ? '${_daysText(shown)} · ${_workdaysText(work)}' : '$shown 天 · 工作日 $work 天',
    );
  }

  CalcResult _shiftResult() {
    final DateTime? a = _start;
    if (a == null) {
      return _badResult(
        _s('推算日期', 'Date shift'),
        _s('起始日期格式写成 2026-11-13 这样的 8 位数，或直接点「今天」。', 'Enter the start date like 2026-11-13, or tap Today.'),
      );
    }
    final DateTime target = switch (_span) {
      _Span.day => a.add(Duration(days: _days)),
      _Span.month => addMonths(a, _days),
      _Span.year => addYears(a, _days),
    };
    final String spanName = switch (_span) {
      _Span.day => _s('天', 'day'),
      _Span.month => _s('个月', 'months'),
      _Span.year => _s('年', 'years'),
    };
    return CalcResult(
      headline: _s('推算结果', 'Shifted date'),
      headlineValue: 0,
      headlineTextOverride: '${formatDate(target)} ${weekdayShort(target)}',
      lines: <CalcLine>[
        CalcLine(_s('起始日期', 'Start date'), 0, textOverride: '${formatDate(a)} ${weekdayLabel(a)}'),
        CalcLine(_s('跨度', 'Span'), 0, textOverride: '${_days >= 0 ? '+' : '-'}${_days.abs()} $spanName'),
        CalcLine(_s('结果日期', 'Result date'), 0, textOverride: formatDate(target), emphasis: true),
        CalcLine(_s('星期', 'Weekday'), 0, textOverride: weekdayLabel(target)),
        CalcLine(
          _s('相隔天数', 'Days between'),
          daysBetween(a, target).abs().toDouble(),
          textOverride: _daysText(daysBetween(a, target).abs()),
        ),
      ],
      steps: <String>[
        '${formatDate(a)} ${_days >= 0 ? '+' : '-'} ${_days.abs()} $spanName = ${formatDate(target)} ${weekdayLabel(target)}',
        if (_span != _Span.day)
          _s(
            '按月/年推进时遇到月底自动取当月最后一天（如 1 月 31 日 + 1 月 = 2 月 28/29 日）',
            'Month and year shifts clamp to the last day of the month (31 January + 1 month = 28 or 29 February)',
          ),
      ],
      notes: <String>[
        _s('按天推进是自然日加减，按月/年推进只做日期钳制，不会补齐到月末。', 'Day shifts add calendar days; month and year shifts clamp the date and do not pad to month end.'),
        _s('结果日期不含起算当天：起始日 +1 个月即下个月同一天。', 'The start day is excluded: start + 1 month lands on the same day next month.'),
      ],
      summary: '${formatDate(target)} ${weekdayLabel(target)}',
    );
  }

  CalcResult _businessResult() {
    final DateTime? a = _start;
    final DateTime? b = _end;
    if (a == null || b == null) {
      return _badResult(
        _s('工作日', 'Workdays'),
        _s('起止日期格式写成 2026-11-13 这样的 8 位数。', 'Enter the start and end dates like 2026-11-13.'),
      );
    }
    final int work = businessDaysBetween(a, b);
    final DateTime after = addBusinessDays(a, _days);
    return CalcResult(
      headline: _s('区间工作日', 'Workdays in range'),
      headlineValue: work.toDouble(),
      headlineTextOverride: _workdaysText(work),
      lines: <CalcLine>[
        CalcLine(_s('区间', 'Range'), 0, textOverride: '${formatDate(a)} → ${formatDate(b)}'),
        CalcLine(
          _s('自然日数', 'Calendar days'),
          daysBetween(a, b, inclusive: true).abs().toDouble(),
          textOverride: _daysText(daysBetween(a, b, inclusive: true).abs()),
        ),
        CalcLine(_s('工作日数', 'Workdays'), work.toDouble(), textOverride: _daysText(work), emphasis: true),
        CalcLine(
          _s('周末天数', 'Weekend days'),
          (daysBetween(a, b, inclusive: true).abs() - work).toDouble(),
          textOverride: _daysText(daysBetween(a, b, inclusive: true).abs() - work),
        ),
        CalcLine(
          _s('从起始日数 ${_workdaysText(_days)}', '${_workdaysText(_days)} after the start'),
          0,
          textOverride: '${formatDate(after)} ${weekdayLabel(after)}',
        ),
      ],
      steps: <String>[
        _s('区间内逐日判断，周六周日不计入，得到 $work 个工作日', 'Each day in the range is checked; Saturday and Sunday are skipped, giving ${_workdaysText(work)}'),
        _s(
          '${formatDate(a)} 起算 ${_workdaysText(_days)} → ${formatDate(after)} ${weekdayLabel(after)}',
          'Starting ${formatDate(a)}, ${_workdaysText(_days)} later → ${formatDate(after)} ${weekdayLabel(after)}',
        ),
      ],
      notes: <String>[
        _s(
          '只跳过周六周日，不认法定节假日与调休；跨春节、国庆的实际工作日会少一截。',
          'Only Saturday and Sunday are skipped; public holidays and make-up workdays are ignored, so real workdays across long holidays are fewer.',
        ),
        _s('「数 N 个工作日」从起始日之后的第一个工作日起算。', 'Counting N workdays starts from the first workday after the start date.'),
      ],
      summary: _workdaysText(work),
    );
  }

  CalcResult _badResult(String headline, String message) => CalcResult(
    headline: headline,
    headlineValue: 0,
    headlineTextOverride: '—',
    lines: const <CalcLine>[],
    steps: const <String>[],
    notes: <String>[message],
    summary: _s('日期没填对', 'Check the dates'),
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
                    TaxSectionHeader(title: _s('要算什么', 'What to calculate')),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _chip(palette, 'date_mode_diff', _s('相差几天', 'Days between'), _mode == _DateMode.diff, () {
                          setState(() => _mode = _DateMode.diff);
                        }),
                        _chip(palette, 'date_mode_shift', _s('推算日期', 'Shift a date'), _mode == _DateMode.shift, () {
                          setState(() => _mode = _DateMode.shift);
                        }),
                        _chip(palette, 'date_mode_business', _s('工作日', 'Workdays'), _mode == _DateMode.business, () {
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
                          _chip(palette, 'date_span_day', _s('按天', 'Days'), _span == _Span.day, () {
                            setState(() => _span = _Span.day);
                          }),
                          _chip(palette, 'date_span_month', _s('按月', 'Months'), _span == _Span.month, () {
                            setState(() => _span = _Span.month);
                          }),
                          _chip(palette, 'date_span_year', _s('按年', 'Years'), _span == _Span.year, () {
                            setState(() => _span = _Span.year);
                          }),
                        ],
                      ),
                    ],
                    TaxSectionHeader(title: _s('填日期', 'Dates')),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _dateRow(palette, 'date_field_start', _s('起始日期', 'Start date'), _startCtrl),
                          if (_mode != _DateMode.shift) ...<Widget>[
                            _divider(palette),
                            _dateRow(palette, 'date_field_end', _s('结束日期', 'End date'), _endCtrl),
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
                                _s('首尾都算（1 号到 3 号记 3 天）', 'Count both ends (the 1st to the 3rd is 3 days)'),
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
                    TaxSectionHeader(title: _s('算下来', 'Result')),
                    TaxResultCard(
                      key: const ValueKey<String>('date_result'),
                      result: _result,
                      onCopy: () {
                        final CalcResult r = _result;
                        _copy(r.summary);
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
                  _s('日期计算', 'Date calculator'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('相差几天 · 推算日期 · 工作日', 'Days between · shift a date · workdays'),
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
            child: Text(_s('今天', 'Today'), style: const TextStyle(fontSize: 12.5)),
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
                  _mode == _DateMode.diff
                      ? _s('天数（仅推算 / 工作日用）', 'Number (shift and workdays only)')
                      : (_mode == _DateMode.shift
                          ? _s('加减数量', 'Amount to add or subtract')
                          : _s('数几个工作日', 'How many workdays')),
                  style: TextStyle(fontSize: 14, color: palette.textPrimary),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    _mode == _DateMode.shift
                        ? _s('正数往后，负数往前', 'Positive moves forward, negative moves back')
                        : _s('正数往后数', 'Counts forward'),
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
                      _Span.day => _s('天', 'day'),
                      _Span.month => _s('月', 'mo'),
                      _Span.year => _s('年', 'yr'),
                    }
                  : _s('天', 'day'),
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
