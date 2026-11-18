import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/fit_store.dart';
import '../engine/fit_engine.dart';
import '../models/fit_models.dart';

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

  String _dayText(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  void _showWeightRecord(WeightRecord record) {
    showAppSheet<void>(
      context,
      title: '称重记录',
      children: <Widget>[
        SheetRow(
          title: FitEngine.kgText(record.tenthKg),
          subtitle: _dayText(record.day),
          showChevron: false,
        ),
        if (record.note.trim().isNotEmpty)
          SheetRow(
            title: '备注',
            subtitle: record.note.trim(),
            showChevron: false,
          ),
      ],
    );
  }

  void _showWorkoutRecord(WorkoutRecord record) {
    final String weight = record.weightTenthKg > 0
        ? FitEngine.kgText(record.weightTenthKg)
        : '自重';
    showAppSheet<void>(
      context,
      title: '训练记录',
      children: <Widget>[
        SheetRow(
          title: record.name,
          subtitle: _dayText(record.day),
          showChevron: false,
        ),
        SheetRow(
          title: '${record.sets} 组 × ${record.reps} 次',
          subtitle: record.weightTenthKg > 0 ? '单组 $weight' : '自重',
          showChevron: false,
        ),
        if (record.minutes > 0)
          SheetRow(
            title: '用时',
            subtitle: '${record.minutes} 分钟',
            showChevron: false,
          ),
        if (record.note.trim().isNotEmpty)
          SheetRow(
            title: '备注',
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
    if (mounted) _toast('已记下 ${FitEngine.kgText(draft.tenthKg)} kg');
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
    if (mounted) _toast('已记下「${draft.name}」');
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
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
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
              title: '体重与训练',
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('fit_add'),
                  onPressed: _weightTab ? _addWeight : _addWorkout,
                  tooltip: _weightTab ? '记体重' : '记训练',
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
                    label: '体重',
                    selected: _weightTab,
                    onTap: () => setState(() => _weightTab = true),
                  ),
                  const SizedBox(width: 8),
                  ModuleChip(
                    key: const ValueKey<String>('fit_tab_workout'),
                    label: '训练',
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
                '当前体重',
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
                      '较上次 ${FitEngine.deltaText(previous, current)}',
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
                  '再记一次就能看到趋势线（近 30 天）',
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    byDay.isEmpty
                        ? '最近 8 次平均 —'
                        : '最近 8 次平均 ${FitEngine.kgText(weekAgo)} kg',
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                  const Spacer(),
                  if (_store.settings.goalTenthKg > 0)
                    Text(
                      '目标 ${FitEngine.kgText(_store.settings.goalTenthKg)} kg',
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
            '称重记录',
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
            title: '还没记过体重',
            hint: '记一条，趋势线就开始画',
            action: ModuleActionButton(
              key: const ValueKey<String>('fit_empty_add_weight'),
              label: '记第一条体重',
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
                      title: '删掉这条称重',
                      body:
                          '${byDay[i].day.month} 月 ${byDay[i].day.day} 日 '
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
                  _Stat(label: '本周', value: '${week.length} 次'),
                  _Stat(label: '总组数', value: '${FitEngine.totalSets(week)} 组'),
                  _Stat(
                    label: '总容量',
                    value:
                        '${FitEngine.kgText(FitEngine.totalVolumeTenthKg(week))} kg',
                  ),
                  _Stat(
                    label: '时长',
                    value: '${FitEngine.totalMinutes(week)} 分',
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
            '训练记录',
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
            title: '还没记过训练',
            hint: '记一组，当天的训练会归到日期下',
            action: ModuleActionButton(
              key: const ValueKey<String>('fit_empty_add_workout'),
              label: '记第一组训练',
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
                      '${day.month} 月 ${day.day} 日 ${FitEngine.weekdayLabel(day)}',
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
                              title: '删掉这条训练',
                              body: '${items[i].name}，删除后本周统计会重算。',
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
              '${record.day.month} 月 ${record.day.day} 日',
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
        '${record.sets} 组 × ${record.reps} 次',
      if (record.weightTenthKg > 0)
        '${FitEngine.kgText(record.weightTenthKg)} kg',
      if (record.minutes > 0) '${record.minutes} 分钟',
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
                    record.name,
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
      helpText: '称重日期',
    );
    if (picked != null) setState(() => _day = FitEngine.dateOnly(picked));
  }

  void _save() {
    final double? kg = double.tryParse(_kg.text.trim());
    if (kg == null || kg <= 10 || kg > 300) {
      setState(() => _error = '体重填 10–300 之间的数');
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
                    '记一次体重',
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
                title: '日期',
                subtitle: '${_day.year} 年 ${_day.month} 月 ${_day.day} 日',
                onTap: _pickDate,
              ),
              const SheetSection('体重（公斤，可带一位小数）'),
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
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '例如 60.5',
                    suffixText: 'kg',
                  ),
                ),
              ),
              const SheetSection('备注（可选）'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('fit_weight_note'),
                  controller: _note,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '例如 早起空腹',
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
                      child: const Text('取消'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey<String>('fit_weight_save'),
                      onPressed: _save,
                      child: const Text('保存'),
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
      helpText: '训练日期',
    );
    if (picked != null) setState(() => _day = FitEngine.dateOnly(picked));
  }

  void _save() {
    final String name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '先填动作名，或者点一个常用动作');
      return;
    }
    final int sets = int.tryParse(_sets.text.trim()) ?? 0;
    final int reps = int.tryParse(_reps.text.trim()) ?? 0;
    final double? weight = double.tryParse(_weight.text.trim());
    final int minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    if (sets < 0 || sets > 50 || reps < 0 || reps > 500) {
      setState(() => _error = '组数 0–50、次数 0–500');
      return;
    }
    if (weight != null && (weight < 0 || weight > 1000)) {
      setState(() => _error = '重量填 0–1000 公斤');
      return;
    }
    if (minutes < 0 || minutes > 600) {
      setState(() => _error = '时长 0–600 分钟');
      return;
    }
    if (sets == 0 && minutes == 0) {
      setState(() => _error = '至少填组数或时长，不然这条记录没有意义');
      return;
    }
    Navigator.of(context).pop(
      WorkoutRecord(
        id: 'draft',
        day: _day,
        name: name,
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
                    '记一条训练',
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
                title: '日期',
                subtitle: '${_day.year} 年 ${_day.month} 月 ${_day.day} 日',
                onTap: _pickDate,
              ),
              const SheetSection('常用动作（点了会填进动作名）'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String p in _presets)
                      ModuleChip(
                        key: ValueKey<String>('fit_preset_$p'),
                        label: p,
                        selected: _nameCtrl.text.trim() == p,
                        onTap: () => setState(() {
                          _nameCtrl.text = p;
                          _error = null;
                        }),
                      ),
                  ],
                ),
              ),
              const SheetSection('动作名'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  key: const ValueKey<String>('fit_workout_name'),
                  controller: _nameCtrl,
                  onChanged: (String v) => setState(() => _error = null),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '例如 深蹲 / 卧推 / 跑步',
                  ),
                ),
              ),
              const SheetSection('组数 · 次数（自重动作可只填次数）'),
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
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: '组数',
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
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: '每组次数',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SheetSection('重量 / 时长（跑步这类只填时长）'),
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
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: '重量 kg',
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
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: '时长 分',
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
                      child: const Text('取消'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey<String>('fit_workout_save'),
                      onPressed: _save,
                      child: const Text('保存'),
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
