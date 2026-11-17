import 'package:flutter/material.dart';

import '../checkin/checkin_router.dart';
import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../ledger/data/ledger_store.dart';
import '../ledger/ledger_router.dart';
import '../ledger/models/ledger_models.dart';
import '../memo/data/memo_store.dart';
import '../memo/memo_router.dart';
import '../mistake/data/mistake_store.dart';
import '../review/review_models.dart';
import '../review/review_service.dart';
import '../review/year_review_page.dart';
import '../theme/app_theme.dart';
import '../work/data/work_store.dart';
import 'search_models.dart';
import 'search_page.dart';
import 'search_service.dart';

/// 记录页的观察范围：单日 / 本周 / 本月。周从周一开始，月按自然月。
enum _RecordRange { day, week, month }

extension _RecordRangeText on _RecordRange {
  String get label {
    switch (this) {
      case _RecordRange.day:
        return '今日';
      case _RecordRange.week:
        return '本周';
      case _RecordRange.month:
        return '本月';
    }
  }
}

/// 今日复盘（「记录」Tab）：当天各模块的汇总 + 一条按时间排的流水
///
/// 只读各模块 store，不改任何模块的数据；这些 store 都是 ChangeNotifier，
/// 这里合并监听，录完一笔账或打一次卡回到这一页就能看到。
class TodayPage extends StatefulWidget {
  const TodayPage({
    super.key,
    this.day,
    this.showHeader = true,
    this.showYearCard = true,
    this.bottomPadding = 100,
  });

  /// 测试用固定日期；正式运行时取系统当天
  final DateTime? day;

  /// 独立日复盘页复用时关掉顶部标题，改由外层返回栏承担
  final bool showHeader;

  /// 历史某天不需要再显示「查看全年」
  final bool showYearCard;

  /// 今日 Tab 要给底部导航留空间；独立页只需要普通底距
  final double bottomPadding;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late DateTime _day;
  _RecordRange _range = _RecordRange.day;
  SearchModule? _typeFilter;
  late final Listenable _merged = Listenable.merge(<Listenable>[
    MemoStore.instance,
    LedgerStore.instance,
    FocusStore.instance,
    WorkStore.instance,
    FitStore.instance,
    CountdownStore.instance,
    MistakeStore.instance,
    CheckInStore.instance,
  ]);

  @override
  void initState() {
    super.initState();
    _day = widget.day ?? DateTime.now();
    _merged.addListener(_onChanged);
    _ensureLoaded();
  }

