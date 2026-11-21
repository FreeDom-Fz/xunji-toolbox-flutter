import 'package:flutter/material.dart';

import '../checkin/checkin_router.dart';
import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../focus/focus_router.dart';
import '../ledger/data/ledger_store.dart';
import '../ledger/ledger_router.dart';
import '../ledger/models/ledger_models.dart';
import '../memo/data/memo_store.dart';
import '../memo/memo_router.dart';
import '../mistake/data/mistake_store.dart';
import '../theme/app_theme.dart';
import '../work/data/work_store.dart';
import 'search_models.dart';
import 'search_page.dart';
import 'search_service.dart';
import 'timeline_router.dart';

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
    this.bottomPadding = 100,
  });

  /// 测试用固定日期；正式运行时取系统当天
  final DateTime? day;

  /// 独立日复盘页复用时关掉顶部标题，改由外层返回栏承担
  final bool showHeader;

  /// 今日 Tab 要给底部导航留空间；独立页只需要普通底距
  final double bottomPadding;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late DateTime _day;
  _RecordRange _range = _RecordRange.day;
  _TimelineFilter? _filter;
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
      helpText: tr(context, '选择记录日期'),
      cancelText: tr(context, '取消'),
      confirmText: tr(context, '确定'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = DateTime(picked.year, picked.month, picked.day);
      // 换日期也不清筛选：账目、专注、待办这些档位在别的日子同样成立，
      // 清了会让「看这一天的账单」变成点两次的事。真没内容时由空态说明。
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
        if (LanguageStore.instance.isEnglish) {
          return '${_monthsShort[start.month - 1]} ${start.day} – '
              '${_monthsShort[last.month - 1]} ${last.day}';
        }
        return '${start.month} 月 ${start.day} 日 – ${last.month} 月 ${last.day} 日';
      case _RecordRange.month:
        if (now.year == _day.year && now.month == _day.month) return null;
        if (LanguageStore.instance.isEnglish) {
          return '${_monthsShort[_day.month - 1]} ${_day.year}';
        }
        return '${_day.year} 年 ${_day.month} 月';
    }
  }

  String get _emptyTitle {
    switch (_range) {
      case _RecordRange.day:
        return widget.day == null && _sameDay(_day, DateTime.now())
            ? tr(context, '今天还没有记录')
            : tr(context, '这一天还没有记录');
      case _RecordRange.week:
        return tr(context, '这一周还没有记录');
      case _RecordRange.month:
        return tr(context, '这个月还没有记录');
    }
  }

  /// 筛到某一档但区间里没有这一类时的空态：把「哪一段、哪一类」都说清楚，
  /// 否则用户点了图标只看到一片空白，会以为按钮没反应。
  String _emptyFilteredTitle(_TimelineFilter filter) {
    final String scope;
    switch (_range) {
      case _RecordRange.day:
        scope = widget.day == null && _sameDay(_day, DateTime.now())
            ? tr(context, '今天')
            : tr(context, '这一天');
      case _RecordRange.week:
        scope = tr(context, '这一周');
      case _RecordRange.month:
        scope = tr(context, '这个月');
    }
    // 「记录」这档的标签本身就叫记录，直接拼成「没有记录记录」不通。
    if (LanguageStore.instance.isEnglish) {
      final String scopeEn;
      switch (_range) {
        case _RecordRange.day:
          scopeEn = widget.day == null && _sameDay(_day, DateTime.now())
              ? 'today'
              : 'this day';
        case _RecordRange.week:
          scopeEn = 'this week';
        case _RecordRange.month:
          scopeEn = 'this month';
      }
      final String whatEn;
      switch (filter) {
        case _TimelineFilter.all:
          whatEn = 'records';
        case _TimelineFilter.note:
          whatEn = 'text records';
        case _TimelineFilter.todo:
          whatEn = 'to-dos';
        case _TimelineFilter.focus:
          whatEn = 'focus sessions';
        case _TimelineFilter.ledger:
          whatEn = 'bills';
      }
      return 'No $whatEn $scopeEn';
    }
    final String what = filter == _TimelineFilter.note
        ? tr(context, '文字记录')
        : '${filter.label}记录';
    return '$scope没有$what';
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

    // 只按「筛选档位」筛时间线，概览仍是整段区间的口径：概览回答「这段时间有多少」，
    // 筛选回答「其中哪一类长什么样」，两者混算会让结余、待办这些指标失去意义。
    final Map<_TimelineFilter, int> filterCounts = <_TimelineFilter, int>{};
    for (final TodayEntry entry in snap.entries) {
      final _TimelineFilter kind = _filterOf(entry);
      filterCounts[kind] = (filterCounts[kind] ?? 0) + 1;
    }
    // 「全部」的条数就是整段区间的条目数，不参与分类统计，显式写死避免被当成 0 条降权。
    filterCounts[_TimelineFilter.all] = snap.entries.length;
    // 选中哪一档就停在哪一档：区间里一条都没有也允许停留，由空态说明
    // 「这段时间没有这一类」，点图标不会毫无反应。条数为 0 的档在图标上提前降权。
    //
    // 但整段区间一条记录都没有时，筛选条是隐藏的（见 `showFilter`）：这时再让
    // 筛选生效，用户会看到「这一周没有账单记录」却找不到能取消筛选的按钮，
    // 只能靠翻日期或换区间才解得出来。所以按「全部」显示这一段自己的空态。
    final _TimelineFilter activeFilter = snap.entries.isEmpty
        ? _TimelineFilter.all
        : (_filter ?? _TimelineFilter.all);
    // 快照本身按「日期正序、当天时刻正序」排好；记录页要看的是最近发生的事，
    // 整体翻过来：日期从新到旧，同一天里晚的在上。全天条（打卡、称重）自然
    // 落到当天组的末尾 —— 它没有具体时刻，放最后比压在早上七点更说得通。
    final List<TodayEntry> shownEntries =
        (activeFilter == _TimelineFilter.all
                ? snap.entries
                : snap.entries
                      .where((TodayEntry e) => _filterOf(e) == activeFilter)
                      .toList())
            .reversed
            .toList();

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.showHeader) ...<Widget>[
            _RecordHeader(
              title: tr(context, '记录'),
              dateLabel: _contextLabel,
              onPickDate: _pickDate,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: _RangeTabs(
                value: _range,
                // 换区间不动筛选：账目、专注、待办这些档位在周/月里同样存在，
                // 用户点完「账单」再看本月不该被踢回「全部」（实机反馈过）。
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
                _SummaryCard(
                  snap: snap,
                  // 四格各自是一扇门：点哪一格就进对应的模块。
                  // 「条目」不跳页，只把筛选复位到「全部」——它本来就指整段时间线。
                  onRecordsTap: () => setState(() => _filter = null),
                  onFocusTap: () => FocusRouter.open(context),
                  onTodoTap: () => MemoRouter.open(context),
                  onBalanceTap: () => LedgerRouter.open(context),
                ),
                const SizedBox(height: 24),
                _SectionHead(
                  // 有记录才给筛选图标：空区间上放着五个按钮没有意义。
                  showFilter: snap.entries.isNotEmpty,
                  filter: activeFilter,
                  counts: filterCounts,
                  onFilter: (value) => setState(
                    // 再点一次已选中的档位＝取消筛选，回到「全部」。
                    () => _filter =
                        value == activeFilter && value != _TimelineFilter.all
                        ? null
                        : (value == _TimelineFilter.all ? null : value),
                  ),
                ),
                SizedBox(height: _range == _RecordRange.day ? 10 : 14),
                if (shownEntries.isEmpty)
                  _EmptyToday(
                    title: activeFilter == _TimelineFilter.all
                        ? _emptyTitle
                        : _emptyFilteredTitle(activeFilter),
                    isToday: _rangeIsCurrent,
                    showHint:
                        activeFilter == _TimelineFilter.all &&
                        !(_rangeIsCurrent && snap.entries.length <= 2),
                    // 筛到某一档而这一档是空的时候，得说清楚「别的记录去哪了」，
                    // 否则用户会以为数据丢了。
                    note: activeFilter == _TimelineFilter.all
                        ? null
                        : tr(context, '工时、打卡等不在这一档，点「全部」才看得到'),
                  )
                else if (_range == _RecordRange.day)
                  _Timeline(entries: shownEntries)
                else
                  _PeriodTimeline(entries: shownEntries),
                if (_rangeIsCurrent && snap.entries.length <= 2) ...<Widget>[
                  const SizedBox(height: 16),
                  const _QuickAddCard(),
                ],
                // 原来这里还挂着一个「2026 年 · 已记录 N 天」的入口，点开进年视图。
                // 时间线下面多一行灰字，实拍看着像页面没写完的尾巴；年度回顾
                // 在「我的」页背面已有入口，这里删掉，别再占位。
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

const List<String> _weekdaysEn = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _monthsShort = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _dateLabel(DateTime day, bool isToday) {
  if (LanguageStore.instance.isEnglish) {
    final String base = '${_monthsShort[day.month - 1]} ${day.day}';
    return isToday ? '$base · Today' : '$base · ${_weekdaysEn[day.weekday - 1]}';
  }
  final String base = '${day.month} 月 ${day.day} 日';
  return isToday ? '$base · 今天' : '$base · ${_weekdays[day.weekday - 1]}';
}

/// 条目辅助行由各模块自己拼，段与段之间是「 · 」。英文界面逐段查表，
/// 查不到就保留原段，避免整串都退回中文。
String _metaLabel(BuildContext context, String meta) {
  if (!LanguageStore.instance.isEnglish) return meta;
  return meta
      .split(' · ')
      .map((String part) => tr(context, part))
      .join(' · ');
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
              tooltip: tr(context, '选择日期'),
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
                    tr(context, range.label),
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
  const _SummaryCard({
    required this.snap,
    this.onRecordsTap,
    this.onFocusTap,
    this.onTodoTap,
    this.onBalanceTap,
  });

  final TodaySnapshot snap;
  final VoidCallback? onRecordsTap;
  final VoidCallback? onFocusTap;
  final VoidCallback? onTodoTap;
  final VoidCallback? onBalanceTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    final bool en = LanguageStore.instance.isEnglish;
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
    // 分格用的虚线：深色下压一点白，浅色下压一点墨，始终比正文淡、
    // 又比卡片底明显——线只是分隔，不和指标数值抢注意力。
    final Color dashTone = palette.textSecondary.withValues(
      alpha: brightness == Brightness.dark ? 0.26 : 0.20,
    );

    return Container(
      key: const ValueKey<String>('today_summary'),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        // 深色下侧板与底几乎同色，一根极淡的描边让卡片有边界；
        // 浅色底对比本来就够，再加描边会显得脏。
        border: brightness == Brightness.dark
            ? Border.all(
                color: palette.cardStroke.withValues(alpha: 0.6),
                width: 1,
              )
            : null,
      ),
      // 四格已并成一张卡：底色统一由外框给，格内不再各自铺底、不再留缝，
      // 只用虚线把四格十字切开。Material 垫在中间是为了让每格的 InkWell
      // 水波画在卡片底色之上，并被外框圆角裁住。
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // IntrinsicHeight + stretch：同一排两格必须等高。否则「结余」那格
            // 的详情要缩字（「收 · 支」一行放不下），整格会矮几个像素，
            // 左列两格一起比右列大，看着就是「条目/待办 比 专注/结余 更大」。
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _SummaryMetric(
                      key: const ValueKey<String>('today_summary_records'),
                      icon: Icons.notes_rounded,
                      tone: palette.brandBlueDark,
                      // 一条都没有时数值降一档：四格里只有真正有数的指标该抢眼。
                      valueColor: snap.entries.isNotEmpty
                          ? palette.textPrimary
                          : palette.textTertiary,
                      label: tr(context, '条目'),
                      value: '${snap.entries.length}',
                      // 零条时「0 天有记录」读起来像坏数据，直接说没有。
                      detail: activeDays > 0
                          ? (en
                                ? '$activeDays ${activeDays == 1 ? 'day' : 'days'} logged'
                                : '$activeDays 天有记录')
                          : (en
                                ? 'Nothing logged yet'
                                : '还没有记录'),
                      onTap: onRecordsTap,
                    ),
                  ),
                  _DashedDivider(vertical: true, color: dashTone),
                  Expanded(
                    child: _SummaryMetric(
                      key: const ValueKey<String>('today_summary_focus'),
                      icon: Icons.timer_rounded,
                      tone: focusTone,
                      // 0 分钟再降一档：四格里只有真正有数的指标该抢眼。
                      valueColor: snap.focusMinutes > 0
                          ? palette.textPrimary
                          : palette.textTertiary,
                      label: tr(context, '专注'),
                      value: _focusText(snap.focusMinutes),
                      detail: en ? '$focusCount sessions' : '$focusCount 次',
                      onTap: onFocusTap,
                    ),
                  ),
                ],
              ),
            ),
            _DashedDivider(vertical: false, color: dashTone),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _SummaryMetric(
                      key: const ValueKey<String>('today_summary_todo'),
                      icon: Icons.checklist_rounded,
                      tone: todoTone,
                      valueColor: snap.todoDone > 0
                          ? palette.textPrimary
                          : palette.textTertiary,
                      label: tr(context, '待办完成'),
                      value: '${snap.todoDone}',
                      // 「待处理」是这一格里唯一天天有数的一项，有待办就压深一级；
                      // 点亮的是待处理，不是那个恒为 0 的「完成」。
                      detail: en
                          ? '${snap.todoOpen} open'
                          : '待处理 ${snap.todoOpen} 项',
                      detailColor: snap.todoOpen > 0
                          ? palette.textPrimary
                          : null,
                      onTap: onTodoTap,
                    ),
                  ),
                  _DashedDivider(vertical: true, color: dashTone),
                  Expanded(
                    child: _SummaryMetric(
                      key: const ValueKey<String>('today_summary_balance'),
                      icon: Icons.account_balance_wallet_rounded,
                      tone: hasMoney ? netTone : palette.textSecondary,
                      label: tr(context, '结余'),
                      value: hasMoney ? _netText(netCents) : '—',
                      detail: hasMoney ? '' : tr(context, '暂无收支'),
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
                                          text: en
                                              ? 'In ¥${_plain(snap.incomeCents)}'
                                              : '收 ¥${_plain(snap.incomeCents)}',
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
                                          text: en
                                              ? 'Out ¥${_plain(snap.expenseCents)}'
                                              : '支 ¥${_plain(snap.expenseCents)}',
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
                      onTap: onBalanceTap,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _netText(int cents) {
    if (cents == 0) return '¥0.00';
    return '${cents > 0 ? '+' : '-'}¥${_plain(cents.abs())}';
  }

  static String _focusText(int minutes) {
    if (LanguageStore.instance.isEnglish) {
      if (minutes <= 0) return '0 min';
      if (minutes < 60) return '$minutes min';
      final int h = minutes ~/ 60;
      final int m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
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

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    super.key,
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    this.valueColor,
    this.detail = '',
    this.detailColor,
    this.detailWidget,
    this.onTap,
  });

  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  /// 数值默认跟随图标色；概览里只让「结余」保留语义色，其余用正文色，
  /// 避免四个彩色数字同时抢注意力。
  final Color? valueColor;
  final String detail;

  /// 详情行的颜色。默认二级文字；「待处理 N 项」这类可行动的信息可以压深一级，
  /// 让零数据的四格里仍有东西值得看。
  final Color? detailColor;
  final Widget? detailWidget;

  /// 点这一格进对应模块；为空则整格不可点。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    // 详情行（「N 天有记录」「收 · 支」）统一占这一行高，四格高度才对得齐；
    // 跟着系统字号缩放，字放大时不至于被裁掉。
    final double detailLineHeight =
        MediaQuery.textScalerOf(context).scale(11.5) * 1.25;
    final Widget body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: palette.textSecondary.withValues(
                alpha: dark ? 0.10 : 0.06,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            // 图标统一走中性色：四格四色在真机上像贴纸，识别交给形状和标签。
            child: Icon(icon, size: 16, color: palette.textSecondary),
          ),
          const SizedBox(width: 10),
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
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    height: 1.2,
                    // 等宽数字：不同条数切换时小数点与位数不会左右跳。
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                    color: valueColor ?? tone,
                  ),
                ),
                const SizedBox(height: 3),
                // 详情行占一个固定高度的槽：结余那格用的是 FittedBox 缩字，
                // 天然比纯 Text 矮一截，会让同一排的两格不再等高（左列看着更大）。
                // 四格都钉成「一行 11.5 号字」的高度，缩放只影响宽度不影响高度。
                SizedBox(
                  height: detailLineHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: detailWidget != null
                        ? DefaultTextStyle.merge(
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.25,
                              color: palette.textSecondary,
                            ),
                            child: detailWidget!,
                          )
                        : Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.25,
                              color: detailColor ?? palette.textSecondary,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // 四格并进同一张卡后，格内不再铺底、不再投影：底色和圆角都归外框，
    // 这里只负责水波。Material 透明，水波才画得出来也不会再叠一层白。
    return Material(
      type: MaterialType.transparency,
      child: InkWell(onTap: onTap, child: body),
    );
  }
}

