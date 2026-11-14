import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/ledger_breakdown.dart';
import '../data/ledger_fixed.dart';
import '../data/ledger_icons.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import '../services/ledger_native.dart';
import '../services/ledger_reminder.dart';
import '../widgets/ledger_widgets.dart';
import 'ledger_page.dart';

/// 统计：收支概览 / 口径拆分 / 分类构成饼图 + 排行 / Top 商户 / 碎笔 / 趋势 / 预算进度
///
/// 「月 / 年」切换页面周期；月视图下再选一个「月份跨度」（本月 / 近 N 个月），
/// 整页所有卡片都按这个区间取数，趋势图的点数就是区间长度。
class LedgerStatsPage extends StatefulWidget {
  const LedgerStatsPage({super.key, this.initialMonth, this.initialFrom, this.initialTo});

  final DateTime? initialMonth;

  /// 从流水列表页跳进来时，把列表当前的区间一起带过来（左闭右开）
  final DateTime? initialFrom;
  final DateTime? initialTo;

  @override
  State<LedgerStatsPage> createState() => _LedgerStatsPageState();
}

enum _StatsMode { month, year }

class _LedgerStatsPageState extends State<LedgerStatsPage> {
  final LedgerStore _store = LedgerStore.instance;
  late final DateTime _initialMonth = DateTime(
    (widget.initialMonth ?? DateTime.now()).year,
    (widget.initialMonth ?? DateTime.now()).month,
    1,
  );

  /// 年视图看哪一年；月视图的区间默认就是这个月
  late DateTime _month = _initialMonth;

  /// 月视图的统计区间（起月 / 止月），单月时两者相等
  late DateTime _rangeFrom = _initialMonth;
  late DateTime _rangeTo = _initialMonth;

  EntryType _pieType = EntryType.expense;

  /// 月视图 / 年视图
  _StatsMode _mode = _StatsMode.month;

  /// 是否已从本机读过上次的口径（只读一次，之后以页面自己的状态为准）
  bool _prefsApplied = false;

  /// 默认只看当前账本；打开后跨全部账本汇总
  bool _allBooks = false;

  /// 碎笔卡片是否展开明细
  bool _microExpanded = false;

  /// 区间跨度（月数）
  int get _spanMonths => (L.monthDiff(_rangeFrom, _rangeTo) + 1);

  String get _periodWord {
    if (_mode == _StatsMode.year) return '今年';
    return _spanMonths == 1 ? '这个月' : '这段时间';
  }

  /// 标题上的区间描述
  String get _rangeLabel {
    if (_mode == _StatsMode.year) return '${_month.year} 年';
    if (_spanMonths == 1) return L.monthLabel(_rangeTo);
    final bool endsThisMonth = _rangeTo.year == DateTime.now().year && _rangeTo.month == DateTime.now().month;
    if (endsThisMonth) return '近 $_spanMonths 个月';
    if (_rangeFrom.year == _rangeTo.year) {
      return '${_rangeTo.year} 年 ${_rangeFrom.month} 月 – ${_rangeTo.month} 月';
    }
    return '${_rangeFrom.year} 年 ${_rangeFrom.month} 月 – ${_rangeTo.year} 年 ${_rangeTo.month} 月';
  }

  /// 区间明细，例如「2026 年 9 月 – 11 月」
  String get _rangeDetail {
    if (_mode == _StatsMode.year) {
      final int endMonth = _month.year == DateTime.now().year ? DateTime.now().month : 12;
      return '${_month.year} 年 1 月 – $endMonth 月';
    }
    if (_rangeFrom.year == _rangeTo.year) {
      return '${_rangeFrom.year} 年 ${_rangeFrom.month} 月 – ${_rangeTo.month} 月';
    }
    return '${_rangeFrom.year} 年 ${_rangeFrom.month} 月 – ${_rangeTo.year} 年 ${_rangeTo.month} 月';
  }

  /// 把月份对齐到 1 号
  DateTime _monthOf(DateTime d) => DateTime(d.year, d.month, 1);

  /// 上一区间（左闭右开）的文案，同环比那行用它说明「在跟谁比」
  String _prevLabelOf(DateTime f, DateTime t) {
    final DateTime last = t.subtract(const Duration(milliseconds: 1));
    if (f.year == last.year && f.month == last.month) return L.monthLabel(f);
    if (f.year == last.year) return '${f.year} 年 ${f.month} 月 – ${last.month} 月';
    return '${f.year} 年 ${f.month} 月 – ${last.year} 年 ${last.month} 月';
  }

  /// 读一次本机记住的口径：年/月模式 + 区间跨度（止月跟着当前月）
  ///
  /// 从流水列表页带区间进来时优先用那个窗口，不再套记住的跨度，免得两边对不上。
  void _applyPrefs() {
    if (_prefsApplied || !_store.loaded) return;
    _prefsApplied = true;
    final DateTime? f = widget.initialFrom;
    final DateTime? t = widget.initialTo;
    if (f != null && t != null && t.isAfter(f)) {
      _mode = _StatsMode.month;
      _rangeFrom = _monthOf(f);
      final DateTime last = t.subtract(const Duration(milliseconds: 1));
      _rangeTo = DateTime(last.year, last.month, 1);
      _month = _rangeTo;
      return;
    }
    _mode = _store.statsMode == 'year' ? _StatsMode.year : _StatsMode.month;
    final int span = _store.statsSpan;
    if (span > 1) {
      _rangeTo = _monthOf(_initialMonth);
      _rangeFrom = L.addMonths(_rangeTo, -(span - 1));
    }
  }

