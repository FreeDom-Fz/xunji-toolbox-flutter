import 'dart:async';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/focus_run_store.dart';
import '../data/focus_store.dart';
import '../engine/focus_engine.dart';
import '../models/focus_models.dart';
import '../services/focus_native.dart';
import 'focus_settings_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 界面文案：英文态给英文，中文态给原串
String _s(String zh, String en) => _en ? en : zh;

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
      title: _s('专注记录', 'Focus record'),
      children: <Widget>[
        SheetRow(
          title: focusSubjectLabel(session.subject),
          subtitle: _dayText(session.startedAt),
          showChevron: false,
        ),
        SheetRow(
          title: _s('时长', 'Duration'),
          subtitle: FocusEngine.durationText(session.minutes),
          showChevron: false,
        ),
        if (session.note.trim().isNotEmpty)
          SheetRow(
            title: _s('备注', 'Note'),
            subtitle: session.note.trim(),
            showChevron: false,
          ),
      ],
    );
  }

  /// 进页面先对账：续上未结束的计时，补记已结束的。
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
      _en
          ? 'The previous session ended in the background: '
                '${focusSubjectLabel(run.subject)} '
                '${FocusEngine.durationText(run.plannedMinutes)} logged'
          : '上一次专注已在后台结束，已记下 ${focusSubjectLabel(run.subject)} '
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
      title: _s('休息结束了', 'Break is over'),
      body: _en
          ? 'Break of $breakMinutes min is over; you can start the next session'
          : '休息 $breakMinutes 分钟已结束，可以开始下一次专注',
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
    _toast(_s('休息结束，可以开始下一次专注', 'Break over; start the next session when ready'));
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
    AppToast.show(context,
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
      title: _s('专注时长已结束', 'Focus session finished'),
      body: _en
          ? '${focusSubjectLabel(run.subject)} · ${run.plannedMinutes} min done. '
                'Come back and record this session'
          : '${focusSubjectLabel(run.subject)} · ${run.plannedMinutes} 分钟已完成，'
                '回来记录本次专注',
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
        note: completed ? '' : _s('提前结束', 'Ended early'),
      );
      if (mounted) {
        _toast(
          _en
              ? 'Logged ${focusSubjectLabel(run?.subject ?? _subject)} '
                    '${FocusEngine.durationText(minutes)}'
              : '记下 ${focusSubjectLabel(run?.subject ?? _subject)} '
                    '${FocusEngine.durationText(minutes)}',
        );
      }
    } else if (mounted) {
      _toast(_s('不足 1 分钟，这次不记', 'Under a minute, nothing logged this time'));
    }
    await _runs.clear();
    await FocusNativeBridge.cancel();
    // 仅完整结束才自动进休息，提前结束不进。
    if (completed && _store.settings.autoBreak) {
      // 同上：由 ticker 调进来时不等它
      unawaited(_startBreak());
    }
  }

  /// 本次时长：顶部胶囊，点开选档。
  ///
  /// 原来四颗时长芯片常驻在盘下面，跟科目芯片堆在一起，一屏里两排胶囊分不清
  /// 谁是「这一轮」谁是「做什么」；时长是低频改动，收进胶囊更省地方。
  Future<void> _openPlan() async {
    if (_running || _breaking) return;
    final int current = _plannedMinutes;
    await showAppSheet<void>(
      context,
      title: _s('本次时长', 'Session length'),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int m in <int>[15, 25, 45, 60])
                ModuleChip(
                  key: ValueKey<String>('focus_preset_$m'),
                  label: _en ? '$m min' : '$m 分钟',
                  selected: current == m,
                  onTap: () {
                    Navigator.of(context).pop();
                    _selectMinutes(m);
                  },
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(
            _en
                ? 'This session: $current min. Only this session changes here; the default lives in Settings.'
                : '本次 $current 分钟；此处仅调整本次时长，默认值在设置中修改',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: paletteOf(context).textTertiary,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FocusSettingsPage(initial: _store.settings),
      ),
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
        title: Text(_s('删掉这条记录', 'Delete this record')),
        content: Text(
          _en
              ? '${focusSubjectLabel(s.subject)} · '
                    '${FocusEngine.durationText(s.minutes)}. Totals are recalculated after deletion.'
              : '${focusSubjectLabel(s.subject)} · '
                    '${FocusEngine.durationText(s.minutes)}，删除后统计会重算。',
        ),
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
              title: _s('学习专注', 'Focus'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('focus_settings'),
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
                        breakMinutes: _store.settings.breakMinutes,
                        autoBreak: _store.settings.autoBreak,
                        onOpenPlan: _openPlan,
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
                                  label: _s('今日', 'Today'),
                                  value: FocusEngine.durationText(todayMinutes),
                                ),
                                _Stat(
                                  label: _s('本周', 'This week'),
                                  value: FocusEngine.durationText(weekMinutes),
                                ),
                                _Stat(
                                  label: _s('连续', 'Streak'),
                                  value: _en ? '$streak d' : '$streak 天',
                                ),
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
                          _s('最近记录', 'Recent'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      if (recent.isEmpty)
                        ModuleEmpty(
                          icon: Icons.timer_outlined,
                          title: _s('还没有专注记录', 'No sessions yet'),
                          hint: _s('选科目、定轮次，点开始', 'Pick a subject and a length, then start'),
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
    required this.breakMinutes,
    required this.autoBreak,
    required this.onOpenPlan,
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
  final int breakMinutes;
  final bool autoBreak;
  final VoidCallback onOpenPlan;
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
    final Color accent = breaking
        ? const Color(0xFF25A26B)
        : palette.brandBlue;
    final bool en = LanguageStore.instance.isEnglish;
    final String statusText = breaking
        ? (en ? 'On a break · not counted' : '休息中 · 不计入统计')
        : (running
            ? (en
                ? 'Focusing · ${focusSubjectLabel(subject)}'
                : '专注中 · ${focusSubjectLabel(subject)}')
            : (en ? 'Not started' : '还没开始'));

    return ModuleCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        children: <Widget>[
          _PlanPill(
            breaking: breaking,
            plannedMinutes: plannedMinutes,
            breakMinutes: breakMinutes,
            autoBreak: autoBreak,
            onTap: breaking ? null : onOpenPlan,
          ),
          const SizedBox(height: 10),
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
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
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
                    const SizedBox(height: 3),
                    Text(
                      statusText,
                      key: const ValueKey<String>('focus_status'),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 9),
                    _DialTicks(
                      progress: progress.clamp(0.0, 1.0),
                      accent: accent,
                      track: palette.textTertiary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (breaking) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              _s('休息不计入专注统计，可直接开始下一次专注', 'Breaks do not count toward focus totals; start the next session right away'),
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              key: const ValueKey<String>('focus_skip_break'),
              onPressed: onSkipBreak,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46),
              ),
              child: Text(_s('跳过休息', 'Skip break')),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 12),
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
                    child: Text(started ? _s('继续', 'Resume') : _s('开始', 'Start')),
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
                      child: Text(_s('暂停', 'Pause')),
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
                      child: Text(_s('结束并记下', 'End and save')),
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

/// 表盘上方的时长胶囊：点开换档，计时中不可改。
class _PlanPill extends StatelessWidget {
  const _PlanPill({
    required this.breaking,
    required this.plannedMinutes,
    required this.breakMinutes,
    required this.autoBreak,
    required this.onTap,
  });

  final bool breaking;
  final int plannedMinutes;
  final int breakMinutes;
  final bool autoBreak;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool en = LanguageStore.instance.isEnglish;
    final String main = breaking
        ? (en ? 'Break $plannedMinutes min' : '休息 $plannedMinutes 分钟')
        : (en ? '$plannedMinutes min each' : '每次 $plannedMinutes 分钟');
    final String? extra = breaking || !autoBreak || breakMinutes <= 0
        ? null
        : (en ? 'Break $breakMinutes min' : '休 $breakMinutes 分钟');
    return Material(
      color: palette.surfaceContainer,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: const ValueKey<String>('focus_plan_pill'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: EdgeInsets.fromLTRB(14, 7, onTap == null ? 14 : 9, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: palette.cardStroke),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                main,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              if (extra != null) ...<Widget>[
                Text(
                  ' · ',
                  style: TextStyle(fontSize: 12.5, color: palette.textTertiary),
                ),
                Text(
                  extra,
                  style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                ),
              ],
              if (onTap != null) ...<Widget>[
                const SizedBox(width: 2),
                Icon(
                  Icons.expand_more_rounded,
                  size: 15,
                  color: palette.textTertiary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 表盘里那条线刻度：已走的部分压一条亮线，末端一根游标
class _DialTicks extends StatelessWidget {
  const _DialTicks({
    required this.progress,
    required this.accent,
    required this.track,
  });

  final double progress;
  final Color accent;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 116,
      height: 24,
      child: CustomPaint(
        painter: _DialTicksPainter(
          progress: progress,
          accent: accent,
          track: track,
        ),
      ),
    );
  }
}

class _DialTicksPainter extends CustomPainter {
  const _DialTicksPainter({
    required this.progress,
    required this.accent,
    required this.track,
  });

  final double progress;
  final Color accent;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final double baseY = size.height - 4;
    canvas.drawRect(
      Rect.fromLTRB(0, baseY - 0.5, size.width, baseY + 0.5),
      Paint()..color = track.withValues(alpha: 0.30),
    );
    // 刻度：两端与中点是长刻度，其余短一截
    for (int i = 0; i <= 10; i++) {
      final double x = size.width * i / 10;
      final bool major = i % 5 == 0;
      final double h = major ? 10 : 6;
      canvas.drawRect(
        Rect.fromLTRB(x - 0.5, baseY - h, x + 0.5, baseY),
        Paint()..color = track.withValues(alpha: major ? 0.75 : 0.45),
      );
    }
    final double wx = (size.width * progress).clamp(1.5, size.width - 1.5);
    if (progress > 0) {
      canvas.drawRect(
        Rect.fromLTRB(0, baseY - 1.4, wx, baseY),
        Paint()..color = accent.withValues(alpha: 0.9),
      );
    }
    final Paint knob = Paint()..color = accent;
    canvas.drawRect(Rect.fromLTRB(wx - 1.2, 0, wx + 1.2, baseY), knob);
    canvas.drawCircle(Offset(wx, 3), 3, knob);
  }

  @override
  bool shouldRepaint(covariant _DialTicksPainter old) =>
      old.progress != progress || old.accent != accent || old.track != track;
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
              _s('今日目标', 'Daily goal'),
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
          _s('近 7 天', 'Last 7 days'),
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