/// 合并卡里的分格虚线：竖线切列、横线切行，十字交叉把四格分开。
///
/// 用虚线而不是实线或留白，是因为四格本来就是一张卡里的四个读数，
/// 虚线只提示「这里是不同指标」，不像表格线那样把卡切成四个独立区块。
class _DashedDivider extends StatelessWidget {
  const _DashedDivider({required this.vertical, required this.color});

  /// true 为竖线（切左右两列），false 为横线（切上下两行）。
  final bool vertical;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: vertical ? 1 : double.infinity,
      height: vertical ? double.infinity : 1,
      child: CustomPaint(
        painter: _DashedDividerPainter(vertical: vertical, color: color),
      ),
    );
  }
}

/// 虚线本体：4 段实、4 段空，线宽 1，两端对齐到整条线的末尾。
class _DashedDividerPainter extends CustomPainter {
  const _DashedDividerPainter({required this.vertical, required this.color});

  final bool vertical;
  final Color color;

  static const double _dash = 4;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final double total = vertical ? size.height : size.width;
    double at = 0;
    while (at < total) {
      final double end = at + _dash > total ? total : at + _dash;
      if (vertical) {
        final double x = size.width / 2;
        canvas.drawLine(Offset(x, at), Offset(x, end), paint);
      } else {
        final double y = size.height / 2;
        canvas.drawLine(Offset(at, y), Offset(end, y), paint);
      }
      at = end + _gap;
    }
  }

  @override
  bool shouldRepaint(_DashedDividerPainter oldDelegate) =>
      oldDelegate.vertical != vertical || oldDelegate.color != color;
}

