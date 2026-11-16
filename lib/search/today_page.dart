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
import '../widgets/module_ui.dart';
import '../work/data/work_store.dart';
import '../work/engine/work_engine.dart';
import 'search_models.dart';
import 'search_service.dart';
import 'search_page.dart';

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
    _merged.addListener(_onChanged);
    _ensureLoaded();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _ensureLoaded() async {
    // Tab 是常驻的：冷启动时各 store 可能还没被别的入口拉起来，这里补一次
    await SearchService.ensureLoaded();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _merged.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final TodaySnapshot snap = SearchService.today(day: widget.day);
    final DateTime day = snap.day;
    final YearReview? yearReview = widget.showYearCard
        ? ReviewService.year(DateTime.now().year)
        : null;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.showHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
                            '今天',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            '${day.month} 月 ${day.day} 日',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>('today_search'),
                      onPressed: () => _openSearch(context),
                      tooltip: '全局搜索',
                      icon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                widget.showHeader ? 4 : 0,
                16,
                widget.bottomPadding,
              ),
              children: <Widget>[
                _SummaryCard(snap: snap),
                if (yearReview != null) ...<Widget>[
                  const SizedBox(height: 10),
                  _YearReviewCard(review: yearReview),
                ],
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Row(
                    children: <Widget>[
                      Text(
                        widget.day == null ? '今天的流水' : '当天流水',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${snap.entries.length} 条',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (snap.entries.isEmpty)
                  _EmptyToday(
                    palette: palette,
                    title: widget.day == null ? '今天还没有记录' : '这一天还没有记录',
                  )
                else
                  _Timeline(entries: snap.entries),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void _openSearch(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/search'),
      builder: (_) => const SearchPage(),
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.snap});

  final TodaySnapshot snap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int netCents = snap.incomeCents - snap.expenseCents;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.cardStroke),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F111827),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(
                  icon: Icons.timer_rounded,
                  label: '专注',
                  value: _focusText(snap.focusMinutes),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  icon: Icons.receipt_long_rounded,
                  label: '支出',
                  value: snap.expenseCents == 0
                      ? '¥0.00'
                      : '¥${_plain(snap.expenseCents)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(
                  icon: Icons.engineering_rounded,
                  label: '工时',
                  value: snap.workMinutes == 0
                      ? '0 小时'
                      : WorkEngine.durationText(snap.workMinutes),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  icon: Icons.monitor_weight_rounded,
                  label: '训练',
                  value: '${snap.workoutSets} 组',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: palette.cardStroke),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              Text(
                '全部账本 · '
                '收入 ${snap.incomeCents == 0 ? '¥0.00' : '¥${_plain(snap.incomeCents)}'} · '
                '结余 ${netCents == 0 ? '¥0.00' : '${netCents < 0 ? '-' : ''}¥${_plain(netCents.abs())}'}',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
              if (snap.workPayCents > 0)
                Text(
                  '今天工钱 ¥${_plain(snap.workPayCents)}',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              if (snap.weightText.isNotEmpty)
                Text(
                  '体重 ${snap.weightText}',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              if (snap.todoDone > 0 || snap.todoOpen > 0)
                Text(
                  '待办 完成 ${snap.todoDone} · 未完成 ${snap.todoOpen}',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
            ],
          ),
          if (snap.mistakeAdded > 0 ||
              snap.mistakeDue > 0 ||
              snap.mistakeReviewed > 0) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '错题 新录 ${snap.mistakeAdded} · 待重做 ${snap.mistakeDue} · '
              '今天重做 ${snap.mistakeReviewed} 次（会了 ${snap.mistakeKnown}）',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
        ],
      ),
    );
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

class _YearReviewCard extends StatelessWidget {
  const _YearReviewCard({required this.review});

  final YearReview review;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      key: const ValueKey<String>('today_year_review'),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/year-review'),
            builder: (_) => YearReviewPage(initialYear: review.year),
          ),
        );
      },
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.iconTileBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.calendar_month_rounded,
              size: 20,
              color: palette.brandBlueDark,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${review.year} 年',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  review.activeDays == 0
                      ? '还没有记录，点开看看这一年'
                      : '已记录 ${review.activeDays} 天 · ${review.records} 条',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: palette.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 15, color: palette.brandBlueDark),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(fontSize: 10, color: palette.textTertiary),
                ),
              ],
            ),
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
                            ? const Color(0xFF25A26B)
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
  const _EmptyToday({required this.palette, required this.title});

  final AppPalette palette;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardStroke),
      ),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.wb_sunny_outlined,
            size: 36,
            color: palette.textTertiary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