  @override
  void didUpdateWidget(covariant TodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day) {
      _day = widget.day ?? DateTime.now();
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _ensureLoaded() async {
    // Tab 是常驻的：冷启动时各 store 可能还没被别的入口拉起来，这里补一次
    await SearchService.ensureLoaded();
    if (mounted) setState(() {});
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: '选择记录日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = DateTime(picked.year, picked.month, picked.day);
      // 换了日期，原来的类型筛选多半已经不成立，直接回到「全部」。
      _typeFilter = null;
    });
  }

  DateTime get _rangeStart {
    final DateTime date = DateTime(_day.year, _day.month, _day.day);
    switch (_range) {
      case _RecordRange.day:
        return date;
      case _RecordRange.week:
        return date.subtract(Duration(days: date.weekday - 1));
      case _RecordRange.month:
        return DateTime(date.year, date.month, 1);
    }
  }

  DateTime get _rangeEnd {
    final DateTime start = _rangeStart;
    switch (_range) {
      case _RecordRange.day:
        return start.add(const Duration(days: 1));
      case _RecordRange.week:
        return start.add(const Duration(days: 7));
      case _RecordRange.month:
        return DateTime(start.year, start.month + 1, 1);
    }
  }

  /// 当前区间不写副标题：Tab 已经说明「今日 / 本周 / 本月」，
  /// 再写「今天 / 本月」只是重复；只有翻到历史日期时才需要把区间补出来。
  String? get _contextLabel {
    final DateTime now = DateTime.now();
    switch (_range) {
      case _RecordRange.day:
        if (_sameDay(_day, now)) return null;
        return _dateLabel(_day, false);
      case _RecordRange.week:
        final DateTime start = _rangeStart;
        final DateTime last = _rangeEnd.subtract(const Duration(days: 1));
        if (_sameDay(start, _weekStart(now))) return null;
        return '${start.month} 月 ${start.day} 日 – ${last.month} 月 ${last.day} 日';
      case _RecordRange.month:
        if (now.year == _day.year && now.month == _day.month) return null;
        return '${_day.year} 年 ${_day.month} 月';
    }
  }

  String get _emptyTitle {
    switch (_range) {
      case _RecordRange.day:
        return widget.day == null && _sameDay(_day, DateTime.now())
            ? '今天还没有记录'
            : '这一天还没有记录';
      case _RecordRange.week:
        return '这一周还没有记录';
      case _RecordRange.month:
        return '这个月还没有记录';
    }
  }

  bool get _rangeIsCurrent {
    final DateTime now = DateTime.now();
    switch (_range) {
      case _RecordRange.day:
        return _sameDay(_day, now);
      case _RecordRange.week:
        return _sameDay(_rangeStart, _weekStart(now));
      case _RecordRange.month:
        return now.year == _day.year && now.month == _day.month;
    }
  }

  @override
  void dispose() {
    _merged.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime start = _rangeStart;
    final DateTime end = _rangeEnd;
    final TodaySnapshot snap = SearchService.today(day: start, end: end);
    final YearReview review = ReviewService.year(_day.year);
    final bool hasSummary = _hasSummary(snap);

    // 只按「来源类型」筛时间线，概览仍是整段区间的口径：概览回答「这段时间有多少」，
    // 筛选回答「其中哪一类长什么样」，两者混算会让结余、待办这些指标失去意义。
    final Map<SearchModule, int> typeCounts = <SearchModule, int>{};
    for (final TodayEntry entry in snap.entries) {
      typeCounts[entry.module] = (typeCounts[entry.module] ?? 0) + 1;
    }
    final SearchModule? activeFilter =
        _typeFilter != null && typeCounts.containsKey(_typeFilter)
        ? _typeFilter
        : null;
    final List<TodayEntry> shownEntries = activeFilter == null
        ? snap.entries
        : snap.entries
              .where((TodayEntry e) => e.module == activeFilter)
              .toList();
    // 只有一类记录时筛选没有意义，直接不出现这一排。
    final bool showFilter = typeCounts.length >= 2;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.showHeader) ...<Widget>[
            _RecordHeader(
              title: '记录',
              dateLabel: _contextLabel,
              onPickDate: _pickDate,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: _RangeTabs(
                value: _range,
                onChanged: (value) => setState(() {
                  _range = value;
                  _typeFilter = null;
                }),
              ),
            ),
          ],
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                widget.showHeader ? 8 : 0,
                16,
                widget.bottomPadding,
              ),
              children: <Widget>[
                if (hasSummary) ...<Widget>[
                  _SummaryCard(snap: snap),
                  const SizedBox(height: 24),
                ],
                _SectionHead(),
                if (showFilter) ...<Widget>[
                  const SizedBox(height: 10),
                  _TypeFilterBar(
                    counts: typeCounts,
                    total: snap.entries.length,
                    value: activeFilter,
                    onChanged: (value) => setState(() => _typeFilter = value),
                  ),
                  const SizedBox(height: 12),
                ] else
                  SizedBox(height: _range == _RecordRange.day ? 10 : 14),
                if (shownEntries.isEmpty)
                  _EmptyToday(
                    title: activeFilter == null
                        ? _emptyTitle
                        : '没有${_moduleShortLabel(activeFilter)}记录',
                    isToday: _rangeIsCurrent,
                    showHint:
                        activeFilter == null &&
                        !(_rangeIsCurrent && snap.entries.length <= 2),
                  )
                else if (_range == _RecordRange.day)
                  _Timeline(entries: shownEntries)
                else
                  _PeriodTimeline(entries: shownEntries),
                if (_rangeIsCurrent && snap.entries.length <= 2) ...<Widget>[
                  const SizedBox(height: 16),
                  const _QuickAddCard(),
                ],
                if (widget.showYearCard) ...<Widget>[
                  const SizedBox(height: 14),
                  _YearLink(
                    year: review.year,
                    activeDays: review.activeDays,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            YearReviewPage(initialYear: review.year),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

DateTime _weekStart(DateTime date) {
  final DateTime d = DateTime(date.year, date.month, date.day);
  return d.subtract(Duration(days: d.weekday - 1));
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool _sameGroupDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return a == null && b == null;
  return _sameDay(a, b);
}

/// 区间里只要有一条记录就给概览；完全没有数据时把首屏让给空态。
bool _hasSummary(TodaySnapshot snap) =>
    snap.entries.isNotEmpty ||
    snap.focusMinutes > 0 ||
    snap.expenseCents > 0 ||
    snap.incomeCents > 0 ||
    snap.workMinutes > 0 ||
    snap.workoutSets > 0 ||
    snap.todoDone > 0 ||
    snap.mistakeAdded > 0 ||
    snap.mistakeReviewed > 0 ||
    snap.weightText.isNotEmpty;

/// 有记录的日期数：周/月复盘里用来判断“这个区间真正写了几天”。
int _activeDayCount(List<TodayEntry> entries) {
  final Set<int> days = <int>{};
  for (final TodayEntry entry in entries) {
    final DateTime? time = entry.time;
    if (time == null) continue;
    days.add(time.year * 10000 + time.month * 100 + time.day);
  }
  if (days.isEmpty && entries.isNotEmpty) return 1;
  return days.length;
}

Color _positiveColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFF62D6A4)
    : const Color(0xFF178A56);

Color _warningColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFF0B45A)
    : const Color(0xFFA96600);

/// 颜色只承担一种语义：绿色只给金额，待办、打卡、专注、体重训练各用一色，
/// 不再让同一种绿色同时表示收入、待办完成和打卡完成。
Color _todoColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFF8AB4FF)
    : const Color(0xFF2563EB);