enum _TimelineFilter {
  // 顺序即从左到右：全部压在头一个当总览，后面按常用程度往右排：
  // 记录 → 待办 → 专注 → 账单。
  all("全部", Icons.apps_rounded),
  note("记录", Icons.edit_note_rounded),
  todo("待办", Icons.checklist_rounded),
  focus("专注", Icons.timer_rounded),
  ledger("账单", Icons.receipt_long_rounded);

  const _TimelineFilter(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// 条目落到哪一档：
/// 账单、专注单独成档；待办取便签里的待办条目；「记录」只收文字类
/// （日记、随手记、认知树、错题）；工时、打卡、体重、倒计时、计算器历史
/// 都是单条汇总型，没有按类翻看的需求，只在「全部」里出现。
_TimelineFilter _filterOf(TodayEntry entry) {
  switch (entry.module) {
    case SearchModule.ledger:
      return _TimelineFilter.ledger;
    case SearchModule.focus:
      return _TimelineFilter.focus;
    case SearchModule.memo:
      return entry.tag == 'todo' ? _TimelineFilter.todo : _TimelineFilter.note;
    case SearchModule.cognition:
    case SearchModule.mistake:
      return _TimelineFilter.note;
    case SearchModule.work:
    case SearchModule.fit:
    case SearchModule.checkin:
    case SearchModule.countdown:
    case SearchModule.calc:
      return _TimelineFilter.all;
  }
}

/// 抽屉底部那颗按钮写什么：写清会跳到哪，别让用户点完才发现落错地方
String _openLabelOf(BuildContext context, TodayEntry e) {
  switch (e.module) {
    case SearchModule.memo:
      return e.entryKind == 'diary'
          ? tr(context, '打开日记')
          : tr(context, '打开这一条');
    case SearchModule.ledger:
      return tr(context, '打开这一条');
    case SearchModule.checkin:
      return tr(context, '打开打卡');
    case SearchModule.cognition:
      return tr(context, '打开笔记');
    case SearchModule.focus:
      return tr(context, '打开学习专注');
    case SearchModule.fit:
      return tr(context, '打开体重与训练');
    case SearchModule.work:
      return tr(context, '打开工时与工资');
    case SearchModule.countdown:
      return tr(context, '打开倒计时');
    case SearchModule.mistake:
      return tr(context, '打开错题本');
    case SearchModule.calc:
      return tr(context, '打开计算器');
  }
}

/// 分区标题行：左边「时间线」，右边一排筛选图标。
///
/// 筛选只改列表看哪一档，不改概览口径。
class _SectionHead extends StatelessWidget {
  const _SectionHead({
    required this.showFilter,
    required this.filter,
    required this.counts,
    required this.onFilter,
  });

  final bool showFilter;
  final _TimelineFilter filter;
  final Map<_TimelineFilter, int> counts;
  final ValueChanged<_TimelineFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Row(
      children: <Widget>[
        Text(
          tr(context, '时间线'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: palette.textPrimary,
          ),
        ),
        const Spacer(),
        if (showFilter)
          _TimelineFilterIcons(
            value: filter,
            counts: counts,
            onChanged: onFilter,
          ),
      ],
    );
  }
}

class _TimelineFilterIcons extends StatelessWidget {
  const _TimelineFilterIcons({
    required this.value,
    required this.counts,
    required this.onChanged,
  });

