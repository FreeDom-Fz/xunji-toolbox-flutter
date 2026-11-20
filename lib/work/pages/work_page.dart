import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../i18n/tr.dart';
import '../../ledger/data/ledger_store.dart';
import '../../ledger/models/ledger_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/work_store.dart';
import '../engine/work_engine.dart';
import '../models/work_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 界面文案：英文态给英文，中文态给原串
String _s(String zh, String en) => _en ? en : zh;

/// 工时与工资：按月记班次、算工时与工资，可一键记成一笔收入
class WorkPage extends StatefulWidget {
  const WorkPage({super.key, this.initialShiftId = ''});

  /// 全局搜索直达：进页面后切到该班次所在月份并打开编辑面板
  final String initialShiftId;

  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  final WorkStore _store = WorkStore.instance;
  DateTime _month = WorkEngine.monthOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    if (widget.initialShiftId.isNotEmpty) {
      unawaited(_openInitialShift());
    } else if (!_store.loaded) {
      unawaited(_store.load());
    }
  }

  Future<void> _openInitialShift() async {
    if (!_store.loaded) await _store.load();
    if (!mounted) return;
    final WorkShift? shift = _store.shifts
        .where((WorkShift e) => e.id == widget.initialShiftId)
        .firstOrNull;
    if (shift == null) return;
    setState(() => _month = WorkEngine.monthOnly(shift.day));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openShiftEditor(shift);
    });
  }

  void _toast(String text) {
    AppToast.show(context,
      SnackBar(
        content: Text(text),
        duration: const Duration(milliseconds: 1800),
      ),
    );
  }

  String get _monthTag =>
      'work:${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  /// 这月工资是否已经记到账本（按 tag 去重，重复点不会写两笔）
  bool get _alreadyRecorded {
    final LedgerStore ledger = LedgerStore.instance;
    if (!ledger.loaded) return false;
    for (final LedgerEntry e in ledger.entries) {
      if (e.type != EntryType.income) continue;
      if (e.tags.contains(_monthTag)) return true;
    }
    return false;
  }

  Future<void> _toLedger(WorkMonthSummary summary) async {
    final LedgerStore ledger = LedgerStore.instance;
    if (!ledger.loaded) await ledger.load();
    if (!mounted) return;
    if (_alreadyRecorded) {
      _toast(_en
          ? 'Pay for ${WorkEngine.monthLabel(_month)} is already in the ledger'
          : '${WorkEngine.monthLabel(_month)}的工资已经记过账了');
      return;
    }
    final List<LedgerAccount> accounts = ledger.accounts;
    if (accounts.isEmpty) {
      _toast(_s('账本里还没有账户，先去记账里加一个', 'No accounts in the ledger yet; add one in Ledger first'));
      return;
    }

    final int payDay = _store.settings.payDay.clamp(
      1,
      WorkEngine.daysInMonth(_month),
    );
    final DateTime paydayDate = DateTime(_month.year, _month.month, payDay);
    final DateTime today = DateTime.now();

    // 默认：优先「银行卡」，没有就用第一个账户；日期默认发薪日
    String accountId = accounts.first.id;
    for (final LedgerAccount a in accounts) {
      if (a.id == 'acc_bank') accountId = a.id;
    }
    DateTime date = paydayDate;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          final AppPalette palette = paletteOf(ctx);
          return AlertDialog(
            title: Text(_s('记到账本', 'Add to Ledger')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _en
                        ? 'Record ${L.money(summary.payCents)} for this month as one income entry, '
                              'category Salary, so it counts with other income in the ledger.'
                        : '把这月工资 ${L.money(summary.payCents)} 记成一笔收入，'
                              '分类「工资」，之后在记账里能和别的收入一起统计。',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _s('记到哪个账户', 'Account'),
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: accounts
                        .map(
                          (LedgerAccount a) => ModuleChip(
                            key: ValueKey<String>('work_ledger_acc_${a.id}'),
                            label: trText(a.name),
                            selected: a.id == accountId,
                            onTap: () => setLocal(() => accountId = a.id),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _s('记在哪一天', 'Date'),
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ModuleChip(
                        key: const ValueKey<String>('work_ledger_date_payday'),
                        label: _en ? 'Payday · $payDay' : '发薪日 $payDay 号',
                        selected: _sameDay(date, paydayDate),
                        onTap: () => setLocal(() => date = paydayDate),
                      ),
                      ModuleChip(
                        key: const ValueKey<String>('work_ledger_date_today'),
                        label: _en
                            ? 'Today · ${WorkEngine.dayLabel(today)}'
                            : '今天 ${today.month} 月 ${today.day} 日',
                        selected: _sameDay(date, today),
                        onTap: () => setLocal(() => date = today),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(_s('取消', 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(_s('记一笔', 'Add entry')),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;

    await ledger.addEntry(
      type: EntryType.income,
      amountCents: summary.payCents,
      accountId: accountId,
      categoryId: 'cat_salary',
      time: DateTime(date.year, date.month, date.day),
      note: _en
          ? '${WorkEngine.monthLabel(_month)} pay · ${summary.shiftCount} shifts · '
                '${WorkEngine.durationText(summary.workMinutes)}'
          : '${WorkEngine.monthLabel(_month)}工时工资 · ${summary.shiftCount} 个班 · '
                '${WorkEngine.durationText(summary.workMinutes)}',
      tags: <String>['工时工资', _monthTag],
    );
    if (mounted) {
      // 账本不是本页监听的 store，写完主动重建一次，按钮才会变「已记到账本」
      setState(() {});
      _toast(
        _en
            ? 'Added to the ledger: ${WorkEngine.monthLabel(_month)} '
                  '${L.money(summary.payCents)}'
            : '已记到账本：${WorkEngine.monthLabel(_month)} ${L.money(summary.payCents)}',
      );
    }
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _openShiftEditor([WorkShift? shift]) async {
    final WorkShift? saved = await showModalBottomSheet<WorkShift>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) =>
          _ShiftSheet(store: _store, initial: shift, initialDay: _month),
    );
    if (saved == null || !mounted) return;
    final bool isNew = shift == null;
    if (isNew) {
      await _store.addShift(
        day: saved.day,
        normalMinutes: saved.normalMinutes,
        overtimeMinutes: saved.overtimeMinutes,
        normalHourlyCents: saved.normalHourlyCents,
        overtimeHourlyCents: saved.overtimeHourlyCents,
        note: saved.note,
      );
      _toast(_en
          ? 'Shift logged for ${WorkEngine.dayLabel(saved.day)}'
          : '已记下 ${saved.day.month} 月 ${saved.day.day} 日这个班');
    } else {
      await _store.updateShift(saved);
      _toast(_s('已更新这个班', 'Shift updated'));
    }
    if (mounted) setState(() => _month = WorkEngine.monthOnly(saved.day));
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<WorkSettings>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SettingsSheet(initial: _store.settings),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _s('工时与工资', 'Timesheet'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('work_settings'),
                  onPressed: _openSettings,
                  tooltip: _s('设置', 'Settings'),
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: palette.textSecondary,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  key: const ValueKey<String>('work_add'),
                  onPressed: () => _openShiftEditor(),
                  tooltip: _s('记一个班', 'Log a shift'),
                  icon: Icon(
                    Icons.add_rounded,
                    size: 24,
                    color: palette.brandBlueDark,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) {
                  final WorkMonthSummary summary = _store.summaryOf(_month);
                  final List<WorkDayGroup> groups = WorkEngine.groupByDay(
                    _store.shiftsOfMonth(_month),
                  );
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: <Widget>[
                      _MonthBar(
                        month: _month,
                        onPrev: () => setState(
                          () => _month = WorkEngine.shiftMonth(_month, -1),
                        ),
                        onNext: () => setState(
                          () => _month = WorkEngine.shiftMonth(_month, 1),
                        ),
                        onToday: () => setState(
                          () => _month = WorkEngine.monthOnly(DateTime.now()),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _SummaryCard(
                        summary: summary,
                        recorded: _alreadyRecorded,
                        onToLedger: () => _toLedger(summary),
                      ),
                      const SizedBox(height: 12),
                      if (groups.isEmpty)
                        ModuleEmpty(
                          icon: Icons.work_outline_rounded,
                          title: _s('这个月还没记班次', 'No shifts this month'),
                          hint: _s('记一个班，时薪和加班会按工时算出', 'Log a shift and the pay follows the hours'),
                          action: ModuleActionButton(
                            key: const ValueKey<String>('work_empty_add_shift'),
                            label: _s('记一个班', 'Log a shift'),
                            onTap: () => _openShiftEditor(),
                          ),
                        )
                      else
                        ...groups.map(
                          (WorkDayGroup g) => _DayGroupTile(
                            group: g,
                            onTapShift: _openShiftEditor,
                          ),
                        ),
                      if (groups.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            _en
                                ? '${groups.length} day${groups.length == 1 ? '' : 's'} · '
                                      '${summary.shiftCount} shift${summary.shiftCount == 1 ? '' : 's'}'
                                : '共 ${groups.length} 天 · ${summary.shiftCount} 个班',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Row(
      children: <Widget>[
        IconButton(
          key: const ValueKey<String>('work_prev'),
          onPressed: onPrev,
          tooltip: _s('上一月', 'Previous month'),
          icon: Icon(Icons.chevron_left, color: palette.textSecondary),
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
        ),
        GestureDetector(
          key: const ValueKey<String>('work_month_label'),
          onLongPress: onToday,
          child: Text(
            WorkEngine.monthLabel(month),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ),
        IconButton(
          key: const ValueKey<String>('work_next'),
          onPressed: onNext,
          tooltip: _s('下一月', 'Next month'),
          icon: Icon(Icons.chevron_right, color: palette.textSecondary),
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.summary,
    required this.recorded,
    required this.onToLedger,
  });

  final WorkMonthSummary summary;
  final bool recorded;
  final VoidCallback onToLedger;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _s('本月工资', 'Pay this month'),
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            L.money(summary.payCents),
            key: const ValueKey<String>('work_pay_total'),
            style: TextStyle(
              fontSize: 28,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _Stat(
                label: _s('工时', 'Hours'),
                value: WorkEngine.durationText(summary.workMinutes),
              ),
              _Stat(
                label: _s('加班', 'Overtime'),
                value: summary.overtimeMinutes == 0
                    ? _s('无', 'None')
                    : WorkEngine.durationText(summary.overtimeMinutes),
              ),
            ],
          ),
          if (summary.payCents > 0)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey<String>('work_to_ledger'),
                onPressed: onToLedger,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(recorded ? _s('已记到账本', 'Recorded in Ledger') : _s('记到账本', 'Add to Ledger')),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 11, color: palette.textTertiary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayGroupTile extends StatelessWidget {
  const _DayGroupTile({required this.group, required this.onTapShift});

  final WorkDayGroup group;
  final ValueChanged<WorkShift> onTapShift;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
            child: Row(
              children: <Widget>[
                Text(
                  _en
                      ? '${WorkEngine.dayLabel(group.day)} · ${group.weekdayLabel}'
                      : '${group.day.month} 月 ${group.day.day} 日 ${group.weekdayLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  WorkEngine.durationText(group.minutes),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              ],
            ),
          ),
          ModuleCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: <Widget>[
                for (int i = 0; i < group.shifts.length; i++) ...<Widget>[
                  if (i > 0) SheetGap(),
                  _ShiftRow(
                    shift: group.shifts[i],
                    onTap: () => onTapShift(group.shifts[i]),
                    rowKey: 'work_shift_${group.shifts[i].id}',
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

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({
    required this.shift,
    required this.onTap,
    required this.rowKey,
  });

  final WorkShift shift;
  final VoidCallback onTap;
  final String rowKey;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool ot = shift.hasOvertime;
    return InkWell(
      key: ValueKey<String>(rowKey),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: <Widget>[
            Container(
              width: 3,
              height: 34,
              decoration: BoxDecoration(
                color: ot ? palette.danger : palette.brandBlue,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                WorkEngine.spanText(shift),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              L.money(WorkEngine.payCents(shift)),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            Icon(Icons.chevron_right, size: 16, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// 记 / 改一个班次的弹层
class _ShiftSheet extends StatefulWidget {
  const _ShiftSheet({
    required this.store,
    required this.initialDay,
    this.initial,
  });

  final WorkStore store;
  final DateTime initialDay;
  final WorkShift? initial;

  @override
  State<_ShiftSheet> createState() => _ShiftSheetState();
}

class _ShiftSheetState extends State<_ShiftSheet> {
  late DateTime _day;
  late TextEditingController _normalHours;
  late TextEditingController _overtimeHours;
  late TextEditingController _normalRate;
  late TextEditingController _overtimeRate;
  late TextEditingController _note;
  String? _error;

  @override
  void initState() {
    super.initState();
    final WorkShift? init = widget.initial;
    final DateTime now = DateTime.now();
    _day =
        init?.day ??
        DateTime(widget.initialDay.year, widget.initialDay.month, now.day);
    _normalHours = TextEditingController(
      text: _hoursText(init?.normalMinutes ?? 8 * 60),
    );
    _overtimeHours = TextEditingController(
      text: _hoursText(init?.overtimeMinutes ?? 0),
    );
    _normalRate = TextEditingController(
      text: _yuanText(
        init?.normalHourlyCents ?? widget.store.settings.normalHourlyCents,
      ),
    );
    _overtimeRate = TextEditingController(
      text: _yuanText(
        init?.overtimeHourlyCents ?? widget.store.settings.overtimeHourlyCents,
      ),
    );
    _note = TextEditingController(text: init?.note ?? '');
  }

  @override
  void dispose() {
    _normalHours.dispose();
    _overtimeHours.dispose();
    _normalRate.dispose();
    _overtimeRate.dispose();
    _note.dispose();
    super.dispose();
  }

  static String _hoursText(int minutes) {
    final String text = (minutes / 60).toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String _yuanText(int cents) {
    final int yuan = cents ~/ 100;
    final int fen = cents % 100;
    return fen == 0 ? '$yuan' : '$yuan.${fen.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: _s('这个班是哪一天', 'Which day is this shift'),
    );
    if (picked != null) {
      setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    }
  }

  void _save() {
    final double? normalHours = double.tryParse(_normalHours.text.trim());
    final double? overtimeHours = double.tryParse(_overtimeHours.text.trim());
    if (normalHours == null ||
        normalHours < 0 ||
        overtimeHours == null ||
        overtimeHours < 0) {
      setState(() => _error = _s('正常工时和加班工时都填 0 以上的小时数', 'Enter hours as numbers of 0 or more for both regular and overtime'));
      return;
    }
    if (normalHours + overtimeHours <= 0) {
      setState(() => _error = _s('正常工时和加班工时不能都是 0', 'Regular and overtime hours cannot both be 0'));
      return;
    }
    if (normalHours + overtimeHours > 24) {
      setState(() => _error = _s('一天总工时超过 24 小时，检查一下', 'Total hours exceed 24 in a day; check the numbers'));
      return;
    }
    final double? normalYuan = double.tryParse(_normalRate.text.trim());
    final double? overtimeYuan = double.tryParse(_overtimeRate.text.trim());
    if (normalYuan == null || normalYuan <= 0 || normalYuan > 5000) {
      setState(() => _error = _s('正常时薪填 0–5000 之间的数', 'Regular hourly rate must be between 0 and 5000'));
      return;
    }
    if (overtimeYuan == null || overtimeYuan < 0 || overtimeYuan > 5000) {
      setState(() => _error = _s('加班时薪填 0–5000 之间的数', 'Overtime hourly rate must be between 0 and 5000'));
      return;
    }
    final int normalMinutes = (normalHours * 60).round();
    final int overtimeMinutes = (overtimeHours * 60).round();
    if (overtimeMinutes > 0 && overtimeYuan <= 0) {
      setState(() => _error = _s('填了加班工时，加班时薪要大于 0', 'Overtime hours need an overtime rate above 0'));
      return;
    }
    final WorkShift draft = WorkShift(
      id: widget.initial?.id ?? 'draft',
      day: _day,
      normalMinutes: normalMinutes,
      overtimeMinutes: overtimeMinutes,
      normalHourlyCents: (normalYuan * 100).round(),
      overtimeHourlyCents: (overtimeYuan * 100).round(),
      note: _note.text.trim(),
    );
    Navigator.of(context).pop(draft);
  }

  Future<void> _delete() async {
    final String? id = widget.initial?.id;
    if (id == null) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(_s('删掉这个班', 'Delete this shift')),
        content: Text(_s('删掉之后这天的工资与工时都会重新算，且不能撤销。', 'Pay and hours for this day will be recalculated; this cannot be undone.')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_s('取消', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_s('删除', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.store.deleteShift(id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int normalMinutes =
        ((double.tryParse(_normalHours.text.trim()) ?? 0) * 60).round();
    final int overtimeMinutes =
        ((double.tryParse(_overtimeHours.text.trim()) ?? 0) * 60).round();
    final WorkShift draft = WorkShift(
      id: 'draft',
      day: _day,
      normalMinutes: normalMinutes,
      overtimeMinutes: overtimeMinutes,
      normalHourlyCents: ((double.tryParse(_normalRate.text.trim()) ?? 0) * 100)
          .round(),
      overtimeHourlyCents:
          ((double.tryParse(_overtimeRate.text.trim()) ?? 0) * 100).round(),
    );
    final int minutes = WorkEngine.minutesOf(draft);
    final int pay = WorkEngine.payCents(draft);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.textTertiary.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.initial == null
                            ? _s('记一个班', 'Log a shift')
                            : _s('改这个班', 'Edit this shift'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${WorkEngine.durationText(minutes)} · ${L.money(pay)}',
                      key: const ValueKey<String>('work_sheet_preview'),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SheetGap(),
              SheetRow(
                key: const ValueKey<String>('work_date'),
                title: _s('日期', 'Date'),
                subtitle: _en
                    ? '${WorkEngine.dayLabel(_day)}, ${_day.year}'
                    : '${_day.year} 年 ${_day.month} 月 ${_day.day} 日',
                onTap: _pickDate,
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('work_normal_hours'),
                        controller: _normalHours,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('正常工时', 'Regular hours'),
                          suffixText: _s('小时', 'h'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('work_overtime_hours'),
                        controller: _overtimeHours,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('加班工时', 'Overtime hours'),
                          suffixText: _s('小时', 'h'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('work_normal_rate'),
                        controller: _normalRate,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('正常时薪', 'Regular rate'),
                          suffixText: _s('元', 'CNY'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('work_overtime_rate'),
                        controller: _overtimeRate,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('加班时薪', 'Overtime rate'),
                          suffixText: _s('元', 'CNY'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('work_note'),
                  controller: _note,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _s('备注', 'Note'),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12, color: palette.danger),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: <Widget>[
                    if (widget.initial != null)
                      TextButton(
                        key: const ValueKey<String>('work_delete'),
                        onPressed: _delete,
                        style: TextButton.styleFrom(
                          foregroundColor: palette.danger,
                        ),
                        child: Text(_s('删除', 'Delete')),
                      ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_s('取消', 'Cancel')),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey<String>('work_save'),
                      onPressed: _save,
                      child: Text(_s('保存', 'Save')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 默认时薪 / 加班倍率 / 发薪日
class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.initial});

  final WorkSettings initial;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late TextEditingController _normal;
  late TextEditingController _overtime;
  late int _payDay;
  String? _error;

  @override
  void initState() {
    super.initState();
    _normal = TextEditingController(
      text: _yuan(widget.initial.normalHourlyCents),
    );
    _overtime = TextEditingController(
      text: _yuan(widget.initial.overtimeHourlyCents),
    );
    _payDay = widget.initial.payDay;
  }

  @override
  void dispose() {
    _normal.dispose();
    _overtime.dispose();
    super.dispose();
  }

  static String _yuan(int cents) {
    final int y = cents ~/ 100;
    final int f = cents % 100;
    return f == 0 ? '$y' : '$y.${f.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    final double? normal = double.tryParse(_normal.text.trim());
    final double? overtime = double.tryParse(_overtime.text.trim());
    if (normal == null || normal <= 0 || normal > 5000) {
      setState(() => _error = _s('默认正常时薪填 0–5000 之间的数', 'Default hourly rate must be between 0 and 5000'));
      return;
    }
    if (overtime == null || overtime < 0 || overtime > 5000) {
      setState(() => _error = _s('默认加班时薪填 0–5000 之间的数', 'Default overtime rate must be between 0 and 5000'));
      return;
    }
    await WorkStore.instance.updateSettings(
      WorkSettings(
        normalHourlyCents: (normal * 100).round(),
        overtimeHourlyCents: (overtime * 100).round(),
        payDay: _payDay,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.textTertiary.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _s('工时设置', 'Timesheet settings'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ),
              SheetSection(_s('默认正常时薪', 'Default hourly rate')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('work_set_normal_hourly'),
                  controller: _normal,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    isDense: true,
                    suffixText: _s('元/小时', 'CNY/h'),
                  ),
                ),
              ),
              SheetSection(_s('默认加班时薪', 'Default overtime rate')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('work_set_overtime_hourly'),
                  controller: _overtime,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    isDense: true,
                    suffixText: _s('元/小时', 'CNY/h'),
                  ),
                ),
              ),
              SheetSection(_s('发薪日', 'Payday')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final int d in <int>[1, 5, 10, 15, 20, 25, 30])
                      ModuleChip(
                        key: ValueKey<String>('work_set_payday_$d'),
                        label: _en ? 'Day $d' : '$d 号',
                        selected: _payDay == d,
                        onTap: () => setState(() => _payDay = d),
                      ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12, color: palette.danger),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: <Widget>[
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_s('取消', 'Cancel')),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey<String>('work_set_save'),
                      onPressed: _save,
                      child: Text(_s('保存', 'Save')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