  Future<void> _rememberStatsView() async {
    await _store.setStatsView(
      mode: _mode == _StatsMode.year ? 'year' : 'month',
      span: _mode == _StatsMode.year ? _store.statsSpan : _spanMonths,
    );
  }

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _applyPrefs();
    if (!_store.loaded) {
      _store.load().then((_) {
        if (!mounted) return;
        _applyPrefs();
        setState(() {});
        _syncFixedReminders();
      });
    } else {
      _syncFixedReminders();
    }
  }

  /// 把「固定支出每月提醒」按当前设置重新推给原生（开过才排，关了一律清空）
  ///
  /// 返回通知权限是否到位：关掉提醒时一律算 true（没有权限也不影响）。
  Future<bool> _syncFixedReminders({bool ask = false}) {
    return LedgerReminder.syncFixed(_store, ask: ask);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool yearMode = _mode == _StatsMode.year;
    final DateTime from = yearMode ? DateTime(_month.year, 1, 1) : L.monthStart(_rangeFrom);
    final DateTime to = yearMode
        ? DateTime(_month.year + 1, 1, 1)
        : L.monthEnd(_rangeTo).add(const Duration(milliseconds: 1));
    final (int income, int expense) = _store.totalsIn(from, to, allBooks: _allBooks);
    final int net = income - expense;
    final Map<String, int> totals = _store.categoryTotals(_pieType, from, to, allBooks: _allBooks);
    final LedgerBreakdown split = LedgerBreakdown.of(_store, from: from, to: to, allBooks: _allBooks);
    // 趋势的点数 = 区间长度；年视图只画今年已过的月份（往年画满 12 个月），避免把未来月份画成 0
    final int trendMonths = yearMode ? (_month.year == DateTime.now().year ? DateTime.now().month : 12) : _spanMonths;
    final DateTime trendEnd = yearMode ? DateTime(_month.year, trendMonths, 1) : _rangeTo;
    final List<LedgerMonthTotal> trend = _store.trend(months: trendMonths, endMonth: trendEnd, allBooks: _allBooks);

    // 同环比：比前面一段同样长的窗口（月视图左移整段；年视图比去年同长度）
    final DateTime prevFrom = yearMode ? DateTime(_month.year - 1, 1, 1) : L.addMonths(from, -_spanMonths);
    final DateTime prevTo = yearMode ? DateTime(_month.year - 1, trendMonths + 1, 1) : from;
    final LedgerBreakdown prevSplit = LedgerBreakdown.of(_store, from: prevFrom, to: prevTo, allBooks: _allBooks);
    final (int prevIncome, int prevExpense) = _store.totalsIn(prevFrom, prevTo, allBooks: _allBooks);
    final Map<String, int> prevCatTotals = _store.categoryTotals(_pieType, prevFrom, prevTo, allBooks: _allBooks);
    final String prevLabel = yearMode ? '${_month.year - 1} 年' : _prevLabelOf(prevFrom, prevTo);
    final List<FixedExpense> fixed = LedgerFixed.detect(
      _store,
      marks: _store.fixedMarks,
      hides: _store.fixedHides,
      allBooks: _allBooks,
    );

    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        titleSpacing: 4,
        title: Row(
          children: [
            IconButton(
              key: const ValueKey<String>('ledger_stats_prev'),
              icon: const Icon(Icons.chevron_left_rounded, size: 22),
              onPressed: () => setState(() {
                if (yearMode) {
                  _month = DateTime(_month.year - 1, _month.month, 1);
                } else {
                  // 区间模式平移整段窗口一个月
                  _rangeFrom = L.addMonths(_rangeFrom, -1);
                  _rangeTo = L.addMonths(_rangeTo, -1);
                  _month = _rangeTo;
                }
              }),
            ),
            Text(
              _rangeLabel,
              key: const ValueKey<String>('ledger_stats_title'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
            IconButton(
              key: const ValueKey<String>('ledger_stats_next'),
              icon: const Icon(Icons.chevron_right_rounded, size: 22),
              onPressed: () => setState(() {
                if (yearMode) {
                  _month = DateTime(_month.year + 1, _month.month, 1);
                } else {
                  _rangeFrom = L.addMonths(_rangeFrom, 1);
                  _rangeTo = L.addMonths(_rangeTo, 1);
                  _month = _rangeTo;
                }
              }),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _scopeBar(palette),
          if (yearMode || _spanMonths > 1) ...[
            const SizedBox(height: 8),
            Text(
              _rangeDetail,
              key: const ValueKey<String>('ledger_stats_range_detail'),
              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
            ),
          ],
          const SizedBox(height: 10),
          _overview(
            palette,
            income,
            expense,
            net,
            prevIncome: prevIncome,
            prevExpense: prevExpense,
            prevLabel: prevLabel,
          ),
          const SizedBox(height: 18),
          _sectionHeader(palette, '口径拆分'),
          const SizedBox(height: 10),
          _splitCard(palette, split, prev: prevSplit, prevLabel: prevLabel),
          const SizedBox(height: 16),
          _sectionHeader(palette, _pieType == EntryType.expense ? '支出构成' : '收入构成', trailing: _pieToggle(palette)),
          const SizedBox(height: 10),
          _pieBlock(palette, totals, _pieType == EntryType.expense ? expense : income, prevTotals: prevCatTotals),
          const SizedBox(height: 18),
          _sectionHeader(palette, '支出 Top 商户'),
          const SizedBox(height: 10),
          _merchantCard(palette, split.topMerchants),
          const SizedBox(height: 18),
          _microCard(palette, split),
          const SizedBox(height: 18),
          _sectionHeader(palette, '固定支出', trailing: _fixedToggle(palette)),
          const SizedBox(height: 10),
          _fixedCard(palette, fixed),
          const SizedBox(height: 18),
          _sectionHeader(
            palette,
            yearMode
                ? (trendMonths == 12 ? '${_month.year} 年 12 个月趋势' : '${_month.year} 年 1–$trendMonths 月趋势')
                : (_spanMonths == 1
                      ? '${_rangeTo.month} 月趋势'
                      : (_rangeTo.year == DateTime.now().year && _rangeTo.month == DateTime.now().month
                            ? '近 $_spanMonths 个月趋势'
                            : '$_spanMonths 个月趋势')),
            trailing: yearMode ? null : _trendRangeToggle(palette),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 2),
            decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                LedgerTrendChart(months: trend),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _legendDot(const Color(kIncomeColor), '收入', palette),
                    const SizedBox(width: 16),
                    _legendDot(const Color(kExpenseColor), '支出', palette),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionHeader(palette, '预算进度'),
          const SizedBox(height: 10),
          _allBooks
              ? Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
                  child: Text('预算按账本单独设置，切回「当前账本」才能看进度', style: TextStyle(fontSize: 12.5, color: palette.textTertiary)),
                )
              : yearMode
              ? _yearBudgetBlock(palette, split)
              : (_spanMonths > 1 ? _spanBudgetBlock(palette, split) : _budgetBlock(palette, split.consumptionCents)),
        ],
      ),
    );
  }

  /// 当前账本 / 全部账本 切换
  Widget _scopeBar(AppPalette palette) {
    Widget chip(String label, bool active, VoidCallback onTap, {String? keyName}) {
      return GestureDetector(
        key: keyName == null ? null : ValueKey<String>(keyName),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active ? palette.brandBlue.withValues(alpha: 0.13) : palette.surfaceContainer,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: active ? palette.brandBlue : Colors.transparent),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? palette.brandBlue : palette.textSecondary,
            ),
          ),
        ),
      );
    }

    Widget modeChip(String label, _StatsMode m, String keyName) {
      final bool active = _mode == m;
      return GestureDetector(
        key: ValueKey<String>(keyName),
        onTap: () {
          setState(() {
            // 年视图翻过年份后切回月视图，把区间整体搬到那一年，别停在原地
            if (m == _StatsMode.month && _month.year != _rangeTo.year) {
              final int delta = (_month.year - _rangeTo.year) * 12;
              _rangeFrom = L.addMonths(_rangeFrom, delta);
              _rangeTo = L.addMonths(_rangeTo, delta);
              _month = _rangeTo;
            }
            _mode = m;
            if (m == _StatsMode.year) _month = DateTime(_rangeTo.year, _rangeTo.month, 1);
          });
          _rememberStatsView();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: active ? palette.brandBlue.withValues(alpha: 0.13) : palette.surfaceContainer,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: active ? palette.brandBlue : Colors.transparent),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? palette.brandBlue : palette.textSecondary,
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: chip(
                  '当前账本 · ${_store.bookNameOf(_store.activeBookId)}',
                  !_allBooks,
                  () => setState(() => _allBooks = false),
                  keyName: 'ledger_stats_scope_book',
                ),
              ),
              const SizedBox(width: 8),
              chip('全部账本', _allBooks, () => setState(() => _allBooks = true), keyName: 'ledger_stats_scope_all'),
            ],
          ),
        ),
        const SizedBox(width: 8),
        modeChip('月', _StatsMode.month, 'ledger_stats_mode_month'),
        const SizedBox(width: 6),
        modeChip('年', _StatsMode.year, 'ledger_stats_mode_year'),
      ],
    );
  }

  /// 统计区间入口：显示当前区间，点开可选起止月
  Widget _trendRangeToggle(AppPalette palette) {
    final String label;
    if (_spanMonths == 1) {
      label = '本月';
    } else if (_rangeTo.year == DateTime.now().year && _rangeTo.month == DateTime.now().month) {
      label = '$_spanMonths 个月';
    } else if (_rangeFrom.year == _rangeTo.year) {
      label = '${_rangeFrom.month}–${_rangeTo.month} 月';
    } else {
      label = '${_rangeFrom.year % 100}/${_rangeFrom.month}–${_rangeTo.year % 100}/${_rangeTo.month}';
    }
    return GestureDetector(
      key: const ValueKey<String>('ledger_stats_span'),
      onTap: () {
        _pickRange(palette);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 4, 6, 4),
        decoration: BoxDecoration(
          color: palette.brandBlue.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: palette.brandBlue),
            ),
            Icon(Icons.expand_more_rounded, size: 15, color: palette.brandBlue),
          ],
        ),
      ),
    );
  }

  /// 选一个具体月份（底部列表，最多回溯 36 个月）
  Future<DateTime?> _pickOneMonth(AppPalette palette, {required DateTime value, required String title}) async {
    final DateTime now = DateTime.now();
    final DateTime oldest = DateTime(now.year - 3, now.month, 1);
    final List<DateTime> months = <DateTime>[];
    DateTime cursor = _monthOf(now);
    while (!cursor.isBefore(oldest)) {
      months.add(cursor);
      cursor = L.addMonths(cursor, -1);
    }

    return showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.55,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
                  child: Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.textPrimary),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.close_rounded, size: 20, color: palette.textTertiary),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: months.length,
                    itemBuilder: (BuildContext c, int i) {
                      final DateTime m = months[i];
                      final bool active = m.year == value.year && m.month == value.month;
                      return InkWell(
                        key: ValueKey<String>('ledger_range_month_${m.year}-${m.month}'),
                        onTap: () => Navigator.of(ctx).pop(m),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          child: Row(
                            children: [
                              Text(
                                '${m.year} 年 ${m.month} 月',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  color: active ? palette.brandBlue : palette.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              if (active) Icon(Icons.check_rounded, size: 18, color: palette.brandBlue),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickRange(AppPalette palette) async {
    DateTime pickFrom = _rangeFrom;
    DateTime pickTo = _rangeTo;
    final DateTime now = _monthOf(DateTime.now());

    final (DateTime, DateTime)? picked = await showModalBottomSheet<(DateTime, DateTime)>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx2, StateSetter setSheet) {
            Widget monthBox(String keyName, bool isFrom) => GestureDetector(
              key: ValueKey<String>(keyName),
              onTap: () async {
                final DateTime? chosen = await _pickOneMonth(
                  palette,
                  value: isFrom ? pickFrom : pickTo,
                  title: isFrom ? '选择起始月' : '选择结束月',
                );
                if (chosen == null) return;
                setSheet(() {
                  if (isFrom) {
                    pickFrom = chosen;
                    if (pickTo.isBefore(pickFrom)) pickTo = pickFrom;
                  } else {
                    pickTo = chosen;
                    if (pickTo.isBefore(pickFrom)) pickFrom = pickTo;
                  }
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(11)),
                child: Text(
                  '${isFrom ? pickFrom.year : pickTo.year} 年 ${isFrom ? pickFrom.month : pickTo.month} 月',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
              ),
            );

            Widget quick(int months) {
              final bool active = L.monthDiff(pickFrom, pickTo) + 1 == months;
              return GestureDetector(
                key: ValueKey<String>('ledger_range_quick_$months'),
                onTap: () => setSheet(() {
                  pickTo = now;
                  pickFrom = L.addMonths(now, -(months - 1));
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? palette.brandBlue.withValues(alpha: 0.13) : palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: active ? palette.brandBlue : Colors.transparent),
                  ),
                  child: Text(
                    months == 1 ? '本月' : '近 $months 个月',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? palette.brandBlue : palette.textSecondary,
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '统计区间',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.textPrimary),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => Navigator.of(ctx).pop(),
                          child: Icon(Icons.close_rounded, size: 20, color: palette.textTertiary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '概览、口径、构成、商户、碎笔、趋势全部按这个区间算；起止选同一个月就是单月视图',
                      style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text('从', style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                        const SizedBox(width: 6),
                        monthBox('ledger_range_from', true),
                        const SizedBox(width: 8),
                        Text('到', style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                        const SizedBox(width: 6),
                        monthBox('ledger_range_to', false),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: [quick(1), quick(3), quick(6), quick(12)]),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: GestureDetector(
                        key: const ValueKey<String>('ledger_range_apply'),
                        onTap: () => Navigator.of(ctx).pop((pickFrom, pickTo)),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(color: palette.brandBlue, borderRadius: BorderRadius.circular(11)),
                          child: const Text(
                            '应用',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked == null || !mounted) return;
    setState(() {
      _rangeFrom = _monthOf(picked.$1);
      _rangeTo = _monthOf(picked.$2);
      _month = _rangeTo;
    });
    _rememberStatsView();
  }

  Widget _sectionHeader(AppPalette palette, String text, {Widget? trailing}) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.textPrimary),
        ),
        const Spacer(),
        trailing ?? const SizedBox.shrink(),
      ],
    );
  }

  Widget _legendDot(Color color, String label, AppPalette palette) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, color: palette.textSecondary)),
      ],
    );
  }

  Widget _overview(
    AppPalette palette,
    int income,
    int expense,
    int net, {
    int prevIncome = 0,
    int prevExpense = 0,
    String prevLabel = '',
  }) {
    Widget cell(String label, String value, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color, letterSpacing: -0.4),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              cell('收入', L.money(income), const Color(kIncomeColor)),
              cell('支出', L.money(expense), const Color(kExpenseColor)),
              cell('结余', L.money(net), net >= 0 ? palette.textPrimary : palette.danger),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            prevLabel.isEmpty
                ? '较上一区间：—'
                : '较 $prevLabel：支出 ${LedgerBreakdown.deltaText(expense, prevExpense)} · '
                      '收入 ${LedgerBreakdown.deltaText(income, prevIncome)}',
            key: const ValueKey<String>('ledger_stats_prev_overview'),
            style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _splitCard(AppPalette palette, LedgerBreakdown s, {LedgerBreakdown? prev, String prevLabel = ''}) {
    Widget line(String label, String value, {String sub = ''}) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 74,
              child: Text(label, style: TextStyle(fontSize: 12.5, color: palette.textSecondary)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: TextStyle(fontSize: 12.5, color: palette.textPrimary, height: 1.3)),
                  if (sub.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub, style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.3)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final String socialValue = s.socialExpenseCents == 0 && s.socialIncomeCents == 0
        ? '$_periodWord没有转账 / 红包'
        : '支出 ${L.money(s.socialExpenseCents)} · ${s.socialExpenseCount} 笔';
    final String socialSub = s.socialIncomeCents > 0
        ? '收入 ${L.money(s.socialIncomeCents)} · ${s.socialIncomeCount} 笔'
        : '';
    final String transferValue = s.transferCount == 0
        ? '$_periodWord没有提现 / 充值'
        : '${L.money(s.transferCents)} · ${s.transferCount} 笔';
    final String transferSub = s.transferCount == 0 ? '' : '提现 / 充值，不进收支统计';
    final String refundValue = s.refundedExpenseCount == 0
        ? '$_periodWord没有退款'
        : '原单 ${L.money(s.refundedExpenseCents)} · ${s.refundedExpenseCount} 笔';
    final String refundSub = s.refundIncomeCount > 0
        ? '退回 ${L.money(s.refundIncomeCents)} · ${s.refundIncomeCount} 笔'
        : '';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('真实消费', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
          const SizedBox(height: 3),
          Text(
            L.money(s.consumptionCents),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text('${s.consumptionCount} 笔 · 已剔除人情往来与退款原单', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
          if (prev != null && prevLabel.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '较 $prevLabel ${LedgerBreakdown.deltaText(s.consumptionCents, prev.consumptionCents)}'
                '（${L.money(prev.consumptionCents)} → ${L.money(s.consumptionCents)}）',
                key: const ValueKey<String>('ledger_stats_prev_consumption'),
                style: TextStyle(fontSize: 11, color: palette.textTertiary),
              ),
            ),
          const SizedBox(height: 8),
          Divider(height: 1, thickness: 1, color: palette.cardStroke),
          line('人情往来', socialValue, sub: socialSub),
          line('资金搬运', transferValue, sub: transferSub),
          line('退款冲抵', refundValue, sub: refundSub),
        ],
      ),
    );
  }

  Widget _merchantCard(AppPalette palette, List<MerchantTotal> merchants) {
    if (merchants.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
        child: Text('$_periodWord还没有支出', style: TextStyle(fontSize: 12.5, color: palette.textTertiary)),
      );
    }
    final List<MerchantTotal> top = merchants.take(6).toList();
    final int max = top.first.cents;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          for (int i = 0; i < top.length; i++) ...[
            GestureDetector(
              key: ValueKey<String>('ledger_drill_merchant_$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _drill(title: top[i].name, merchant: top[i].name, type: EntryType.expense),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      child: Text('${i + 1}', style: TextStyle(fontSize: 11.5, color: palette.textTertiary)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            top[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: palette.textPrimary),
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: max == 0 ? 0 : top[i].cents / max,
                              minHeight: 3,
                              backgroundColor: palette.surface,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                const Color(kExpenseColor).withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          L.money(top[i].cents),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                        ),
                        const SizedBox(height: 1),
                        Text('${top[i].count} 笔', style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (i != top.length - 1) Divider(height: 1, thickness: 1, color: palette.cardStroke),
          ],
        ],
      ),
    );
  }

  Widget _microCard(AppPalette palette, LedgerBreakdown s) {
    final double share = s.consumptionCents <= 0 ? 0 : (s.microCents / s.consumptionCents * 100);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '碎笔（单笔 < ¥${(LedgerBreakdown.microThresholdCents / 100).toStringAsFixed(0)}）',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
              const Spacer(),
              if (s.microCount > 0)
                GestureDetector(
                  key: const ValueKey<String>('ledger_stats_micro_toggle'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _microExpanded = !_microExpanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                    child: Row(
                      children: [
                        Text(_microExpanded ? '收起' : '展开', style: TextStyle(fontSize: 12, color: palette.brandBlue)),
                        Icon(
                          _microExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          size: 16,
                          color: palette.brandBlue,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            s.microCount == 0
                ? '$_periodWord没有 5 元以下的支出'
                : '${s.microCount} 笔 · ${L.money(s.microCents)} · 占真实消费 ${share.toStringAsFixed(1)}%',
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary, height: 1.35),
          ),
          if (_microExpanded && s.microMerchants.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: palette.cardStroke),
            const SizedBox(height: 4),
            for (final MerchantTotal m in s.microMerchants.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                      ),
                    ),
                    Text(
                      '${m.count} 笔 · ${L.money(m.cents)}',
                      style: TextStyle(fontSize: 12, color: palette.textTertiary),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _fixedToggle(AppPalette palette) {
    return GestureDetector(
      key: const ValueKey<String>('ledger_fixed_open'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openFixedSheet(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('设置', style: TextStyle(fontSize: 12, color: palette.brandBlue)),
            Icon(Icons.chevron_right_rounded, size: 16, color: palette.brandBlue),
          ],
        ),
      ),
    );
  }

  /// 识别条件面板：五个滑杆，改完立刻重算并显示「当前能认出几项」
  Future<void> _openFixedRules() async {
    final AppPalette palette = paletteOf(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final AppPalette p = paletteOf(ctx);
            final FixedRules rules = FixedRules.fromStore(_store);
            final List<FixedExpense> auto = LedgerFixed.detect(
              _store,
              marks: _store.fixedMarks,
              hides: _store.fixedHides,
              allBooks: _allBooks,
            ).where((FixedExpense f) => !f.manual).toList();

            Widget sliderRow({
              required String id,
              required String label,
              required double value,
              required double min,
              required double max,
              required int divisions,
              required String valueText,
              required Future<void> Function(double) onChanged,
            }) {
              return Column(
                key: ValueKey<String>('ledger_fixed_rule_$id'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
                      ),
                      Text(valueText, style: TextStyle(fontSize: 12, color: p.brandBlue)),
                    ],
                  ),
                  Slider(
                    value: value.clamp(min, max).toDouble(),
                    min: min,
                    max: max,
                    divisions: divisions,
                    label: valueText,
                    activeColor: p.brandBlue,
                    onChanged: (double v) async {
                      await onChanged(v);
                      setSheet(() {});
                    },
                  ),
                ],
              );
            }

            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.86),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(color: p.cardStroke, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '固定支出的识别条件',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '放宽会多认几个，收紧只留最规整的。手动标记的商户不受这些条件限制。',
                        style: TextStyle(fontSize: 11.5, color: p.textTertiary, height: 1.4),
                      ),
                      const SizedBox(height: 4),
                      sliderRow(
                        id: 'months',
                        label: '至少连续出现',
                        value: rules.minMonths.toDouble(),
                        min: FixedRules.minMonthsFloor.toDouble(),
                        max: FixedRules.minMonthsCeil.toDouble(),
                        divisions: FixedRules.minMonthsCeil - FixedRules.minMonthsFloor,
                        valueText: '${rules.minMonths} 个月',
                        onChanged: (double v) => _store.setFixedRules(minMonths: v.round()),
                      ),
                      sliderRow(
                        id: 'deviation',
                        label: '每月金额波动不超过',
                        value: rules.maxDeviation * 100,
                        min: FixedRules.deviationFloorPct.toDouble(),
                        max: FixedRules.deviationCeilPct.toDouble(),
                        divisions: (FixedRules.deviationCeilPct - FixedRules.deviationFloorPct) ~/ 5,
                        valueText: '${(rules.maxDeviation * 100).round()}%',
                        onChanged: (double v) => _store.setFixedRules(deviationPct: v.round()),
                      ),
                      sliderRow(
                        id: 'permonth',
                        label: '平均每月最多几笔',
                        value: rules.maxPerMonth * 10,
                        min: FixedRules.perMonthFloorTenth.toDouble(),
                        max: FixedRules.perMonthCeilTenth.toDouble(),
                        divisions: FixedRules.perMonthCeilTenth - FixedRules.perMonthFloorTenth,
                        valueText: '${rules.maxPerMonth.toStringAsFixed(1)} 笔',
                        onChanged: (double v) => _store.setFixedRules(perMonthTenth: v.round()),
                      ),
                      sliderRow(
                        id: 'lookback',
                        label: '往前看几个月',
                        value: rules.lookbackMonths.toDouble(),
                        min: FixedRules.lookbackFloor.toDouble(),
                        max: FixedRules.lookbackCeil.toDouble(),
                        divisions: FixedRules.lookbackCeil - FixedRules.lookbackFloor,
                        valueText: '${rules.lookbackMonths} 个月',
                        onChanged: (double v) => _store.setFixedRules(lookbackMonths: v.round()),
                      ),
                      sliderRow(
                        id: 'stale',
                        label: '最近一次距今最多',
                        value: rules.maxStaleMonths.toDouble(),
                        min: FixedRules.staleFloor.toDouble(),
                        max: FixedRules.staleCeil.toDouble(),
                        divisions: FixedRules.staleCeil - FixedRules.staleFloor,
                        valueText: '${rules.maxStaleMonths} 个月',
                        onChanged: (double v) => _store.setFixedRules(maxStaleMonths: v.round()),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: p.surfaceContainer, borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          auto.isEmpty
                              ? '当前条件下自动认出 0 项'
                              : '当前条件下自动认出 ${auto.length} 项：${auto.take(4).map((FixedExpense f) => f.name).join('、')}'
                                    '${auto.length > 4 ? ' 等' : ''}',
                          key: const ValueKey<String>('ledger_fixed_rules_result'),
                          style: TextStyle(fontSize: 12, color: p.textSecondary, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          TextButton(
                            key: const ValueKey<String>('ledger_fixed_rules_reset'),
                            onPressed: rules.isDefault
                                ? null
                                : () async {
                                    await _store.resetFixedRules();
                                    setSheet(() {});
                                  },
                            child: Text(
                              '恢复默认',
                              style: TextStyle(fontSize: 12, color: rules.isDefault ? p.textTertiary : p.brandBlue),
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: Text('完成', style: TextStyle(fontSize: 13, color: p.brandBlue)),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (mounted) setState(() {});
  }

  Widget _fixedCard(AppPalette palette, List<FixedExpense> items) {
    final int total = items.fold<int>(0, (int acc, FixedExpense f) => acc + f.monthlyCents);
    final bool remind = _store.fixedReminder;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (items.isEmpty)
            Text(
              '还没认出固定支出。自动识别的条件是：同一商户连续 ${FixedRules.fromStore(_store).minMonths} 个月出现、'
              '每月金额波动 ≤ ${(FixedRules.fromStore(_store).maxDeviation * 100).round()}%、'
              '平均每月 ≤ ${FixedRules.fromStore(_store).maxPerMonth} 笔；也可以点右上角「设置」手动标或放宽条件。',
              key: const ValueKey<String>('ledger_fixed_empty'),
              style: TextStyle(fontSize: 12, color: palette.textTertiary, height: 1.45),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '每月约 ${L.money(total)} · ${items.length} 项',
                    key: const ValueKey<String>('ledger_fixed_total'),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                ),
                Text('固定支出', style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
              ],
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < items.length; i++) ...[
              GestureDetector(
                key: ValueKey<String>('ledger_fixed_item_$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _drill(title: items[i].name, merchant: items[i].name, type: EntryType.expense),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          items[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        ),
                      ),
                      Text(
                        '${items[i].months} 个月 · 每月 ${L.money(items[i].monthlyCents)}',
                        style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                      ),
                    ],
                  ),
                ),
              ),
              if (i != items.length - 1) Divider(height: 1, thickness: 1, color: palette.cardStroke),
            ],
          ],
          const SizedBox(height: 8),
          Text(
            remind ? '每月 ${_store.fixedReminderDay} 日提醒已开' : '每月提醒未开，点右上角「设置」可以开',
            key: const ValueKey<String>('ledger_fixed_remind_state'),
            style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }

  /// 固定支出设置：每月提醒开关 + 提醒日 + 手动标记哪些商户算固定支出
  Future<void> _openFixedSheet() async {
    final List<FixedExpense> detected = LedgerFixed.detect(
      _store,
      marks: _store.fixedMarks,
      hides: _store.fixedHides,
      allBooks: _allBooks,
    );
    final Map<String, FixedExpense> byName = <String, FixedExpense>{for (final FixedExpense f in detected) f.name: f};
    // 候选：已认出来的 + 手动标过的 + 本区间 Top 商户（归一后去重）
    final List<String> candidates = <String>[];
    void add(String raw) {
      final String n = LedgerBreakdown.normalizeMerchant(raw);
      if (n.isEmpty || candidates.contains(n)) return;
      candidates.add(n);
    }

    for (final FixedExpense f in detected) {
      add(f.name);
    }
    for (final String m in _store.fixedMarks) {
      add(m);
    }
    final bool yearMode = _mode == _StatsMode.year;
    final DateTime from = yearMode ? DateTime(_month.year, 1, 1) : L.monthStart(_rangeFrom);
    final DateTime to = yearMode
        ? DateTime(_month.year + 1, 1, 1)
        : L.monthEnd(_rangeTo).add(const Duration(milliseconds: 1));
    final LedgerBreakdown split = LedgerBreakdown.of(_store, from: from, to: to, allBooks: _allBooks);
    for (final MerchantTotal m in split.topMerchants.take(12)) {
      add(m.name);
    }

    final AppPalette palette = paletteOf(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final AppPalette p = paletteOf(ctx);
            final bool remind = _store.fixedReminder;
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(color: p.cardStroke, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '固定支出设置',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      key: const ValueKey<String>('ledger_fixed_rules'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () async {
                        await _openFixedRules();
                        setSheet(() {});
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('识别条件', style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${FixedRules.fromStore(_store).summary} · 回看 ${_store.fixedLookbackMonths} 个月'
                                    '${FixedRules.fromStore(_store).isDefault ? '（默认）' : ''}',
                                    key: const ValueKey<String>('ledger_fixed_rules_summary'),
                                    style: TextStyle(fontSize: 11, color: p.textTertiary, height: 1.35),
                                  ),
                                ],
                              ),
                            ),
                            Text('调整', style: TextStyle(fontSize: 12, color: p.brandBlue)),
                            Icon(Icons.chevron_right_rounded, size: 16, color: p.brandBlue),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      key: const ValueKey<String>('ledger_fixed_remind_switch'),
                      contentPadding: EdgeInsets.zero,
                      value: remind,
                      title: Text('每月提醒', style: TextStyle(fontSize: 13.5, color: p.textPrimary)),
                      subtitle: Text(
                        remind ? '每月 ${_store.fixedReminderDay} 日上午 9 点提醒一次当月固定支出' : '开了会在每月固定日子弹一条通知，提示核对固定支出',
                        style: TextStyle(fontSize: 11, color: p.textTertiary),
                      ),
                      onChanged: (bool v) async {
                        await _store.setFixedReminder(enabled: v);
                        setSheet(() {});
                        if (mounted) setState(() {});
                        final bool granted = await _syncFixedReminders(ask: true);
                        if (!granted && v && mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('通知权限没给，提醒暂时不会弹；可在系统设置里打开')));
                        }
                        if (mounted) setState(() {});
                      },
                    ),
                    if (remind) ...[
                      const SizedBox(height: 2),
                      Text('提醒日', style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: <Widget>[
                          for (final int d in <int>[1, 5, 10, 15, 20])
                            GestureDetector(
                              key: ValueKey<String>('ledger_fixed_day_$d'),
                              onTap: () async {
                                await _store.setFixedReminder(day: d);
                                setSheet(() {});
                                await _syncFixedReminders();
                                if (mounted) setState(() {});
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _store.fixedReminderDay == d
                                      ? p.brandBlue.withValues(alpha: 0.12)
                                      : p.surfaceContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '$d 日',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _store.fixedReminderDay == d ? p.brandBlue : p.textTertiary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Divider(height: 1, thickness: 1, color: p.cardStroke),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.42),
                      child: candidates.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text('这个区间里还没有可选的商户', style: TextStyle(fontSize: 12.5, color: p.textTertiary)),
                            )
                          : ListView.builder(
                              key: const ValueKey<String>('ledger_fixed_candidates'),
                              shrinkWrap: true,
                              itemCount: candidates.length,
                              itemBuilder: (BuildContext c, int i) {
                                final String name = candidates[i];
                                final bool checked =
                                    _store.fixedMarks.contains(name) ||
                                    (byName.containsKey(name) && !_store.fixedHides.contains(name));
                                final FixedExpense? f = byName[name];
                                return CheckboxListTile(
                                  key: ValueKey<String>('ledger_fixed_pick_$i'),
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  value: checked,
                                  activeColor: p.brandBlue,
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                                  ),
                                  subtitle: f == null
                                      ? null
                                      : Text(
                                          '${f.months} 个月 · 每月 ${L.money(f.monthlyCents)}',
                                          style: TextStyle(fontSize: 11, color: p.textTertiary),
                                        ),
                                  onChanged: (bool? v) async {
                                    await _store.setFixedMark(name, v == true);
                                    setSheet(() {});
                                    if (mounted) setState(() {});
                                    await _syncFixedReminders();
                                  },
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton(
                          key: const ValueKey<String>('ledger_fixed_test'),
                          onPressed: () async {
                            final bool ok = await LedgerNative.testAlarm(
                              title: '固定支出测试提醒',
                              body: '这条是记账自检通知，15 秒后弹出；能收到就说明提醒链路是通的',
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(ok ? '15 秒后弹测试通知，注意看通知栏' : '排不上测试通知，先检查通知权限')));
                          },
                          child: Text('试一条通知', style: TextStyle(fontSize: 12, color: p.brandBlue)),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text('完成', style: TextStyle(fontSize: 13, color: p.brandBlue)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (mounted) setState(() {});
  }

  Widget _pieToggle(AppPalette palette) {
    Widget item(EntryType t, String label) {
      final bool active = _pieType == t;
      return GestureDetector(
        onTap: () => setState(() => _pieType = t),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active ? palette.brandBlue.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: TextStyle(fontSize: 12, color: active ? palette.brandBlue : palette.textTertiary)),
        ),
      );
    }

    return Row(children: [item(EntryType.expense, '支出'), item(EntryType.income, '收入')]);
  }

  Widget _pieBlock(
    AppPalette palette,
    Map<String, int> totals,
    int total, {
    Map<String, int> prevTotals = const <String, int>{},
  }) {
    if (totals.isEmpty || total <= 0) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
        child: Text('$_periodWord还没有记录', style: TextStyle(fontSize: 13, color: palette.textTertiary)),
      );
    }
    final List<PieSlice> slices = <PieSlice>[];
    final List<MapEntry<String, int>> sorted = totals.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value));
    for (final MapEntry<String, int> e in sorted) {
      final LedgerCategory? c = _store.categoryById(e.key);
      slices.add(PieSlice(label: c?.name ?? '未分类', value: e.value, color: Color(c?.color ?? 0xFF8A6A5B)));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Row(
            children: [
              LedgerPieChart(slices: slices, size: 118),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('合计 ${L.money(total)}', style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                    const SizedBox(height: 6),
                    for (final PieSlice s in slices.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                s.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                              ),
                            ),
                            Text(
                              '${(s.value * 100 / total).toStringAsFixed(0)}%',
                              style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 18, color: palette.cardStroke),
          for (int i = 0; i < sorted.length; i++)
            _rankRow(palette, i + 1, sorted[i], total, prevTotals[sorted[i].key] ?? 0),
        ],
      ),
    );
  }

  /// 分类 / 商户行点开：只看这一项在**当前区间**里的流水（只读，不改任何统计口径）
  Future<void> _drill({required String title, String categoryId = '', String merchant = '', EntryType? type}) async {
    final bool yearMode = _mode == _StatsMode.year;
    final DateTime from = yearMode ? DateTime(_month.year, 1, 1) : L.monthStart(_rangeFrom);
    final DateTime to = yearMode
        ? DateTime(_month.year + 1, 1, 1)
        : L.monthEnd(_rangeTo).add(const Duration(milliseconds: 1));
    final List<LedgerEntry> list =
        _store
            .query(from: from, to: to, type: type, categoryId: categoryId, allBooks: _allBooks)
            .where((LedgerEntry e) => merchant.isEmpty || LedgerBreakdown.merchantMatches(e, merchant))
            .toList()
          ..sort((LedgerEntry a, LedgerEntry b) => b.time.compareTo(a.time));
    final int sum = list.fold<int>(0, (int acc, LedgerEntry e) => acc + e.amountCents);
    final AppPalette palette = paletteOf(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (BuildContext ctx) {
        final AppPalette p = paletteOf(ctx);
        final double maxList = MediaQuery.of(ctx).size.height * 0.58;
        final double listHeight = (list.length * 58.0).clamp(64.0, maxList);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: p.cardStroke, borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 6, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            key: const ValueKey<String>('ledger_drill_title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$_rangeLabel · ${list.length} 笔 · 合计 ${L.money(sum)}',
                            style: TextStyle(fontSize: 11.5, color: p.textTertiary),
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            key: const ValueKey<String>('ledger_drill_open'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LedgerPage(
                                    initialFrom: from,
                                    initialTo: to,
                                    initialType: type,
                                    initialCategoryId: categoryId,
                                    initialMerchant: merchant,
                                  ),
                                ),
                              );
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('在流水列表里看', style: TextStyle(fontSize: 12, color: p.brandBlue)),
                                Icon(Icons.chevron_right_rounded, size: 14, color: p.brandBlue),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>('ledger_drill_close'),
                      icon: Icon(Icons.close_rounded, size: 20, color: p.textTertiary),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: p.cardStroke),
              SizedBox(
                height: listHeight,
                child: list.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('这个区间里没有相关流水', style: TextStyle(fontSize: 12.5, color: p.textTertiary)),
                      )
                    : ListView.separated(
                        key: const ValueKey<String>('ledger_drill_list'),
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                        itemCount: list.length,
                        separatorBuilder: (BuildContext c, int i) =>
                            Divider(height: 1, thickness: 1, color: p.cardStroke),
                        itemBuilder: (BuildContext c, int index) {
                          final LedgerEntry e = list[index];
                          final bool isIncome = e.type == EntryType.income;
                          final Color amountColor = isIncome
                              ? const Color(kIncomeColor)
                              : (e.type == EntryType.expense ? const Color(kExpenseColor) : p.textSecondary);
                          // 备注拆两段：首段是商户，第二段是商品；导入流水第二段常是「商户单号 xxx」，不显示
                          final String merchantName = merchant.isEmpty ? LedgerBreakdown.merchantOf(e) : merchant;
                          final String note = e.note.trim();
                          final int sep = note.indexOf(' · ');
                          final String detail = sep > 0 ? note.substring(sep + 3).trim() : '';
                          final bool detailIsNoise = detail.startsWith('商户单号') || detail.isEmpty;
                          final List<String> marks = <String>[
                            if (e.refunded) '已退款',
                            ...e.tags.where((String t) => t == LedgerBreakdown.refundTag || t == '转账' || t == '红包'),
                          ];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 52,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(L.dayShort(e.time), style: TextStyle(fontSize: 12, color: p.textSecondary)),
                                      const SizedBox(height: 1),
                                      Text(L.time(e.time), style: TextStyle(fontSize: 10.5, color: p.textTertiary)),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        merchantName.isEmpty ? (note.isEmpty ? '无备注' : note) : merchantName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12.5, color: p.textPrimary, height: 1.3),
                                      ),
                                      if (!detailIsNoise)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            detail,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 11, color: p.textSecondary),
                                          ),
                                        ),
                                      if (marks.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            marks.join(' · '),
                                            style: TextStyle(fontSize: 10.5, color: p.textTertiary),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${isIncome ? '+' : (e.type == EntryType.expense ? '-' : '')}${L.money(e.amountCents)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: amountColor,
                                    decoration: e.refunded ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _rankRow(AppPalette palette, int rank, MapEntry<String, int> e, int total, int prevCents) {
    final LedgerCategory? c = _store.categoryById(e.key);
    final double ratio = total <= 0 ? 0 : e.value / total;
    return GestureDetector(
      key: ValueKey<String>('ledger_drill_cat_${e.key}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _drill(title: c?.name ?? '未分类', categoryId: e.key, type: _pieType),
      child: _rankRowBody(palette, rank, e, total, c, ratio, prevCents),
    );
  }

  Widget _rankRowBody(
    AppPalette palette,
    int rank,
    MapEntry<String, int> e,
    int total,
    LedgerCategory? c,
    double ratio,
    int prevCents,
  ) {
    final String delta = LedgerBreakdown.deltaText(e.value, prevCents);
    // 支出涨了算「变多」，用提示色；降了用收入绿。收入构成那一侧反过来不影响可读性，统一按涨红跌绿。
    final Color deltaColor = delta.startsWith('+')
        ? palette.danger
        : (delta == '持平' || delta == '—' || delta == '新增' ? palette.textTertiary : const Color(kIncomeColor));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: Text('$rank', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
          ),
          Icon(ledgerIcon(c?.iconKey ?? 'more'), size: 15, color: Color(c?.color ?? 0xFF8A6A5B)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c?.name ?? '未分类',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                      ),
                    ),
                    Text(
                      delta,
                      key: ValueKey<String>('ledger_rank_delta_${e.key}'),
                      style: TextStyle(fontSize: 11, color: deltaColor),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      L.plain(e.value),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: ratio.clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: palette.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(c?.color ?? 0xFF8A6A5B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 区间 / 年视图下的分类预算：每一类按「分类月预算 × 月数」看进度
  ///
  /// 与总预算同一口径，避免出现「总预算按累计、分类预算还按单月」两套算法。
  List<Widget> _catBudgetRows(AppPalette palette, int monthsCount, DateTime from, DateTime to) {
    final Map<String, int> budgets = _store.budget.byCategory;
    if (budgets.isEmpty) return const <Widget>[];
    final Map<String, int> actual = _store.categoryTotals(EntryType.expense, from, to);
    return <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Divider(height: 1, thickness: 1, color: palette.cardStroke),
      ),
      Text(
        '分类预算（月预算 × $monthsCount 个月）',
        key: const ValueKey<String>('ledger_span_cat_title'),
        style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
      ),
      const SizedBox(height: 8),
      for (final MapEntry<String, int> e in budgets.entries)
        Builder(
          builder: (BuildContext ctx) {
            final LedgerCategory? c = _store.categoryById(e.key);
            final int used = actual[e.key] ?? 0;
            final int cap = e.value * monthsCount;
            final bool over = used > cap;
            return Padding(
              key: ValueKey<String>('ledger_span_cat_${e.key}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(c?.name ?? '分类', style: TextStyle(fontSize: 12, color: palette.textPrimary)),
                      ),
                      Text(
                        '${L.plain(used)} / ${L.plain(cap)}',
                        style: TextStyle(fontSize: 11.5, color: over ? palette.danger : palette.textTertiary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: cap <= 0 ? 0 : (used / cap).clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: palette.surface,
                      valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : Color(c?.color ?? 0xFF25A26B)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
    ];
  }

  /// 区间模式下的预算：上限 = 月预算 × 区间月数，按月度累计口径比进度
  ///
  /// 预算本身是按月设的，区间只是把几个月加起来，所以不引入「区间总预算」这一层口径；
  /// 同时给月均已用与月预算两个数，方便看出整体是超了还是没花完。
  Widget _spanBudgetBlock(AppPalette palette, LedgerBreakdown s) {
    final int monthsCount = _spanMonths <= 0 ? 1 : _spanMonths;
    final int avg = s.consumptionCents ~/ monthsCount;
    final int monthly = _store.budget.totalCents;
    final int cap = monthly * monthsCount;
    final bool hasBudget = monthly > 0;
    final bool over = hasBudget && s.consumptionCents > cap;
    final int left = cap - s.consumptionCents;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('区间消费（$monthsCount 个月）', style: TextStyle(fontSize: 13, color: palette.textPrimary)),
              ),
              Text(
                L.money(s.consumptionCents),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            hasBudget ? '${L.plain(s.consumptionCents)} / ${L.plain(cap)}' : '月均 ${L.money(avg)} · 按 $monthsCount 个月算',
            key: const ValueKey<String>('ledger_span_budget_used'),
            style: TextStyle(fontSize: 12, color: over ? palette.danger : palette.textSecondary),
          ),
          if (hasBudget) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (s.consumptionCents / cap).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: palette.surface,
                valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : palette.brandBlue),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              over
                  ? '超出累计上限 ${L.money(-left)} · 月均 ${L.money(avg)}，月预算 ${L.money(monthly)}'
                  : '还剩 ${L.money(left)} · 月均 ${L.money(avg)}，月预算 ${L.money(monthly)}',
              key: const ValueKey<String>('ledger_span_budget_left'),
              style: TextStyle(fontSize: 11.5, color: over ? palette.danger : palette.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              '上限按「月预算 × $monthsCount 个月」算；某个月单独超没超，切回单月看',
              style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text('还没有设置预算，可以在「记账设置 → 预算」里加一个月度上限', style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
          ],
          ..._catBudgetRows(
            palette,
            monthsCount,
            L.monthStart(_rangeFrom),
            L.monthEnd(_rangeTo).add(const Duration(milliseconds: 1)),
          ),
        ],
      ),
    );
  }

  /// 年视图下的预算：上限 = 月预算 × 已过月数，口径与区间一致
  Widget _yearBudgetBlock(AppPalette palette, LedgerBreakdown s) {
    final int monthsCount = _month.year == DateTime.now().year ? DateTime.now().month : 12;
    final int months = monthsCount <= 0 ? 1 : monthsCount;
    final int avg = s.consumptionCents ~/ months;
    final int monthly = _store.budget.totalCents;
    final int cap = monthly * months;
    final bool hasBudget = monthly > 0;
    final bool over = hasBudget && s.consumptionCents > cap;
    final int left = cap - s.consumptionCents;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  months == 12 ? '年度消费' : '年度消费（已过 $months 个月）',
                  style: TextStyle(fontSize: 13, color: palette.textPrimary),
                ),
              ),
              Text(
                L.money(s.consumptionCents),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            hasBudget ? '${L.plain(s.consumptionCents)} / ${L.plain(cap)}' : '月均 ${L.money(avg)} · 按已过 $months 个月算',
            key: const ValueKey<String>('ledger_span_budget_used'),
            style: TextStyle(fontSize: 12, color: over ? palette.danger : palette.textSecondary),
          ),
          if (hasBudget) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (s.consumptionCents / cap).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: palette.surface,
                valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : palette.brandBlue),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              over
                  ? '超出累计上限 ${L.money(-left)} · 月均 ${L.money(avg)}，月预算 ${L.money(monthly)}'
                  : '还剩 ${L.money(left)} · 月均 ${L.money(avg)}，月预算 ${L.money(monthly)}',
              key: const ValueKey<String>('ledger_span_budget_left'),
              style: TextStyle(fontSize: 11.5, color: over ? palette.danger : palette.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              '上限按「月预算 × $months 个月」算；某个月单独超没超，切回「月」看',
              style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text('还没有设置预算，可以在「记账设置 → 预算」里加一个月度上限', style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
          ],
          ..._catBudgetRows(palette, months, DateTime(_month.year, 1, 1), DateTime(_month.year, months + 1, 1)),
        ],
      ),
    );
  }

  Widget _budgetBlock(AppPalette palette, int expense) {
    final LedgerBudget b = _store.budget;
    if (b.totalCents <= 0 && b.byCategory.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '还没有设置预算，可以在「记账设置 → 预算」里加一个月度上限',
                style: TextStyle(fontSize: 12.5, color: palette.textTertiary),
              ),
            ),
          ],
        ),
      );
    }
    final List<Widget> rows = <Widget>[];
    if (b.totalCents > 0) {
      final bool over = expense > b.totalCents;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('总预算', style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                  ),
                  Text(
                    '${L.plain(expense)} / ${L.plain(b.totalCents)}',
                    style: TextStyle(fontSize: 12.5, color: over ? palette.danger : palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (expense / b.totalCents).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: palette.surface,
                  valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : palette.brandBlue),
                ),
              ),
              const SizedBox(height: 4),
              Text('按真实消费算，不含人情往来与退款原单', style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
            ],
          ),
        ),
      );
    }
    final DateTime from = L.monthStart(_month);
    final DateTime to = L.monthEnd(_month).add(const Duration(milliseconds: 1));
    final Map<String, int> actual = _store.categoryTotals(EntryType.expense, from, to);
    for (final MapEntry<String, int> e in b.byCategory.entries) {
      final LedgerCategory? c = _store.categoryById(e.key);
      final int used = actual[e.key] ?? 0;
      final bool over = used > e.value;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(c?.name ?? '分类', style: TextStyle(fontSize: 12.5, color: palette.textPrimary)),
                  ),
                  Text(
                    '${L.plain(used)} / ${L.plain(e.value)}',
                    style: TextStyle(fontSize: 11.5, color: over ? palette.danger : palette.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (used / e.value).clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: palette.surface,
                  valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : Color(c?.color ?? 0xFF25A26B)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
    );
  }
}