  final _TimelineFilter value;
  final Map<_TimelineFilter, int> counts;
  final ValueChanged<_TimelineFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey<String>("today_type_filter"),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final _TimelineFilter kind in _TimelineFilter.values)
          Padding(
            padding: EdgeInsets.only(
              left: kind == _TimelineFilter.values.first ? 0 : 8,
            ),
            child: _TimelineFilterIcon(
              key: ValueKey<String>("today_filter_${kind.name}"),
              kind: kind,
              count: counts[kind] ?? 0,
              selected: kind == value,
              onTap: () => onChanged(kind),
            ),
          ),
      ],
    );
  }
}

class _TimelineFilterIcon extends StatelessWidget {
  const _TimelineFilterIcon({
    super.key,
    required this.kind,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final _TimelineFilter kind;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Brightness brightness = Theme.of(context).brightness;
    // 选中才给底色，未选中只留一个图标：一排色块会和下面的条目图标抢注意力。
    final Color fill = selected
        ? palette.brandBlueDark.withValues(
            alpha: brightness == Brightness.dark ? 0.26 : 0.16,
          )
        : Colors.transparent;
    final Color glyph = selected
        ? palette.textPrimary
        : (count == 0
              ? palette.textTertiary.withValues(alpha: 0.45)
              : palette.textTertiary);
    final String kindLabel = tr(context, kind.label);
    return Tooltip(
      message: count == 0
          ? (LanguageStore.instance.isEnglish
                ? '$kindLabel · none in this range'
                : "$kindLabel · 本区间没有")
          : (LanguageStore.instance.isEnglish
                ? '$kindLabel · $count '
                      '${count == 1 ? 'entry' : 'entries'}'
                : '$kindLabel · $count 条'),
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Center(child: Icon(kind.icon, size: 16, color: glyph)),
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
                      ? tr(context, '未标日期')
                      : _dateLabel(
                          groups[g].day!,
                          _sameDay(groups[g].day!, now),
                        ),
                  count: groups[g].entries.length,
                ),
                // 日期行与卡片之间留 8：原来只有 4，日期几乎贴在卡顶上，
                // 实拍看着像卡片的标题栏；8 让日期独立成一行、卡还是一整块。
                const SizedBox(height: 8),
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
    // 不加左右内缩：ListView 已经有 16 的左右边距，[_EntryCard] 也正好贴着这两条线，
    // 所以日期左端落在卡片外轮廓的左沿、条数右端落在右沿，两端都跟卡对齐。
    // （卡内的图标与文字还会再缩 14，这里刻意不跟它们对齐——分组标签顶格，
    // 内容内缩，读起来才知道这一行管的是下面那张卡。）
    return Row(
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
          LanguageStore.instance.isEnglish
              ? '$count ${count == 1 ? 'entry' : 'entries'}'
              : '$count 条',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            color: palette.textTertiary,
          ),
        ),
      ],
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
        ? tr(context, '全天')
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
      if (entry.meta.trim().isNotEmpty)
        _metaLabel(context, entry.meta.trim()),
    ].join(' · ');

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          final SearchDoc doc = SearchDoc(
            module: entry.module,
            title: entry.text,
            body: entry.meta,
            meta: timeText,
            entryId: entry.entryId,
            parentId: entry.parentId,
            entryKind: entry.entryKind,
          );
          // 抽屉保留，只把这一个按钮的去向按记录类型分流
          showHitSheet(
            context,
            doc,
            openLabel: _openLabelOf(context, entry),
            onOpen: () => openTimelineEntry(context, doc),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          child: Row(
            // 行内三块（图标、文字、金额）按整行垂直居中：文字块是两行
            // （标题 + 时间/分类），金额只有一个数字，若跟标题顶对齐，
            // 右半边就会「上窄下宽」，实机看着像金额飘在行上面。
            crossAxisAlignment: CrossAxisAlignment.center,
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
                // 只留左边距，纵向交给 Row 的 center：金额在整行里居中，
                // 不再用 top 去凑标题行的位置。
                Padding(
                  padding: const EdgeInsets.only(left: 10),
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
            tr(context, '补一笔记录'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            tr(context, '时间线还短，随手补一笔今天的记录'),
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _QuickAddAction(
                  actionKey: 'quick_ledger',
                  icon: Icons.receipt_long_rounded,
                  label: tr(context, '记支出'),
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
                  label: tr(context, '写便签'),
                  tone: _todoColor(brightness),
                  onTap: () => MemoRouter.openQuick(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAddAction(
                  actionKey: 'quick_checkin',
                  icon: Icons.verified_rounded,
                  label: tr(context, '去打卡'),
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
    this.note,
  });

  final String title;
  final bool isToday;

  /// 下面已经给出补记卡片时不再重复「去主页记一笔」的提示。
  final bool showHint;

  /// 额外的一行说明，例如筛到空档位时告诉用户别的类型在「全部」里。
  final String? note;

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
              isToday
                  ? tr(context, '在主页快捷栏记一笔，就会出现在这里')
                  : tr(context, '点右上角日历，换一天看看'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
            ),
          ],
          if (note != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              note!,
              key: const ValueKey<String>('today_empty_note'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}
