import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/focus_run_store.dart';
import '../data/focus_store.dart';
import '../engine/focus_engine.dart';
import '../models/focus_models.dart';
import '../services/focus_native.dart';

/// 学习专注：番茄计时 + 今日 / 本周统计 + 最近记录
class FocusPage extends StatefulWidget {
  const FocusPage({super.key, this.initialSessionId = ''});

  /// 全局搜索直达某一条专注记录
  final String initialSessionId;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with WidgetsBindingObserver {
  final FocusStore _store = FocusStore.instance;
  final FocusRunStore _runs = FocusRunStore.instance;

  int _plannedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _running = false;

  /// 表盘此刻是休息段（休息不计入统计，只数时间）
  bool _breaking = false;
  Timer? _ticker;
  DateTime? _startedAt;
  FocusSubject _subject = FocusSubject.code;

  /// 一次页面会话里只弹一次通知权限，别每点一次「开始」都弹
  bool _askedPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _plannedMinutes = _store.settings.defaultMinutes;
    _remainingSeconds = _plannedMinutes * 60;
    unawaited(_bootstrap());
    if (widget.initialSessionId.isNotEmpty) {
      unawaited(_openInitialSession());
    }
  }

  Future<void> _openInitialSession() async {
    if (!_store.loaded) await _store.load();
    if (!mounted) return;
    final FocusSession? session = _store.sessions
        .where((FocusSession e) => e.id == widget.initialSessionId)
        .firstOrNull;
    if (session == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showSessionRecord(session);
    });
  }

  String _dayText(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  void _showSessionRecord(FocusSession session) {
    showAppSheet<void>(
      context,
      title: '专注记录',
      children: <Widget>[
        SheetRow(
          title: focusSubjectLabel(session.subject),
          subtitle: _dayText(session.startedAt),
          showChevron: false,
        ),
        SheetRow(
          title: '时长',
          subtitle: FocusEngine.durationText(session.minutes),
          showChevron: false,
        ),
        if (session.note.trim().isNotEmpty)
          SheetRow(
            title: '备注',
            subtitle: session.note.trim(),
            showChevron: false,
          ),
      ],
    );
  }

  /// 进页面先对账：上一轮如果还在跑，按绝对截止时刻续上；已经跑完的补记一条
  Future<void> _bootstrap() async {
    if (!_store.loaded) await _store.load();
    await _runs.load();
    if (!mounted) return;
    final FocusRun? run = _runs.current;
    if (run == null) {
      setState(() {
        _plannedMinutes = _store.settings.defaultMinutes;
        _remainingSeconds = _plannedMinutes * 60;
      });
      return;
    }
    if (run.isBreak) {
      if (run.endedAt(focusNow())) {
        await _endBreak();
        return;
      }
      if (run.running) {
        setState(() {
          _breaking = true;
          _plannedMinutes = run.plannedMinutes;
          _remainingSeconds = run.remainingAt(focusNow());
        });
        _startTicker();
        return;
      }
      // 休息段不该有暂停态：坏现场直接清掉，回到「可以开始」
      await _runs.clear();
      await FocusNativeBridge.cancel();
      if (!mounted) return;
      setState(() {
        _breaking = false;
        _plannedMinutes = _store.settings.defaultMinutes;
        _remainingSeconds = _plannedMinutes * 60;
      });
      return;
    }
    _plannedMinutes = run.plannedMinutes;
    _subject = run.subject;
    _startedAt = run.startedAt;
    if (run.endedAt(focusNow())) {
      await _settleEndedRun(run);
      return;
    }
    if (run.running) {
      setState(() {
        _running = true;
        _remainingSeconds = run.remainingAt(focusNow());
      });
      _startTicker();
      return;
    }
    setState(() {
      _running = false;
      _remainingSeconds = run.remainingSeconds;
    });
  }

  /// 后台 / 锁屏期间跑完的一轮：按整轮分钟数补记，并清掉现场
  Future<void> _settleEndedRun(FocusRun run) async {
    await _store.addSession(
      startedAt: run.startedAt,
      minutes: run.plannedMinutes,
      subject: run.subject,
    );
    await _runs.clear();
    await FocusNativeBridge.cancel();
    if (!mounted) return;
    _toast(
      '上一轮在后台跑完了，已记下 ${focusSubjectLabel(run.subject)} '
      '${FocusEngine.durationText(run.plannedMinutes)}',
    );
    setState(() {
      _running = false;
      _startedAt = null;
      _plannedMinutes = _store.settings.defaultMinutes;
      _remainingSeconds = _plannedMinutes * 60;
    });
    if (_store.settings.autoBreak) {
      // 不阻塞调用方（bootstrap 的对账不该卡在下一段休息里）
      unawaited(_startBreak());
    }
  }

  /// 进休息段：和专注一样按绝对截止时刻排原生闹钟，但只提示、不记记录
  Future<void> _startBreak() async {
    final int breakMinutes = _store.settings.breakMinutes;
    if (breakMinutes <= 0) return;
    final DateTime now = focusNow();
    final int seconds = breakMinutes * 60;
    final FocusRun run = FocusRun(
      kind: FocusRunKind.rest,
      subject: _subject,
      plannedMinutes: breakMinutes,
      startedAt: now,
      remainingSeconds: seconds,
      running: true,
      deadline: now.add(Duration(seconds: seconds)),
    );
    if (mounted) {
      setState(() {
        _breaking = true;
        _running = false;
        _plannedMinutes = breakMinutes;
        _remainingSeconds = seconds;
      });
      _startTicker();
    }
    await _runs.save(run);
    await FocusNativeBridge.schedule(
      endAtMs: run.deadline!.millisecondsSinceEpoch,
      title: '休息结束了',
      body: '休息 $breakMinutes 分钟结束，回来开始下一轮',
      vibrateOnly: _store.settings.vibrateOnly,
    );
  }

  /// 休息到点（或被「跳过休息」）：清现场、撤闹钟，回到「可以开始一轮」
  Future<void> _endBreak() async {
    _ticker?.cancel();
    await _runs.clear();
    await FocusNativeBridge.cancel();
    if (!mounted) return;
    setState(() {
      _breaking = false;
      _running = false;
      _plannedMinutes = _store.settings.defaultMinutes;
      _remainingSeconds = _plannedMinutes * 60;
    });
    _toast('休息结束了，可以开始下一轮');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_resyncFromRun());
  }

  /// 回到前台：不信任本地 tick，直接按 deadline 重算剩余，已过点就补记
  Future<void> _resyncFromRun() async {
    final FocusRun? run = _runs.current;
    if (run == null) return;
    if (run.isBreak) {
      if (run.endedAt(focusNow()) || !run.running) {
        await _endBreak();
        return;
      }
      if (!mounted) return;
      setState(() {
        _breaking = true;
        _plannedMinutes = run.plannedMinutes;
        _remainingSeconds = run.remainingAt(focusNow());
      });
      _startTicker();
      return;
    }
    if (run.endedAt(focusNow())) {
      await _settleEndedRun(run);
      return;
    }
    if (!run.running || !mounted) return;
    setState(() {
      _running = true;
      _remainingSeconds = run.remainingAt(focusNow());
    });
    _startTicker();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(milliseconds: 1800),
      ),
    );
  }

  void _selectMinutes(int minutes) {
    if (_running || _breaking) return;
    if (_runs.current != null) {
      unawaited(_runs.clear());
      _startedAt = null;
    }
    setState(() {
      _plannedMinutes = minutes;
      _remainingSeconds = minutes * 60;
    });
  }

  Future<void> _selectSubject(FocusSubject s) async {
    if (_breaking) return;
    setState(() => _subject = s);
    final FocusRun? run = _runs.current;
    if (run == null) return;
    await _runs.save(
      FocusRun(
        kind: run.kind,
        subject: s,
        plannedMinutes: run.plannedMinutes,
        startedAt: run.startedAt,
        remainingSeconds: run.remainingSeconds,
        running: run.running,
        deadline: run.deadline,
      ),
    );
  }

  Future<void> _askPermissionOnce() async {
    if (_askedPermission) return;
    _askedPermission = true;
    await FocusNative.requestNotificationPermission();
  }

  Future<void> _start() async {
    if (_running || _breaking) return;
    if (_remainingSeconds <= 0) _remainingSeconds = _plannedMinutes * 60;
    final DateTime now = focusNow();
    final DateTime started = _startedAt ?? now;
    final FocusRun run = FocusRun(
      subject: _subject,
      plannedMinutes: _plannedMinutes,
      startedAt: started,
      remainingSeconds: _remainingSeconds,
      running: true,
      deadline: now.add(Duration(seconds: _remainingSeconds)),
    );
    setState(() {
      _running = true;
      _startedAt = started;
    });
    _startTicker();
    await _runs.save(run);
    await FocusNativeBridge.schedule(
      endAtMs: run.deadline!.millisecondsSinceEpoch,
      title: '这一轮专注到点了',
      body:
          '${focusSubjectLabel(run.subject)} · ${run.plannedMinutes} 分钟已经跑完，'
          '回来把它记下',
      vibrateOnly: _store.settings.vibrateOnly,
    );
    unawaited(_askPermissionOnce());
  }

  Future<void> _pause() async {
    if (_breaking) return;
    _ticker?.cancel();
    final FocusRun? run = _runs.current;
    if (!mounted) return;
    setState(() => _running = false);
    if (run == null) return;
    final FocusRun paused = FocusRun(
      subject: run.subject,
      plannedMinutes: run.plannedMinutes,
      startedAt: run.startedAt,
      remainingSeconds: _remainingSeconds,
      running: false,
    );
    await _runs.save(paused);
    await FocusNativeBridge.cancel();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _remainingSeconds = 0;
        unawaited(_breaking ? _endBreak() : _finish());
        return;
      }
      setState(() => _remainingSeconds -= 1);
    });
  }

  /// 结束一轮：满整分钟的部分才记（不足 1 分钟当没专注，避免刷出一堆 0 分钟记录）
  ///
  /// 剩余秒数以表盘为准（前台每秒扣一次）；跨后台的那段时间不靠扣秒，而是在
  /// 回前台时用 deadline 重新对齐，所以这里不会出现「后台少扣几秒」的偏差。
  Future<void> _finish() async {
    if (_breaking) {
      await _endBreak();
      return;
    }
    _ticker?.cancel();
    final FocusRun? run = _runs.current;
    final int planned = run?.plannedMinutes ?? _plannedMinutes;
    final int total = planned * 60;
    final int remaining = _remainingSeconds.clamp(0, total);
    final int minutes = (total - remaining) ~/ 60;
    final bool completed = remaining <= 0;
    final DateTime started =
        run?.startedAt ??
        _startedAt ??
        focusNow().subtract(Duration(seconds: total - remaining));
    if (mounted) {
      setState(() {
        _running = false;
        _startedAt = null;
        _plannedMinutes = _store.settings.defaultMinutes;
        _remainingSeconds = _plannedMinutes * 60;
      });
    }
    if (minutes >= 1) {
      await _store.addSession(
        startedAt: started,
        minutes: minutes,
        subject: run?.subject ?? _subject,
        note: completed ? '' : '提前结束',
      );
      if (mounted) {
        _toast(
          '记下 ${focusSubjectLabel(run?.subject ?? _subject)} ${FocusEngine.durationText(minutes)}',
        );
      }
    } else if (mounted) {
      _toast('不足 1 分钟，这次不记');
    }
    await _runs.clear();
    await FocusNativeBridge.cancel();
    // 只有跑满一整轮才自动进休息；中途按「结束并记下」就停在「可以开始」
    if (completed && _store.settings.autoBreak) {
      // 同上：由 ticker 调进来时不等它
      unawaited(_startBreak());
    }
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<FocusSettings>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _FocusSettingsSheet(initial: _store.settings),
    );
    if (!mounted) return;
    if (!_running && !_breaking) {
      if (_runs.current != null) unawaited(_runs.clear());
      setState(() {
        _plannedMinutes = _store.settings.defaultMinutes;
        _remainingSeconds = _plannedMinutes * 60;
        _startedAt = null;
      });
    }
  }

  Future<void> _deleteSession(FocusSession s) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('删掉这条记录'),
        content: Text(
          '${focusSubjectLabel(s.subject)} · ${FocusEngine.durationText(s.minutes)}，删除后统计会重算。',
        ),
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
    if (ok == true) await _store.deleteSession(s.id);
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
              title: '学习专注',
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('focus_settings'),
                  onPressed: _openSettings,
                  tooltip: '设置',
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
              ],
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) {
                  final DateTime now = focusNow();
                  final int todayMinutes = FocusEngine.totalMinutes(
                    FocusEngine.ofDay(_store.sessions, now),
                  );
                  final int weekMinutes = FocusEngine.totalMinutes(
                    FocusEngine.ofWeek(_store.sessions, now),
                  );
                  final int streak = FocusEngine.streakDays(
                    _store.sessions,
                    now,
                  );
                  final List<(DateTime, int)> last7 = FocusEngine.lastDays(
                    _store.sessions,
                    now,
                    7,
                  );
                  final List<FocusSession> recent = _store.sessions
                      .take(12)
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: <Widget>[
                      _TimerCard(
                        plannedMinutes: _plannedMinutes,
                        remainingSeconds: _remainingSeconds,
                        running: _running,
                        breaking: _breaking,
                        subject: _subject,
                        onSelectMinutes: _selectMinutes,
                        onSelectSubject: _selectSubject,
                        onStart: _start,
                        onPause: _pause,
                        onFinish: _finish,
                        onSkipBreak: _endBreak,
                      ),
                      const SizedBox(height: 12),
                      ModuleCard(
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                _Stat(
                                  label: '今日',
                                  value: FocusEngine.durationText(todayMinutes),
                                ),
                                _Stat(
                                  label: '本周',
                                  value: FocusEngine.durationText(weekMinutes),
                                ),
                                _Stat(label: '连续', value: '$streak 天'),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _GoalBar(
                              todayMinutes: todayMinutes,
                              goalMinutes: _store.settings.dailyGoalMinutes,
                            ),
                            const SizedBox(height: 12),
                            _Last7Bars(data: last7),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                        child: Text(
                          '最近记录',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      if (recent.isEmpty)
                        const ModuleEmpty(
                          icon: Icons.timer_outlined,
                          title: '还没有专注记录',
                          hint: '选科目、定轮次，点开始',
                        )
                      else
                        ModuleCard(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            children: <Widget>[
                              for (
                                int i = 0;
                                i < recent.length;
                                i++
                              ) ...<Widget>[
                                if (i > 0) SheetGap(),
                                _SessionRow(
                                  session: recent[i],
                                  onTap: () => _deleteSession(recent[i]),
                                ),
                              ],
                            ],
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

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.plannedMinutes,
    required this.remainingSeconds,
    required this.running,
    required this.breaking,
    required this.subject,
    required this.onSelectMinutes,
    required this.onSelectSubject,
    required this.onStart,
    required this.onPause,
    required this.onFinish,
    required this.onSkipBreak,
  });

  final int plannedMinutes;
  final int remainingSeconds;
  final bool running;
  final bool breaking;
  final FocusSubject subject;
  final ValueChanged<int> onSelectMinutes;
  final ValueChanged<FocusSubject> onSelectSubject;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onFinish;
  final VoidCallback onSkipBreak;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int total = plannedMinutes * 60;
    final double progress = total <= 0 ? 0 : (total - remainingSeconds) / total;
    final bool started = running || (!breaking && remainingSeconds < total);
    final String statusText = breaking
        ? '休息中 · 不计入统计'
        : (running
              ? '专注中 · ${focusSubjectLabel(subject)}'
              : '$plannedMinutes 分钟一轮');

    return ModuleCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: 196,
            height: 196,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 196,
                  height: 196,
                  child: CircularProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    strokeWidth: 7,
                    backgroundColor: palette.surfaceContainer,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      breaking ? const Color(0xFF25A26B) : palette.brandBlue,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      FocusEngine.clockText(remainingSeconds),
                      key: const ValueKey<String>('focus_clock'),
                      style: TextStyle(
                        fontSize: 38,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: palette.textPrimary,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusText,
                      key: const ValueKey<String>('focus_status'),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (breaking) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '休息不算进专注统计，想继续就直接开始下一轮',
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              key: const ValueKey<String>('focus_skip_break'),
              onPressed: onSkipBreak,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46),
              ),
              child: const Text('跳过休息'),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                for (final int m in <int>[15, 25, 45, 60])
                  ModuleChip(
                    key: ValueKey<String>('focus_preset_$m'),
                    label: '$m 分钟',
                    selected: plannedMinutes == m,
                    onTap: () => onSelectMinutes(m),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                for (final FocusSubject s in FocusSubject.values)
                  ModuleChip(
                    key: ValueKey<String>('focus_subject_${s.name}'),
                    label: focusSubjectLabel(s),
                    selected: subject == s,
                    onTap: () => onSelectSubject(s),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: const ValueKey<String>('focus_start'),
                    onPressed: running ? null : onStart,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    child: Text(started ? '继续' : '开始'),
                  ),
                ),
                const SizedBox(width: 10),
                if (running)
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey<String>('focus_pause'),
                      onPressed: onPause,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('暂停'),
                    ),
                  )
                else if (started)
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey<String>('focus_finish'),
                      onPressed: onFinish,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('结束并记下'),
                    ),
                  ),
              ],
            ),
          ],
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
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.todayMinutes, required this.goalMinutes});

  final int todayMinutes;
  final int goalMinutes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final double ratio = goalMinutes <= 0
        ? 0
        : (todayMinutes / goalMinutes).clamp(0.0, 1.0);
    final bool done = todayMinutes >= goalMinutes && goalMinutes > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '今日目标',
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
            const Spacer(),
            Text(
              '${FocusEngine.durationText(todayMinutes)} / ${FocusEngine.durationText(goalMinutes)}',
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            key: const ValueKey<String>('focus_goal_bar'),
            value: ratio,
            minHeight: 6,
            backgroundColor: palette.surfaceContainer,
            valueColor: AlwaysStoppedAnimation<Color>(
              done ? const Color(0xFF25A26B) : palette.brandBlue,
            ),
          ),
        ),
      ],
    );
  }
}

