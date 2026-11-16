import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_store.dart';
import '../review/review_models.dart';
import '../review/review_service.dart';
import '../review/year_review_page.dart';
import '../theme/app_theme.dart';
import '../work/data/work_store.dart';
import '../work/engine/work_engine.dart';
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
    setState(() => _day = DateTime(picked.year, picked.month, picked.day));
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

  String get _rangeLabel {
    final DateTime now = DateTime.now();
    switch (_range) {
      case _RecordRange.day:
        return _dateLabel(_day, _sameDay(_day, now));
      case _RecordRange.week:
        final DateTime start = _rangeStart;
        final DateTime last = _rangeEnd.subtract(const Duration(days: 1));
        final DateTime thisWeek = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: now.weekday - 1));
        final String base =
            '${start.month} 月 ${start.day} 日 – ${last.month} 月 ${last.day} 日';
        return _sameDay(start, thisWeek) ? '$base · 本周' : base;
      case _RecordRange.month:
        final bool current = now.year == _day.year && now.month == _day.month;
        return '${_day.year} 年 ${_day.month} 月${current ? ' · 本月' : ''}';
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

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.showHeader) ...<Widget>[
            _RecordHeader(
              title: '记录',
              dateLabel: _rangeLabel,
              onPickDate: _pickDate,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: _RangeTabs(
                value: _range,
                onChanged: (value) => setState(() => _range = value),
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
                  const SizedBox(height: 18),
                ],
                _SectionHead(count: snap.entries.length),
                const SizedBox(height: 8),
                if (snap.entries.isEmpty)
                  _EmptyToday(title: _emptyTitle, isToday: _rangeIsCurrent)
                else if (_range == _RecordRange.day)
                  _Timeline(entries: snap.entries)
                else
                  _PeriodTimeline(entries: snap.entries),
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

/// 一天里只要有一项值得看的数，就给汇总；全是 0 时把首屏让给时间线/空态。
bool _hasSummary(TodaySnapshot snap) =>
    snap.focusMinutes > 0 ||
    snap.expenseCents > 0 ||
    snap.incomeCents > 0 ||
    snap.workMinutes > 0 ||
    snap.workoutSets > 0 ||
    snap.todoDone > 0 ||
    snap.mistakeAdded > 0 ||
    snap.mistakeReviewed > 0 ||
    snap.weightText.isNotEmpty;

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
  final String dateLabel;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: SizedBox(
        height: 52,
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
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateLabel,
                    key: const ValueKey<String>('today_date_label'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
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
    final int netCents = snap.incomeCents - snap.expenseCents;

    return Container(
      key: const ValueKey<String>('today_summary'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: <Widget>[
              if (snap.focusMinutes > 0)
                _InlineMetric(
                  icon: Icons.timer_rounded,
                  value: _focusText(snap.focusMinutes),
                  label: '专注',
                ),
              if (snap.expenseCents > 0)
                _InlineMetric(
                  icon: Icons.receipt_long_rounded,
                  value: '¥${_plain(snap.expenseCents)}',
                  label: '支出',
                ),
              if (snap.workMinutes > 0)
                _InlineMetric(
                  icon: Icons.engineering_rounded,
                  value: WorkEngine.durationText(snap.workMinutes),
                  label: '工时',
                ),
              if (snap.workoutSets > 0)
                _InlineMetric(
                  icon: Icons.fitness_center_rounded,
                  value: '${snap.workoutSets} 组',
                  label: '训练',
                ),
            ],
          ),
          if (_hasExtra(snap)) ...<Widget>[
            const SizedBox(height: 9),
            Wrap(
              spacing: 14,
              runSpacing: 5,
              children: <Widget>[
                if (snap.incomeCents > 0)
                  Text(
                    '收入 ¥${_plain(snap.incomeCents)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                if (snap.incomeCents > 0 && snap.expenseCents > 0)
                  Text(
                    '结余 ${netCents < 0 ? '-' : ''}¥${_plain(netCents.abs())}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                if (snap.workPayCents > 0)
                  Text(
                    '工钱 ¥${_plain(snap.workPayCents)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                if (snap.weightText.isNotEmpty)
                  Text(
                    '体重 ${snap.weightText}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                if (snap.todoDone > 0 || snap.todoOpen > 0)
                  Text(
                    '待办 ${snap.todoDone}/${snap.todoDone + snap.todoOpen}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                if (snap.mistakeAdded > 0 ||
                    snap.mistakeDue > 0 ||
                    snap.mistakeReviewed > 0)
                  Text(
                    '错题 新 ${snap.mistakeAdded} · 待 ${snap.mistakeDue} · 重做 ${snap.mistakeReviewed}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static bool _hasExtra(TodaySnapshot snap) =>
      snap.incomeCents > 0 ||
      snap.workPayCents > 0 ||
      snap.weightText.isNotEmpty ||
      snap.todoDone > 0 ||
      snap.todoOpen > 0 ||
      snap.mistakeAdded > 0 ||
      snap.mistakeDue > 0 ||
      snap.mistakeReviewed > 0;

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

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: palette.brandBlueDark),
        const SizedBox(width: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: palette.textTertiary),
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
          foregroundColor: palette.textTertiary,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
        ),
        icon: Icon(
          Icons.calendar_month_rounded,
          size: 15,
          color: palette.textTertiary,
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
  const _SectionHead({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
      child: Row(
        children: <Widget>[
          Text(
            '时间线',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            '$count 条',
            style: TextStyle(fontSize: 11, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.entries});

  final List<TodayEntry> entries;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardStroke),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                indent: 56,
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
    final AppPalette palette = paletteOf(context);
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
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardStroke),
      ),
      child: Column(
        children: <Widget>[
          for (int g = 0; g < groups.length; g++) ...<Widget>[
            if (g > 0)
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: palette.cardStroke,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 5),
              child: Row(
                children: <Widget>[
                  Text(
                    groups[g].day == null
                        ? '未标日期'
                        : _dateLabel(
                            groups[g].day!,
                            _sameDay(groups[g].day!, now),
                          ),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${groups[g].entries.length} 条',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            for (int i = 0; i < groups[g].entries.length; i++) ...<Widget>[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 14,
                  color: palette.cardStroke,
                ),
              _TimelineRow(entry: groups[g].entries[i]),
            ],
          ],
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
    final DateTime? time = entry.time;
    final String timeText = time == null
        ? ''
        : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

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
              SizedBox(
                width: 34,
                child: Text(
                  timeText,
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: palette.iconTileBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  entry.module.icon,
                  size: 15,
                  color: palette.brandBlueDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: entry.good
                            ? (palette.mono
                                  ? palette.textPrimary
                                  : const Color(0xFF25A26B))
                            : palette.textPrimary,
                      ),
                    ),
                    if (entry.meta.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          entry.meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textTertiary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (entry.amountText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 1),
                  child: Text(
                    entry.amountText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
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
  const _EmptyToday({required this.title, required this.isToday});

  final String title;
  final bool isToday;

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
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isToday ? '在主页快捷栏记一笔，就会出现在这里' : '点右上角日历，换一天看看',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}