Color _checkinColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFC4A2FF)
    : const Color(0xFF7C3AED);

Color _focusColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFF67E8F9)
    : const Color(0xFF0E7490);

Color _fitColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFFDBA74)
    : const Color(0xFFC2410C);

const List<String> _weekdays = <String>[
  '周一',
  '周二',
  '周三',
  '周四',
  '周五',
  '周六',
  '周日',
];

String _dateLabel(DateTime day, bool isToday) {
  final String base = '${day.month} 月 ${day.day} 日';
  return isToday ? '$base · 今天' : '$base · ${_weekdays[day.weekday - 1]}';
}

class _RecordHeader extends StatelessWidget {
  const _RecordHeader({
    required this.title,
    required this.dateLabel,
    required this.onPickDate,
  });

  final String title;

  /// 只有翻到历史区间才显示；当前今日 / 本周 / 本月由 Tab 承担。
  final String? dateLabel;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 0),
      child: SizedBox(
        height: 46,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    key: const ValueKey<String>('today_title'),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (dateLabel != null) ...<Widget>[
                    const SizedBox(height: 1),
                    Text(
                      dateLabel!,
                      key: const ValueKey<String>('today_date_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              key: const ValueKey<String>('today_calendar'),
              onPressed: onPickDate,
              tooltip: '选择日期',
              icon: Icon(
                Icons.calendar_today_rounded,
                size: 19,
                color: palette.textSecondary,
              ),
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }
}

class _RangeTabs extends StatelessWidget {
  const _RangeTabs({required this.value, required this.onChanged});

  final _RecordRange value;
  final ValueChanged<_RecordRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      key: const ValueKey<String>('record_range_switch'),
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: <Widget>[
          for (final _RecordRange range in _RecordRange.values)
            Expanded(
              child: GestureDetector(
                key: ValueKey<String>('record_range_${range.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(range),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: value == range
                        ? palette.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    range.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: value == range
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: value == range
                          ? palette.textPrimary
                          : palette.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.snap});

  final TodaySnapshot snap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    final int netCents = snap.incomeCents - snap.expenseCents;
    final int activeDays = _activeDayCount(snap.entries);
    final int focusCount = snap.entries
        .where((TodayEntry e) => e.module == SearchModule.focus)
        .length;
    final bool hasMoney = snap.expenseCents > 0 || snap.incomeCents > 0;
    final Color positive = _positiveColor(brightness);
    final Color warning = _warningColor(brightness);
    final Color focusTone = snap.focusMinutes > 0
        ? _focusColor(brightness)
        : palette.textSecondary;
    final Color todoTone = snap.todoDone > 0
        ? _todoColor(brightness)
        : (snap.todoOpen > 0 ? warning : palette.textSecondary);
    final Color netTone = netCents > 0 ? positive : palette.textPrimary;

    return Container(
      key: const ValueKey<String>('today_summary'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _SummaryMetric(
                  key: const ValueKey<String>('today_summary_records'),
                  icon: Icons.notes_rounded,
                  tone: palette.brandBlueDark,
                  valueColor: palette.textPrimary,
                  label: '条目',
                  value: '${snap.entries.length} 条',
                  detail: '$activeDays 天有记录',
                ),
              ),
              _MetricDivider(color: palette.cardStroke),
              Expanded(
                child: _SummaryMetric(
                  key: const ValueKey<String>('today_summary_focus'),
                  icon: Icons.timer_rounded,
                  tone: focusTone,
                  // 0 分钟不进主权重：四格里只有真正有数的指标该抢眼。
                  valueColor: snap.focusMinutes > 0
                      ? palette.textPrimary
                      : palette.textSecondary,
                  label: '专注',
                  value: _focusText(snap.focusMinutes),
                  detail: '$focusCount 次',
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: palette.cardStroke),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _SummaryMetric(
                  key: const ValueKey<String>('today_summary_todo'),
                  icon: Icons.checklist_rounded,
                  tone: todoTone,
                  valueColor: snap.todoDone > 0
                      ? palette.textPrimary
                      : palette.textSecondary,
                  label: '待办完成',
                  value: '${snap.todoDone} 项',
                  detail: '待处理 ${snap.todoOpen} 项',
                ),
              ),
              _MetricDivider(color: palette.cardStroke),
              Expanded(
                child: _SummaryMetric(
                  key: const ValueKey<String>('today_summary_balance'),
                  icon: Icons.account_balance_wallet_rounded,
                  tone: hasMoney ? netTone : palette.textSecondary,
                  label: '结余',
                  value: hasMoney ? _netText(netCents) : '—',
                  detail: hasMoney ? '' : '暂无收支',
                  detailWidget: hasMoney
                      ? SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                children: <InlineSpan>[
                                  if (snap.incomeCents > 0)
                                    TextSpan(
                                      text: '收 ¥${_plain(snap.incomeCents)}',
                                      style: TextStyle(color: positive),
                                    ),
                                  if (snap.incomeCents > 0 &&
                                      snap.expenseCents > 0)
                                    TextSpan(
                                      text: ' · ',
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  if (snap.expenseCents > 0)
                                    TextSpan(
                                      text: '支 ¥${_plain(snap.expenseCents)}',
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _netText(int cents) {
    if (cents == 0) return '¥0.00';
    return '${cents > 0 ? '+' : '-'}¥${_plain(cents.abs())}';
  }

  static String _focusText(int minutes) {
    if (minutes <= 0) return '0 分钟';
    if (minutes < 60) return '$minutes 分钟';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    return m == 0 ? '$h 小时' : '$h 小时 $m 分';
  }

  static String _plain(int cents) {
    final int yuan = cents ~/ 100;
    final int fen = cents % 100;
    return fen == 0 ? '$yuan' : '$yuan.${fen.toString().padLeft(2, '0')}';
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: color,
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    super.key,
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    this.valueColor,
    this.detail = '',
    this.detailWidget,
  });

  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  /// 数值默认跟随图标色；概览里只让「结余」保留语义色，其余用正文色，
  /// 避免四个彩色数字同时抢注意力。
  final Color? valueColor;
  final String detail;
  final Widget? detailWidget;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: palette.textSecondary.withValues(alpha: dark ? 0.10 : 0.06),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: tone),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: valueColor ?? tone,
                ),
              ),
              const SizedBox(height: 2),
              if (detailWidget != null)
                DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    color: palette.textSecondary,
                  ),
                  child: detailWidget!,
                )
              else
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    color: palette.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _YearLink extends StatelessWidget {
  const _YearLink({
    required this.year,
    required this.activeDays,
    required this.onTap,
  });

  final int year;
  final int activeDays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: const ValueKey<String>('today_year_review'),
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: palette.textSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
        ),
        icon: Icon(
          Icons.calendar_month_rounded,
          size: 16,
          color: palette.textSecondary,
        ),
        label: Text(
          activeDays == 0
              ? '$year 年 · 还没有记录，点开看看这一年'
              : '$year 年 · 已记录 $activeDays 天',
        ),
      ),
    );
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '时间线',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// 时间线的类型筛选：横向一排，只在区间里出现两类以上记录时才给。
///
/// 不参与概览口径——概览是这段区间的总量，筛选只改列表看哪一类。
class _TypeFilterBar extends StatelessWidget {
  const _TypeFilterBar({
    required this.counts,
    required this.total,
    required this.value,
    required this.onChanged,
  });

  final Map<SearchModule, int> counts;
  final int total;
  final SearchModule? value;
  final ValueChanged<SearchModule?> onChanged;

  @override
  Widget build(BuildContext context) {
    // 条数多的类型靠前，常见的一类不用横向滚就能点到。
    final List<SearchModule> modules = counts.keys.toList()
      ..sort((SearchModule a, SearchModule b) {
        final int byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.index.compareTo(b.index);
      });

    // 用 SingleChildScrollView + Row 而不是横向 ListView：类型最多十来个，
    // 一次性构建更省心，也不会出现屏幕外的筛选项还没建出来的情况。
    return SingleChildScrollView(
      key: const ValueKey<String>('today_type_filter'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          _TypeFilterChip(
            key: const ValueKey<String>('today_filter_all'),
            label: '全部',
            count: total,
            selected: value == null,
            onTap: () => onChanged(null),
          ),
          for (final SearchModule module in modules) ...<Widget>[
            const SizedBox(width: 14),
            _TypeFilterChip(
              key: ValueKey<String>('today_filter_${module.name}'),
              label: _moduleShortLabel(module),
              count: counts[module]!,
              selected: value == module,
              onTap: () => onChanged(value == module ? null : module),
            ),
          ],
        ],
      ),
    );
  }
}

class _TypeFilterChip extends StatelessWidget {
  const _TypeFilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    // 选中才上底色：一排灰色药丸会把这页重新推回「一堆色块」。
    final Color fill = selected
        ? palette.brandBlueDark.withValues(
            alpha: brightness == Brightness.dark ? 0.26 : 0.16,
          )
        : Colors.transparent;
    final Color textColor = selected
        ? palette.textPrimary
        : palette.textSecondary;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 30,
          // 未选中时不放大内边距，文字才能和「时间线」、卡片左缘对齐成一条竖线。
          padding: EdgeInsets.symmetric(horizontal: selected ? 10 : 3),
          alignment: Alignment.center,
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: textColor,
                  ),
                ),
                TextSpan(
                  text: ' $count',
                  style: TextStyle(
                    fontSize: 11,
                    color: selected
                        ? palette.textSecondary
                        : palette.textTertiary,
                  ),
                ),
              ],
            ),
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.entries});
  final List<TodayEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _EntryCard(entries: entries);
  }
}