class _Last7Bars extends StatelessWidget {
  const _Last7Bars({required this.data});

  final List<(DateTime, int)> data;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int max = data.fold(
      0,
      (int a, (DateTime, int) e) => e.$2 > a ? e.$2 : a,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '近 7 天',
          style: TextStyle(fontSize: 11, color: palette.textTertiary),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 56,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int i = 0; i < data.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Container(
                          key: ValueKey<String>('focus_bar_$i'),
                          height: max <= 0 ? 3 : 4 + 32 * (data[i].$2 / max),
                          decoration: BoxDecoration(
                            color: data[i].$2 > 0
                                ? palette.brandBlue.withValues(alpha: 0.75)
                                : palette.surfaceContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${data[i].$1.day}',
                          style: TextStyle(
                            fontSize: 9,
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.onTap});

  final FocusSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int h = session.startedAt.hour;
    final int m = session.startedAt.minute;
    return InkWell(
      key: ValueKey<String>('focus_session_${session.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: <Widget>[
            Text(
              '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}',
              style: TextStyle(
                fontSize: 12,
                color: palette.textSecondary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                focusSubjectLabel(session.subject),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            Text(
              FocusEngine.durationText(session.minutes),
              style: TextStyle(fontSize: 13, color: palette.textPrimary),
            ),
            const SizedBox(width: 8),
            Icon(Icons.close, size: 15, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _FocusSettingsSheet extends StatefulWidget {
  const _FocusSettingsSheet({required this.initial});

  final FocusSettings initial;

  @override
  State<_FocusSettingsSheet> createState() => _FocusSettingsSheetState();
}

class _FocusSettingsSheetState extends State<_FocusSettingsSheet> {
  late int _minutes;
  late int _break;
  late int _goal;
  late bool _autoBreak;
  late bool _vibrateOnly;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initial.defaultMinutes;
    _break = widget.initial.breakMinutes;
    _goal = widget.initial.dailyGoalMinutes;
    _autoBreak = widget.initial.autoBreak;
    _vibrateOnly = widget.initial.vibrateOnly;
  }

  Future<void> _save() async {
    await FocusStore.instance.updateSettings(
      FocusSettings(
        defaultMinutes: _minutes,
        breakMinutes: _break,
        dailyGoalMinutes: _goal,
        autoBreak: _autoBreak,
        vibrateOnly: _vibrateOnly,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// 自检：立刻发一条和「到点」时一模一样的通知，用来确认渠道与权限真的通了
  Future<void> _testReminder() async {
    final bool granted =
        await FocusNative.hasNotificationPermission() ||
        await FocusNative.requestNotificationPermission();
    if (!granted) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('通知没打开，先允许「寻烬工具箱」的通知')));
      }
      await FocusNative.openNotificationSettings();
      return;
    }
    final bool sent = await FocusNativeBridge.testReminder(
      title: '这一轮专注到点了',
      body: '编程 · $_minutes 分钟已经跑完，回来把它记下（这是测试提醒，不是真到点）',
      vibrateOnly: _vibrateOnly,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sent ? '已发一条测试提醒，下拉通知栏看看' : '测试提醒没发出去，检查通知权限')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return SafeArea(
      top: false,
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
                  '专注设置',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
            const SheetSection('默认一轮多久'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final int m in <int>[15, 25, 45, 60])
                    ModuleChip(
                      key: ValueKey<String>('focus_set_minutes_$m'),
                      label: '$m 分钟',
                      selected: _minutes == m,
                      onTap: () => setState(() => _minutes = m),
                    ),
                ],
              ),
            ),
            const SheetSection('休息多久'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final int b in <int>[5, 10, 15])
                    ModuleChip(
                      key: ValueKey<String>('focus_set_break_$b'),
                      label: '$b 分钟',
                      selected: _break == b,
                      onTap: () => setState(() => _break = b),
                    ),
                ],
              ),
            ),
            const SheetSection('每天目标'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final int g in <int>[60, 120, 180, 240])
                    ModuleChip(
                      key: ValueKey<String>('focus_set_goal_$g'),
                      label: FocusEngine.durationText(g),
                      selected: _goal == g,
                      onTap: () => setState(() => _goal = g),
                    ),
                ],
              ),
            ),
            const SheetSection('提醒与休息'),
            _ToggleRow(
              switchKey: 'focus_set_auto_break',
              title: '跑完自动进入休息',
              subtitle: '跑满一整轮就切到休息倒计时；提前「结束并记下」不进入',
              value: _autoBreak,
              onChanged: (bool v) => setState(() => _autoBreak = v),
            ),
            SheetGap(),
            _ToggleRow(
              switchKey: 'focus_set_vibrate_only',
              title: '提醒只震动、不响铃',
              subtitle: '到点通知换用静默渠道，锁屏也照常有震动提示',
              value: _vibrateOnly,
              onChanged: (bool v) => setState(() => _vibrateOnly = v),
            ),
            const SheetSection('结束提醒'),
            SheetRow(
              key: const ValueKey<String>('focus_test_notify'),
              title: '试一下结束提醒',
              subtitle: '一轮到点时就是这样一条通知，切后台或锁屏也照常响',
              onTap: _testReminder,
            ),
            SheetGap(),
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
                    key: const ValueKey<String>('focus_set_save'),
                    onPressed: _save,
                    child: const Text('保存'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设置弹层里的一行开关：左边标题 + 说明，右边 Switch
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.switchKey,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String switchKey;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: ValueKey<String>(switchKey),
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
