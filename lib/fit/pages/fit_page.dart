import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/fit_store.dart';
import '../engine/fit_engine.dart';
import '../models/fit_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 常用动作的英文名：只影响显示与提示，写进记录仍是中文原名
String _presetEn(String zh) => switch (zh) {
  '深蹲' => 'Squat',
  '卧推' => 'Bench press',
  '硬拉' => 'Deadlift',
  '引体' => 'Pull-up',
  '跑步' => 'Running',
  '拉伸' => 'Stretching',
  _ => zh,
};

String _workoutName(String name) => _en ? _presetEn(name) : name;

/// 保存前把英文预设名换回中文原名，避免同一种训练在库里分成中英两条
String _presetZh(String name) {
  for (final String zh in <String>['深蹲', '卧推', '硬拉', '引体', '跑步', '拉伸']) {
    if (_presetEn(zh).toLowerCase() == name.toLowerCase()) return zh;
  }
  return name;
}

/// 英文复数：1 set / 5 sets
String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

/// 体重与训练记录：两段视图（体重 / 训练），各自加记录、看趋势
class FitPage extends StatefulWidget {
  const FitPage({
    super.key,
    this.initialRecordId = '',
    this.initialWeight = true,
  });

  /// 全局搜索直达某一条称重 / 训练记录
  final String initialRecordId;
  final bool initialWeight;

  @override
  State<FitPage> createState() => _FitPageState();
}

class _FitPageState extends State<FitPage> {
  final FitStore _store = FitStore.instance;
  bool _weightTab = true;

  @override
  void initState() {
    super.initState();
    _weightTab = widget.initialWeight;
    if (widget.initialRecordId.isNotEmpty) {
      unawaited(_openInitialRecord());
    } else if (!_store.loaded) {
      unawaited(_store.load());
    }
  }