/// 一天内的流水卡：日视图与周/月分组共用，保证行高、圆角和分隔线一致。
class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entries});

  final List<TodayEntry> entries;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                indent: 54,
                endIndent: 14,
                color: palette.cardStroke,
              ),
            _TimelineRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class _PeriodGroup {
  _PeriodGroup(this.day);

  final DateTime? day;
  final List<TodayEntry> entries = <TodayEntry>[];
}

/// 周/月时间线按日期分组：一个月平铺几十条会失去时间锚点，先给日期再给流水。
class _PeriodTimeline extends StatelessWidget {
  const _PeriodTimeline({required this.entries});

  final List<TodayEntry> entries;

  @override
  Widget build(BuildContext context) {
    final List<_PeriodGroup> groups = <_PeriodGroup>[];
    for (final TodayEntry entry in entries) {
      final DateTime? time = entry.time;
      final DateTime? day = time == null
          ? null
          : DateTime(time.year, time.month, time.day);
      if (groups.isEmpty || !_sameGroupDay(groups.last.day, day)) {
        groups.add(_PeriodGroup(day));
      }
      groups.last.entries.add(entry);
    }

    final DateTime now = DateTime.now();
    return Column(
      children: <Widget>[
        for (int g = 0; g < groups.length; g++)
          Padding(
            padding: EdgeInsets.only(top: g == 0 ? 0 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _DayHeader(
                  label: groups[g].day == null
                      ? '未标日期'
                      : _dateLabel(
                          groups[g].day!,
                          _sameDay(groups[g].day!, now),
                        ),
                  count: groups[g].entries.length,
                ),
                const SizedBox(height: 4),
                _EntryCard(entries: groups[g].entries),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      // 右侧留 14，与卡片内金额列右边缘对齐，日期条数不再比金额更靠外。
      padding: const EdgeInsets.only(right: 14),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: palette.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            '$count 条',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w400,
              color: palette.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.entry});

  final TodayEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    final DateTime? time = entry.time;
    final String timeText = entry.allDay
        ? '全天'
        : (time == null
              ? ''
              : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
    final _EntryVisual visual = _visualOf(context, entry);
    final Color amountColor = entry.good
        ? _positiveColor(brightness)
        : palette.textPrimary;
    // 时间并入辅助行首，右列只留金额一个数字轴：原来时间、金额两列叠在右边缘，
    // 一页几十条读起来像表格，也不利于顺着时间往下扫。
    final String metaText = <String>[
      if (timeText.isNotEmpty) timeText,
      if (entry.meta.trim().isNotEmpty) entry.meta.trim(),
    ].join(' · ');

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => showHitSheet(
          context,
          SearchDoc(
            module: entry.module,
            title: entry.text,
            body: entry.meta,
            meta: timeText,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: palette.textSecondary.withValues(
                    alpha: brightness == Brightness.dark ? 0.10 : 0.06,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(visual.icon, size: 17, color: visual.tone),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.32,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (metaText.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          metaText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (entry.amountText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 10, top: 1),
                  child: Text(
                    entry.amountText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: amountColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryVisual {
  const _EntryVisual(this.icon, this.tone);

  final IconData icon;
  final Color tone;
}

/// 筛选条与空态用的短标签：模块全名（「工时与工资」「倒计时与纪念日」）在 30 高的
/// 药丸里放不下，这里只保留能一眼对上的两个字。
String _moduleShortLabel(SearchModule module) {
  switch (module) {
    case SearchModule.cognition:
      return '认知树';
    case SearchModule.memo:
      return '便签';
    case SearchModule.ledger:
      return '账目';
    case SearchModule.focus:
      return '专注';
    case SearchModule.work:
      return '工时';
    case SearchModule.fit:
      return '体重';
    case SearchModule.checkin:
      return '打卡';
    case SearchModule.countdown:
      return '倒计时';
    case SearchModule.mistake:
      return '错题';
    case SearchModule.calc:
      return '计算器';
  }
}

_EntryVisual _visualOf(BuildContext context, TodayEntry entry) {
  final AppPalette palette = paletteOf(context);
  final Brightness brightness = Theme.of(context).brightness;
  final IconData icon = entry.icon ?? entry.module.icon;
  final Color positive = _positiveColor(brightness);
  final Color warning = _warningColor(brightness);
  final Color tone;

  if (entry.module == SearchModule.ledger && entry.amountText.isNotEmpty) {
    // 财务只分两种：收入绿、支出与转账中性。
    tone = entry.good ? positive : palette.textSecondary;
  } else if (entry.module == SearchModule.memo && entry.meta.contains('未完成')) {
    tone = warning;
  } else if (entry.module == SearchModule.memo && entry.meta.contains('已完成')) {
    tone = _todoColor(brightness);
  } else if (entry.module == SearchModule.checkin) {
    tone = _checkinColor(brightness);
  } else if (entry.module == SearchModule.focus) {
    tone = _focusColor(brightness);
  } else if (entry.module == SearchModule.fit) {
    tone = _fitColor(brightness);
  } else if (entry.module == SearchModule.mistake) {
    // 错题按状态分色：还错 / 新录入才是红（要处理），重做「会了」退回中性，
    // 红色只留给真正需要再看一眼的题。
    tone = entry.good ? palette.textSecondary : palette.danger;
  } else if (entry.module == SearchModule.countdown) {
    tone = warning;
  } else {
    // 工时、日记、随手记、认知树笔记共用中性品牌色，靠图标区分。
    tone = palette.brandBlueDark;
  }

  return _EntryVisual(icon, tone);
}

class _QuickAddCard extends StatelessWidget {
  const _QuickAddCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    return Container(
      key: const ValueKey<String>('today_quick_add'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '补一笔记录',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '时间线还短，随手补一笔今天的记录',
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _QuickAddAction(
                  actionKey: 'quick_ledger',
                  icon: Icons.receipt_long_rounded,
                  label: '记支出',
                  tone: _positiveColor(brightness),
                  onTap: () =>
                      LedgerRouter.open(context, type: EntryType.expense),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAddAction(
                  actionKey: 'quick_memo',
                  icon: Icons.edit_note_rounded,
                  label: '写便签',
                  tone: _todoColor(brightness),
                  onTap: () => MemoRouter.openQuick(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAddAction(
                  actionKey: 'quick_checkin',
                  icon: Icons.verified_rounded,
                  label: '去打卡',
                  tone: _checkinColor(brightness),
                  onTap: () => CheckInRouter.open(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAddAction extends StatelessWidget {
  const _QuickAddAction({
    required this.actionKey,
    required this.icon,
    required this.label,
    required this.tone,
    required this.onTap,
  });

  final String actionKey;
  final IconData icon;
  final String label;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey<String>(actionKey),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          decoration: BoxDecoration(
            // 卡片本身也是 surfaceContainer，按钮底必须换一档，否则和卡片融成一片。
            color: palette.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: palette.mono ? 0.10 : 0.09),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: tone),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyToday extends StatelessWidget {
  const _EmptyToday({
    required this.title,
    required this.isToday,
    this.showHint = true,
  });

  final String title;
  final bool isToday;

  /// 下面已经给出补记卡片时不再重复「去主页记一笔」的提示。
  final bool showHint;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      key: const ValueKey<String>('today_empty'),
      padding: const EdgeInsets.fromLTRB(20, 38, 20, 38),
      child: Column(
        children: <Widget>[
          Icon(
            isToday
                ? Icons.wb_sunny_outlined
                : Icons.history_toggle_off_rounded,
            size: 30,
            color: palette.textTertiary.withValues(alpha: 0.65),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          if (showHint) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              isToday ? '在主页快捷栏记一笔，就会出现在这里' : '点右上角日历，换一天看看',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
