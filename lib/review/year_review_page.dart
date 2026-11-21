import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../search/search_service.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';
import 'day_review_page.dart';
import 'review_models.dart';
import 'review_service.dart';
import 'year_card_page.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;
String _count(int n, String zhUnit, String enOne, String enMany) =>
    _en ? '$n ${n == 1 ? enOne : enMany}' : '$n $zhUnit';

/// 年视图：12 个月的记录格子，点某一天进入当天回放。
///
/// 格子深浅只表示「当天记录了多少条」，不折算效率分，也不给未来日期
/// 提前填色。页面不写任何数据，所有数值都来自 ReviewService 的只读汇总。
class YearReviewPage extends StatefulWidget {
  const YearReviewPage({super.key, this.initialYear});

  final int? initialYear;

  @override
  State<YearReviewPage> createState() => _YearReviewPageState();
}

class _YearReviewPageState extends State<YearReviewPage> {
  late int _year;
  final ScrollController _scroll = ScrollController();
  YearReview? _review;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final int now = DateTime.now().year;
    final int requested = widget.initialYear ?? now;
    _year = requested < 1970 ? 1970 : (requested > now ? now : requested);
    _load();
  }

  Future<void> _load({bool resetScroll = false}) async {
    final int year = _year;
    await SearchService.ensureLoaded();
    final YearReview review = ReviewService.year(year);
    if (!mounted || year != _year) return;
    setState(() {
      _review = review;
      _loading = false;
    });
    if (resetScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  void _changeYear(int delta) {
    final int next = _year + delta;
    final int now = DateTime.now().year;
    if (next < 1970 || next > now) return;
    setState(() {
      _year = next;
      _review = null;
      _loading = true;
    });
    _load(resetScroll: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool canPrev = _year > 1970;
    final bool canNext = _year < DateTime.now().year;

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _en ? '$_year' : '$_year 年',
              subtitle: _loading
                  ? _s('正在汇总', 'Tallying up')
                  : _s('只显示记录过的内容', 'Only what you have logged'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('year_prev'),
                  onPressed: canPrev ? () => _changeYear(-1) : null,
                  tooltip: _s('上一年', 'Previous year'),
                  icon: const Icon(Icons.chevron_left_rounded, size: 22),
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  key: const ValueKey<String>('year_next'),
                  onPressed: canNext ? () => _changeYear(1) : null,
                  tooltip: _s('下一年', 'Next year'),
                  icon: const Icon(Icons.chevron_right_rounded, size: 22),
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: palette.brandBlue,
                      ),
                    )
                  : ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                      children: <Widget>[
                        _YearHero(review: _review!),
                        const SizedBox(height: 10),
                        const _Legend(),
                        const SizedBox(height: 10),
                        for (final MonthReview month
                            in _review!.months) ...<Widget>[
                          _MonthCard(month: month),
                          const SizedBox(height: 10),
                        ],
                        if (_review!.records > 0) ...<Widget>[
                          const SizedBox(height: 4),
                          _YearCardEntry(review: _review!),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YearHero extends StatelessWidget {
  const _YearHero({required this.review});

  final YearReview review;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      key: const ValueKey<String>('year_summary'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${review.activeDays}',
                style: TextStyle(
                  fontSize: 34,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: palette.brandBlueDark,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  _en ? 'days logged' : '天有记录',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    _en
                        ? _count(review.records, '条', 'entry', 'entries')
                        : '${review.records} 条',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    _s('全年记录 · 全部账本', 'Full year · all ledgers'),
                    style: TextStyle(fontSize: 10, color: palette.textTertiary),
                  ),
                ],
              ),
            ],
          ),
          if (review.isEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _s('这一年还没有记录。写一条便签、打一次卡，或完成一次专注，这里就会亮起来。',
                  'Nothing logged this year yet. Write a note, check in, or finish a focus session and this fills in.'),
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: palette.textTertiary,
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: <Widget>[
                _Fact(label: _s('专注', 'Focus'), value: _duration(review.focusMinutes)),
                _Fact(label: _s('工时', 'Work'), value: _duration(review.workMinutes)),
                _Fact(label: _s('支出', 'Spending'), value: _money(review.expenseCents)),
                _Fact(label: _s('笔记', 'Notes'), value: _en ? '${review.notes}' : '${review.notes} 篇'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Text.rich(
      TextSpan(
        children: <TextSpan>[
          TextSpan(
            text: '$label ',
            style: TextStyle(color: palette.textTertiary),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 11),
    );
  }
}

/// 年视图底部那一条：把这一年的汇总做成一张能存下来 / 发出去的卡片。
class _YearCardEntry extends StatelessWidget {
  const _YearCardEntry({required this.review});

  final YearReview review;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      key: const ValueKey<String>('year_card_entry'),
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => YearCardPage(review: review),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.image_outlined,
                  size: 19,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _s('生成年度卡片', 'Make a year card'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _s('把这一年的数字做成一张图，可保存或分享',
                            'Turn this year into one image you can save or share'),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Row(
      children: <Widget>[
        Text(
          _s('颜色越深，记录越多', 'Darker means more records'),
          style: TextStyle(fontSize: 10, color: palette.textTertiary),
        ),
        const Spacer(),
        for (int i = 0; i <= 4; i++) ...<Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: i == 0
                  ? palette.surfaceContainer
                  : palette.brandBlue.withValues(alpha: _alpha(i)),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          if (i < 4) const SizedBox(width: 3),
        ],
      ],
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.month});

  final MonthReview month;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int leading = DateTime(month.year, month.month, 1).weekday - 1;
    final List<String> weekdays = _en
        ? const <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : const <String>['一', '二', '三', '四', '五', '六', '日'];

    return ModuleCard(
      key: ValueKey<String>('year_month_${month.month}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                _en ? reviewMonthShort[month.month - 1] : '${month.month} 月',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                month.activeDays == 0
                    ? _s('没有记录', 'No entries')
                    : _en
                    ? _count(month.activeDays, '天', 'day', 'days')
                    : '${month.activeDays} 天',
                style: TextStyle(fontSize: 10, color: palette.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final String label in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 10,
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1,
            children: <Widget>[
              for (int i = 0; i < leading; i++) const SizedBox.shrink(),
              for (final DayReview day in month.days) _DayCell(day: day),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day});

  final DayReview day;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime today = DateTime.now();
    final bool isToday = _sameDay(day.day, today);
    final bool isFuture = day.day.isAfter(
      DateTime(today.year, today.month, today.day),
    );
    final int level = _level(day.records);
    final Color fill = isFuture
        ? palette.surfaceContainer.withValues(alpha: 0.45)
        : level == 0
        ? palette.surfaceContainer
        : palette.brandBlue.withValues(alpha: _alpha(level));
    final Color textColor = isFuture
        ? palette.textTertiary.withValues(alpha: 0.35)
        : (level >= 3 ? Colors.white : palette.textPrimary);

    return Semantics(
      label: _en
          ? '${reviewMonthShort[day.day.month - 1]} ${day.day.day}, '
              '${_count(day.records, '条', 'entry', 'entries')}'
          : '${day.day.month} 月 ${day.day.day} 日，${day.records} 条记录',
      button: !isFuture,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('year_day_${_dateKey(day.day)}'),
          onTap: isFuture
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: '/day-review'),
                      builder: (_) => DayReviewPage(day: day.day),
                    ),
                  );
                },
          borderRadius: BorderRadius.circular(9),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(9),
              border: isToday
                  ? Border.all(color: palette.brandBlue, width: 1.4)
                  : null,
            ),
            child: Text(
              '${day.day.day}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: level >= 3
                    ? FontWeight.w700
                    : (level > 0 ? FontWeight.w600 : FontWeight.w500),
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

int _level(int records) {
  if (records <= 0) return 0;
  if (records <= 2) return 1;
  if (records <= 5) return 2;
  if (records <= 10) return 3;
  return 4;
}

double _alpha(int level) {
  return switch (level) {
    1 => 0.12,
    2 => 0.22,
    3 => 0.38,
    4 => 0.55,
    _ => 0,
  };
}

String _dateKey(DateTime day) {
  final String month = day.month.toString().padLeft(2, '0');
  final String date = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$date';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _duration(int minutes) => reviewDuration(minutes);

String _money(int cents) => reviewMoney(cents);