  Future<void> _openInitialRecord() async {
    if (!_store.loaded) await _store.load();
    if (!mounted) return;
    if (widget.initialWeight) {
      final WeightRecord? record = _store.weights
          .where((WeightRecord e) => e.id == widget.initialRecordId)
          .firstOrNull;
      if (record == null) return;
      setState(() => _weightTab = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showWeightRecord(record);
      });
      return;
    }
    final WorkoutRecord? record = _store.workouts
        .where((WorkoutRecord e) => e.id == widget.initialRecordId)
        .firstOrNull;
    if (record == null) return;
    setState(() => _weightTab = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showWorkoutRecord(record);
    });
  }

  String _dayText(DateTime day) => _en
      ? FitEngine.fullDayLabel(day)
      : '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  void _showWeightRecord(WeightRecord record) {
    showAppSheet<void>(
      context,
      title: _s('称重记录', 'Weight entry'),
      children: <Widget>[
        SheetRow(
          title: FitEngine.kgText(record.tenthKg),
          subtitle: _dayText(record.day),
          showChevron: false,
        ),
        if (record.note.trim().isNotEmpty)
          SheetRow(
            title: _s('备注', 'Note'),
            subtitle: record.note.trim(),
            showChevron: false,
          ),
      ],
    );
  }

  void _showWorkoutRecord(WorkoutRecord record) {
    final String weight = record.weightTenthKg > 0
        ? FitEngine.kgText(record.weightTenthKg)
        : _s('自重', 'Bodyweight');
    showAppSheet<void>(
      context,
      title: _s('训练记录', 'Workout entry'),
      children: <Widget>[
        SheetRow(
          title: _workoutName(record.name),
          subtitle: _dayText(record.day),
          showChevron: false,
        ),
        SheetRow(
          title: _en
              ? '${_count(record.sets, 'set', 'sets')} × ${_count(record.reps, 'rep', 'reps')}'
              : '${record.sets} 组 × ${record.reps} 次',
          subtitle: record.weightTenthKg > 0
              ? _s('单组 $weight', '$weight per set')
              : _s('自重', 'Bodyweight'),
          showChevron: false,
        ),
        if (record.minutes > 0)
          SheetRow(
            title: _s('用时', 'Duration'),
            subtitle: _s('${record.minutes} 分钟', '${record.minutes} min'),
            showChevron: false,
          ),
        if (record.note.trim().isNotEmpty)
          SheetRow(
            title: _s('备注', 'Note'),
            subtitle: record.note.trim(),
            showChevron: false,
          ),
      ],
    );
  }

  void _toast(String text) {
    AppToast.show(context,
      SnackBar(
        content: Text(text),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  Future<void> _addWeight() async {
    final WeightRecord? draft = await showModalBottomSheet<WeightRecord>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _WeightSheet(),
    );
    if (draft == null || !mounted) return;
    await _store.addWeight(
      day: draft.day,
      tenthKg: draft.tenthKg,
      note: draft.note,
    );
    if (mounted) _toast(_s('已记下 ${FitEngine.kgText(draft.tenthKg)} kg', 'Saved ${FitEngine.kgText(draft.tenthKg)} kg'));
  }

  Future<void> _addWorkout() async {
    final WorkoutRecord? draft = await showModalBottomSheet<WorkoutRecord>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _WorkoutSheet(),
    );
    if (draft == null || !mounted) return;
    await _store.addWorkout(
      day: draft.day,
      name: draft.name,
      sets: draft.sets,
      reps: draft.reps,
      weightTenthKg: draft.weightTenthKg,
      minutes: draft.minutes,
      note: draft.note,
    );
    if (mounted) _toast(_s('已记下「${_workoutName(draft.name)}」', 'Saved “${_workoutName(draft.name)}”'));
  }

  Future<void> _confirmDelete({
    required String title,
    required String body,
    required Future<void> Function() run,
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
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
    if (ok == true) await run();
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
              title: _s('体重与训练', 'Fitness'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('fit_add'),
                  onPressed: _weightTab ? _addWeight : _addWorkout,
                  tooltip: _weightTab ? _s('记体重', 'Log weight') : _s('记训练', 'Log workout'),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  ModuleChip(
                    key: const ValueKey<String>('fit_tab_weight'),
                    label: _s('体重', 'Weight'),
                    selected: _weightTab,
                    onTap: () => setState(() => _weightTab = true),
                  ),
                  const SizedBox(width: 8),
                  ModuleChip(
                    key: const ValueKey<String>('fit_tab_workout'),
                    label: _s('训练', 'Workout'),
                    selected: !_weightTab,
                    onTap: () => setState(() => _weightTab = false),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) =>
                    _weightTab ? _weightView(palette) : _workoutView(palette),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weightView(AppPalette palette) {
    final List<WeightRecord> byDay = FitEngine.byDayDesc(_store.weights);
    final int current = byDay.isEmpty ? 0 : byDay.first.tenthKg;
    final int previous = byDay.length < 2 ? 0 : byDay[1].tenthKg;
    final int weekAgo = FitEngine.averageOf(byDay.skip(0).toList(), 8);
    final List<(DateTime, int)> series = FitEngine.series(
      _store.weights,
      DateTime.now(),
      30,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        ModuleCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _s('当前体重', 'Current weight'),
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    byDay.isEmpty ? '—' : FitEngine.kgText(current),
                    key: const ValueKey<String>('fit_weight_current'),
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: byDay.isEmpty
                          ? palette.textTertiary
                          : palette.textPrimary,
                    ),
                  ),
                  // 没有数就不挂单位：空态写「— kg」，那个 kg 是给不存在的数字配的，
                  // 读起来像半个读数。有数了才把单位接上去。
                  if (byDay.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'kg',
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (byDay.length >= 2)
                    Text(
                      _en
                          ? '${FitEngine.deltaText(previous, current)} vs last'
                          : '较上次 ${FitEngine.deltaText(previous, current)}',
                      key: const ValueKey<String>('fit_weight_delta'),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (series.length >= 2)
                SizedBox(
                  height: 72,
                  child: CustomPaint(
                    key: const ValueKey<String>('fit_weight_chart'),
                    size: Size.infinite,
                    painter: _WeightSpark(
                      points: series.map(((DateTime, int) e) => e.$2).toList(),
                      line: palette.brandBlue,
                      grid: palette.cardStroke,
                    ),
                  ),
                )
              else
                Text(
                  _s('再记一次就能看到趋势线（近 30 天）', 'One more entry draws the trend line (last 30 days)'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    _en
                        ? (byDay.isEmpty
                              ? 'Average of last 8 —'
                              : 'Average of last 8 ${FitEngine.kgText(weekAgo)} kg')
                        : (byDay.isEmpty
                              ? '最近 8 次平均 —'
                              : '最近 8 次平均 ${FitEngine.kgText(weekAgo)} kg'),
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                  const Spacer(),
                  if (_store.settings.goalTenthKg > 0)
                    Text(
                      _s('目标 ${FitEngine.kgText(_store.settings.goalTenthKg)} kg', 'Goal ${FitEngine.kgText(_store.settings.goalTenthKg)} kg'),
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textTertiary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(
            _s('称重记录', 'Weight log'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
        if (byDay.isEmpty)
          ModuleEmpty(
            icon: Icons.monitor_weight_outlined,
            title: _s('还没记过体重', 'No weight entries yet'),
            hint: _s('记一条，趋势线就开始画', 'Log one entry and the trend line starts'),
            action: ModuleActionButton(
              key: const ValueKey<String>('fit_empty_add_weight'),
              label: _s('记第一条体重', 'Log the first weight'),
              onTap: _addWeight,
            ),
          )
        else
          ModuleCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: <Widget>[
                for (int i = 0; i < byDay.length; i++) ...<Widget>[
                  if (i > 0) SheetGap(),
                  _WeightRow(
                    record: byDay[i],
                    previous: i + 1 < byDay.length ? byDay[i + 1].tenthKg : 0,
                    onTap: () => _confirmDelete(
                      title: _s('删掉这条称重', 'Delete this weight entry'),
                      body: _en
                          ? '${FitEngine.dayLabel(byDay[i].day)}, '
                                '${FitEngine.kgText(byDay[i].tenthKg)} kg. The trend is recalculated after deleting.'
                          : '${byDay[i].day.month} 月 ${byDay[i].day.day} 日 '
                                '${FitEngine.kgText(byDay[i].tenthKg)} kg，删除后趋势重新计算。',
                      run: () => _store.deleteWeight(byDay[i].id),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _workoutView(AppPalette palette) {
    final DateTime now = DateTime.now();
    final List<WorkoutRecord> week = FitEngine.workoutsOfWeek(
      _store.workouts,
      now,
    );
    final List<(DateTime, List<WorkoutRecord>)> groups = FitEngine.groupByDay(
      _store.workouts.take(40).toList(),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        ModuleCard(
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  _Stat(
                    label: _s('本周', 'This week'),
                    value: _en
                        ? _count(week.length, 'session', 'sessions')
                        : '${week.length} 次',
                  ),
                  _Stat(
                    label: _s('总组数', 'Sets'),
                    value: _en
                        ? _count(FitEngine.totalSets(week), 'set', 'sets')
                        : '${FitEngine.totalSets(week)} 组',
                  ),
                  _Stat(
                    label: _s('总容量', 'Volume'),
                    value:
                        '${FitEngine.kgText(FitEngine.totalVolumeTenthKg(week))} kg',
                  ),
                  _Stat(
                    label: _s('时长', 'Duration'),
                    value: _s('${FitEngine.totalMinutes(week)} 分', '${FitEngine.totalMinutes(week)} min'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(
            _s('训练记录', 'Workout log'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
        if (groups.isEmpty)
          ModuleEmpty(
            icon: Icons.fitness_center_rounded,
            title: _s('还没记过训练', 'No workouts yet'),
            hint: _s('记一组，当天的训练会归到日期下', 'Log a set and it is grouped under its date'),
            action: ModuleActionButton(
              key: const ValueKey<String>('fit_empty_add_workout'),
              label: _s('记第一组训练', 'Log the first set'),
              onTap: _addWorkout,
            ),
          )
        else
          for (final (DateTime day, List<WorkoutRecord> items) in groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                    child: Text(
                      FitEngine.dayHeadLabel(day),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  ModuleCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < items.length; i++) ...<Widget>[
                          if (i > 0) SheetGap(),
                          _WorkoutRow(
                            record: items[i],
                            onTap: () => _confirmDelete(
                              title: _s('删掉这条训练', 'Delete this workout entry'),
                              body: _en
                                  ? '${_workoutName(items[i].name)}. This week\'s stats are recalculated after deleting.'
                                  : '${items[i].name}，删除后本周统计会重算。',
                              run: () => _store.deleteWorkout(items[i].id),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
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

class _WeightRow extends StatelessWidget {
  const _WeightRow({
    required this.record,
    required this.previous,
    required this.onTap,
  });

  final WeightRecord record;
  final int previous;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      key: ValueKey<String>('fit_weight_row_${record.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: <Widget>[
            Text(
              FitEngine.dayLabel(record.day),
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${FitEngine.kgText(record.tenthKg)} kg',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (previous > 0)
              Text(
                FitEngine.deltaText(previous, record.tenthKg),
                style: TextStyle(fontSize: 12, color: palette.textTertiary),
              ),
            const SizedBox(width: 8),
            Icon(Icons.close, size: 15, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.record, required this.onTap});

  final WorkoutRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<String> parts = <String>[
      if (record.sets > 0 && record.reps > 0)
        _en
            ? '${_count(record.sets, 'set', 'sets')} × ${_count(record.reps, 'rep', 'reps')}'
            : '${record.sets} 组 × ${record.reps} 次',
      if (record.weightTenthKg > 0)
        '${FitEngine.kgText(record.weightTenthKg)} kg',
      if (record.minutes > 0) _s('${record.minutes} 分钟', '${record.minutes} min'),
      if (record.note.isNotEmpty) record.note,
    ];
    return InkWell(
      key: ValueKey<String>('fit_workout_row_${record.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _workoutName(record.name),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (parts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        parts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (record.volumeTenthKg > 0)
              Text(
                '${FitEngine.kgText(record.volumeTenthKg)} kg',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            const SizedBox(width: 8),
            Icon(Icons.close, size: 15, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _WeightSheet extends StatefulWidget {
  const _WeightSheet();

  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  DateTime _day = FitEngine.dateOnly(DateTime.now());
  final TextEditingController _kg = TextEditingController();
  final TextEditingController _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _kg.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: _s('称重日期', 'Pick a weigh-in date'),
    );
    if (picked != null) setState(() => _day = FitEngine.dateOnly(picked));
  }

  void _save() {
    final double? kg = double.tryParse(_kg.text.trim());
    if (kg == null || kg <= 10 || kg > 300) {
      setState(() => _error = _s('体重填 10–300 之间的数', 'Enter a weight between 10 and 300'));
      return;
    }
    Navigator.of(context).pop(
      WeightRecord(
        id: 'draft',
        day: _day,
        tenthKg: (kg * 10).round(),
        note: _note.text.trim(),
      ),
    );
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
                    _s('记一次体重', 'Log a weigh-in'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ),
              SheetGap(),
              SheetRow(
                key: const ValueKey<String>('fit_weight_date'),
                title: _s('日期', 'Date'),
                subtitle: FitEngine.fullDayLabel(_day),
                onTap: _pickDate,
              ),
              SheetSection(_s('体重（公斤，可带一位小数）', 'Weight (kg, one decimal allowed)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('fit_weight_input'),
                  controller: _kg,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _s('例如 60.5', 'e.g. 60.5'),
                    suffixText: 'kg',
                  ),
                ),
              ),
              SheetSection(_s('备注（可选）', 'Note (optional)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('fit_weight_note'),
                  controller: _note,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _s('例如 早起空腹', 'e.g. morning, empty stomach'),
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
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_s('取消', 'Cancel')),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey<String>('fit_weight_save'),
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

class _WorkoutSheet extends StatefulWidget {
  const _WorkoutSheet();

  @override
  State<_WorkoutSheet> createState() => _WorkoutSheetState();
}

class _WorkoutSheetState extends State<_WorkoutSheet> {
  static const List<String> _presets = <String>[
    '深蹲',
    '卧推',
    '硬拉',
    '引体',
    '跑步',
    '拉伸',
  ];

  DateTime _day = FitEngine.dateOnly(DateTime.now());
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _sets = TextEditingController();
  final TextEditingController _reps = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _minutes = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _sets.dispose();
    _reps.dispose();
    _weight.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: _s('训练日期', 'Pick a workout date'),
    );
    if (picked != null) setState(() => _day = FitEngine.dateOnly(picked));
  }

  void _save() {
    final String name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = _s('先填动作名，或者点一个常用动作', 'Enter a name or pick a common movement'));
      return;
    }
    final int sets = int.tryParse(_sets.text.trim()) ?? 0;
    final int reps = int.tryParse(_reps.text.trim()) ?? 0;
    final double? weight = double.tryParse(_weight.text.trim());
    final int minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    if (sets < 0 || sets > 50 || reps < 0 || reps > 500) {
      setState(() => _error = _s('组数 0–50、次数 0–500', 'Sets 0–50, reps 0–500'));
      return;
    }
    if (weight != null && (weight < 0 || weight > 1000)) {
      setState(() => _error = _s('重量填 0–1000 公斤', 'Enter a weight between 0 and 1000 kg'));
      return;
    }
    if (minutes < 0 || minutes > 600) {
      setState(() => _error = _s('时长 0–600 分钟', 'Duration 0–600 minutes'));
      return;
    }
    if (sets == 0 && minutes == 0) {
      setState(() => _error = _s('至少填组数或时长，不然这条记录没有意义', 'Fill in sets or duration, otherwise the entry records nothing'));
      return;
    }
    Navigator.of(context).pop(
      WorkoutRecord(
        id: 'draft',
        day: _day,
        name: _presetZh(name),
        sets: sets,
        reps: reps,
        weightTenthKg: ((weight ?? 0) * 10).round(),
        minutes: minutes,
      ),
    );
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
                    _s('记一条训练', 'Log a workout'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ),
              SheetGap(),
              SheetRow(
                key: const ValueKey<String>('fit_workout_date'),
                title: _s('日期', 'Date'),
                subtitle: FitEngine.fullDayLabel(_day),
                onTap: _pickDate,
              ),
              SheetSection(_s('常用动作（点了会填进动作名）', 'Common movements (tap to fill the name)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String p in _presets)
                      ModuleChip(
                        key: ValueKey<String>('fit_preset_$p'),
                        label: _workoutName(p),
                        selected: _nameCtrl.text.trim() == _workoutName(p),
                        onTap: () => setState(() {
                          _nameCtrl.text = _workoutName(p);
                          _error = null;
                        }),
                      ),
                  ],
                ),
              ),
              SheetSection(_s('动作名', 'Movement')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('fit_workout_name'),
                  controller: _nameCtrl,
                  onChanged: (String v) => setState(() => _error = null),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _s('例如 深蹲 / 卧推 / 跑步', 'e.g. Squat / Bench press / Running'),
                  ),
                ),
              ),
              SheetSection(_s('组数 · 次数（自重动作可只填次数）', 'Sets · reps (bodyweight moves may fill reps only)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('fit_workout_sets'),
                        controller: _sets,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('组数', 'Sets'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('fit_workout_reps'),
                        controller: _reps,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('每组次数', 'Reps per set'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SheetSection(_s('重量 / 时长（跑步这类只填时长）', 'Weight / duration (running only needs duration)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('fit_workout_weight'),
                        controller: _weight,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('重量 kg', 'Weight kg'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('fit_workout_minutes'),
                        controller: _minutes,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _s('时长 分', 'Duration min'),
                        ),
                      ),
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
                      key: const ValueKey<String>('fit_workout_save'),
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

/// 体重趋势的极简折线：只画折线与端点，不做坐标轴（30 天窗口里轴字比线还挤）
class _WeightSpark extends CustomPainter {
  _WeightSpark({required this.points, required this.line, required this.grid});

  final List<int> points;
  final Color line;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final Paint gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      gridPaint,
    );
    int min = points.first;
    int max = points.first;
    for (final int p in points) {
      if (p < min) min = p;
      if (p > max) max = p;
    }
    final int span = math.max(1, max - min);
    final double stepX = size.width / (points.length - 1);
    final double padY = 6;
    final double usable = size.height - padY * 2;
    final List<Offset> dots = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final double x = i * stepX;
      final double y = padY + usable * (1 - (points[i] - min) / span);
      dots.add(Offset(x, y));
    }
    final Paint linePaint = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final Path path = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (int i = 1; i < dots.length; i++) {
      path.lineTo(dots[i].dx, dots[i].dy);
    }
    canvas.drawPath(path, linePaint);
    final Paint dotPaint = Paint()..color = line;
    for (final Offset d in dots) {
      canvas.drawCircle(d, 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_WeightSpark old) =>
      old.points != points || old.line != line;
}
