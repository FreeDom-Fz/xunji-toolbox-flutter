import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../data/countdown_export.dart';
import '../data/countdown_lunar.dart';
import '../data/countdown_store.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import '../services/countdown_native.dart';
import '../services/countdown_reminder.dart';
import '../widgets/countdown_widgets.dart';
import 'countdown_edit_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 详情页：大号数字 + 天/周/月/年切换 + 精确时长（秒级跳动）+ 工作日 + 提醒 + 分享卡片
class CountdownDetailPage extends StatefulWidget {
  const CountdownDetailPage({super.key, required this.eventId});

  final String eventId;

  @override
  State<CountdownDetailPage> createState() => _CountdownDetailPageState();
}

class _CountdownDetailPageState extends State<CountdownDetailPage> {
  final CountdownStore _store = CountdownStore.instance;
  CountdownUnit _unit = CountdownUnit.day;
  Timer? _ticker;
  Map<String, Object?>? _health;

  @override
  void initState() {
    super.initState();
    if (!_store.loaded) unawaited(_store.load());
    unawaited(_loadHealth());
    // 只有带时分的事件才需要每秒跳；纯日期条目不用白刷
    if (_event?.hasTime ?? false) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  /// 读取真机上的通知权限 / 通道设置 / 精确闹钟权限 / 已排闹钟，供「系统检查」那一行显示
  Future<void> _loadHealth() async {
    final Map<String, Object?>? h = await CountdownNative.diagnose();
    if (!mounted) return;
    setState(() => _health = h);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  CountdownEvent? get _event => _store.eventById(widget.eventId);

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final CountdownEvent? e = _event;
    if (e == null) {
      return Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              CountdownTopBar(title: _s('条目', 'Entry')),
              Expanded(child: Center(child: Text(_s('这条已经被删掉了', 'This entry has been deleted')))),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _store,
          builder: (BuildContext context, _) {
            final CountdownEvent? current = _event;
            if (current == null) return const SizedBox.shrink();
            return Column(
              children: <Widget>[
                CountdownTopBar(
                  title: titleLabel(current.title),
                  subtitle: '${CountdownEngine.effectiveMode(current, DateTime.now()).label} · ${current.repeat.label}',
                  actions: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('cd_detail_edit'),
                      onPressed: () => _openEdit(current),
                      tooltip: _s('编辑', 'Edit'),
                      icon: Icon(Icons.edit_outlined, size: 20, color: palette.textSecondary),
                      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                      padding: EdgeInsets.zero,
                    ),
                    PopupMenuButton<String>(
                      key: const ValueKey<String>('cd_detail_more'),
                      onSelected: (String v) => _moreAction(current, v),
                      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(value: 'archive', child: Text(_s('移到归档', 'Move to archive'))),
                        PopupMenuItem<String>(value: 'delete', child: Text(_s('删除', 'Delete'))),
                      ],
                      icon: Icon(Icons.more_horiz, size: 20, color: palette.textSecondary),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                    children: <Widget>[
                      _heroCard(current, palette),
                      const SizedBox(height: 10),
                      _unitRow(current, palette),
                      CountdownSectionTitle(_s('精确时长', 'Exact duration')),
                      CountdownCard(child: _exactBlock(current, palette)),
                      CountdownSectionTitle(_s('日期与计算', 'Date & counting')),
                      CountdownCard(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: Column(
                          children: <Widget>[
                            CountdownInfoRow(
                              label: _s('目标日期', 'Target date'),
                              value:
                                  '${CountdownEngine.dateTextOf(current.target)} '
                                  '${CountdownEngine.weekdayLabel(current.target)}',
                            ),
                            if (current.hasTime)
                              CountdownInfoRow(
                                label: _s('时间', 'Time'),
                                value: _en
                                    ? CountdownEngine.hourMinuteText(current.target.hour, current.target.minute)
                                    : CountdownEngine.timeText(current.target),
                              ),
                            CountdownInfoRow(
                              label: _s('农历', 'Lunar'),
                              value: LunarHelper.label(current.target).isEmpty
                                  ? '—'
                                  : LunarHelper.label(current.target),
                            ),
                            if (LunarHelper.holidayName(current.target).isNotEmpty)
                              CountdownInfoRow(
                                label: _s('节日', 'Holiday'),
                                value: LunarHelper.holidayName(current.target),
                              ),
                            CountdownInfoRow(label: _s('重复', 'Repeat'), value: current.repeat.label),
                            if (current.repeating)
                              CountdownInfoRow(
                                label: _s('下一次', 'Next'),
                                value:
                                    '${CountdownEngine.dateTextOf(CountdownEngine.occurrenceOnOrAfter(current, DateTime.now()))} ${CountdownEngine.weekdayLabel(CountdownEngine.occurrenceOnOrAfter(current, DateTime.now()))}',
                              ),
                            CountdownInfoRow(
                              label: _s('计数', 'Counting'),
                              value: current.inclusiveDay
                                  ? _s('含当天', 'Includes the day')
                                  : _s('不含当天', 'Excludes the day'),
                            ),
                            CountdownInfoRow(
                              label: _s('工作日模式', 'Counting mode'),
                              value: current.workdayMode
                                  ? _s('按工作日显示', 'Count workdays')
                                  : _s('按自然日显示', 'Count calendar days'),
                            ),
                          ],
                        ),
                      ),
                      CountdownSectionTitle(_s('提醒', 'Reminders')),
                      CountdownCard(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: Column(
                          children: <Widget>[
                            CountdownInfoRow(label: _s('提醒', 'Reminder'), value: _reminderText(current)),
                            CountdownInfoRow(label: _s('下一次提醒', 'Next reminder'), value: _nextReminderText(current)),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _reminderNote(current),
                                style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                              ),
                            ),
                            if (current.repeating)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  _s(
                                    '重复条目的提醒只排下一次，响过之后打开 App 会自动排下一次。',
                                    'A repeating entry only schedules the next reminder; after it rings, '
                                        'opening the app schedules the following one.',
                                  ),
                                  style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                                ),
                              ),
                            Divider(height: 18, color: palette.cardStroke),
                            CountdownInfoRow(
                              key: const ValueKey<String>('cd_health_row'),
                              label: _s('系统检查', 'System check'),
                              value: _healthText(),
                              valueColor: _healthBad ? palette.danger : null,
                            ),
                            CountdownInfoRow(
                              key: const ValueKey<String>('cd_health_bg_row'),
                              label: _s('后台限制', 'Background limits'),
                              value: _backgroundText(),
                              valueColor: _backgroundBad ? palette.danger : null,
                            ),
                            if (_aggressiveRom)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  _en
                                      ? 'This system may freeze the app once it is swiped away from '
                                            'recent tasks, so no alarm can fire and no notification appears. '
                                            'Open App info, allow auto-start, and set battery usage to '
                                            'unrestricted.'
                                      : '${_romName.isEmpty ? '这类' : _romName} 系统把 App 从最近任务划掉后会冻结进程，'
                                            '闹钟到点没人接、通知就不会弹。请在「应用信息」里打开「自启动」，'
                                            '并把省电策略改成「无限制」。',
                                  key: const ValueKey<String>('cd_health_bg_note'),
                                  style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                                ),
                              ),
                            Wrap(
                              spacing: 4,
                              children: <Widget>[
                                TextButton(
                                  key: const ValueKey<String>('cd_health_fix_notify'),
                                  onPressed: () async {
                                    await CountdownNative.openNotificationSettings();
                                    await _loadHealth();
                                  },
                                  child: Text(_s('通知设置', 'Notification settings'), style: const TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('cd_health_fix_exact'),
                                  onPressed: () async {
                                    await CountdownNative.openExactAlarmSettings();
                                    await _loadHealth();
                                  },
                                  child: Text(_s('闹钟与提醒', 'Alarms & reminders'), style: const TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('cd_health_fix_autostart'),
                                  onPressed: () async {
                                    final bool ok = await CountdownNative.openAutoStartSettings();
                                    if (!ok && context.mounted) {
                                      AppToast.show(context,
                                        SnackBar(
                                          content: Text(_s(
                                            '没找到这机型的自启动页面，已打开应用详情，可在「自启动」或「电池」里设置',
                                            'No auto-start page on this device. App info is open instead; '
                                                'set auto-start or battery there.',
                                          )),
                                          duration: const Duration(seconds: 4),
                                        ),
                                      );
                                    }
                                    await _loadHealth();
                                  },
                                  child: Text(_s('自启动', 'Auto-start'), style: const TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('cd_health_fix_battery'),
                                  onPressed: () async {
                                    await CountdownNative.openBatterySettings();
                                    await _loadHealth();
                                  },
                                  child: Text(_s('电池不受限', 'No battery limit'), style: const TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('cd_health_refresh'),
                                  onPressed: _loadHealth,
                                  child: Text(_s('重新检查', 'Check again'), style: const TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('cd_health_test'),
                                  onPressed: () async {
                                    final bool ok = await CountdownNative.testAlarm(
                                      title: _s('寻烬工具箱 · 测试提醒', 'Xunji Toolbox · Test reminder'),
                                      body: _s(
                                        '看到这条说明通知链路是通的，15 秒后自动弹出',
                                        'Seeing this means notifications work. It fired 15 seconds after scheduling.',
                                      ),
                                    );
                                    if (!context.mounted) return;
                                    AppToast.show(context,
                                      SnackBar(
                                        content: Text(
                                          ok
                                              ? _s(
                                                  '已挂上一条测试提醒，约 15 秒后弹出（可先退到桌面看通知栏）',
                                                  'Test reminder scheduled, it will appear in about 15 seconds '
                                                      '(you can go to the home screen and check the notification shade).',
                                                )
                                              : _s(
                                                  '测试提醒没排上：当前环境没有原生闹钟能力',
                                                  'Test reminder was not scheduled: this build has no native alarm support',
                                                ),
                                        ),
                                        duration: const Duration(seconds: 4),
                                      ),
                                    );
                                  },
                                  child: Text(_s('15 秒后试一条', 'Test in 15s'), style: const TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (current.note.isNotEmpty) ...<Widget>[
                        CountdownSectionTitle(_s('备注', 'Note')),
                        CountdownCard(
                          child: Text(
                            current.note,
                            style: TextStyle(fontSize: 13, height: 1.7, color: palette.textPrimary),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey<String>('cd_detail_share'),
                              onPressed: () => _openShareCard(current),
                              icon: const Icon(Icons.ios_share_rounded, size: 18),
                              label: Text(_s('分享卡片', 'Share card')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.brandBlueDark,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              key: const ValueKey<String>('cd_detail_save_edit'),
                              onPressed: () => _openEdit(current),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: Text(_s('编辑', 'Edit')),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _s(
                          '天数按本机时区自然日算；工作日排除周末与法定节假日、含调休上班日，'
                              '节假日数据约到 2027 年国庆，之后年份只排除周末。',
                          'Days are counted in the device time zone. Workdays skip weekends and public '
                              'holidays and include make-up workdays; holiday data runs to National Day 2027, '
                              'and later years only skip weekends.',
                        ),
                        style: TextStyle(fontSize: 11, height: 1.65, color: palette.textTertiary),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _heroCard(CountdownEvent e, AppPalette palette) {
    final DateTime now = DateTime.now();
    final CountdownCategory cat = _store.categoryOf(e.categoryId);
    final CountdownMode mode = CountdownEngine.effectiveMode(e, now);
    final int days = _unitValue(e, now).$1;
    final String unitText = _unitValue(e, now).$2;
    return CountdownCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: cat.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(categoryNameLabel(cat.name), style: TextStyle(fontSize: 12, color: cat.color)),
              const Spacer(),
              Text(CountdownEngine.headline(e, now), style: TextStyle(fontSize: 12, color: palette.textSecondary)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                days.abs().toString(),
                style: TextStyle(
                  fontSize: 64,
                  height: 1,
                  letterSpacing: -1.5,
                  fontWeight: FontWeight.w700,
                  color: mode == CountdownMode.countdown ? palette.brandBlueDark : palette.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(unitText, style: TextStyle(fontSize: 15, color: palette.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            <String>[
              '${CountdownEngine.monthDayText(e.target)} ${CountdownEngine.weekdayLabel(e.target)}',
              if (LunarHelper.label(e.target).isNotEmpty) LunarHelper.label(e.target),
              if (LunarHelper.holidayName(e.target).isNotEmpty) LunarHelper.holidayName(e.target),
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }

  /// (数值, 单位)
  (int, String) _unitValue(CountdownEvent e, DateTime now) {
    final int dayValue = CountdownEngine.signedDays(e, now);
    switch (_unit) {
      case CountdownUnit.day:
        return (dayValue, _s('天', 'days'));
      case CountdownUnit.week:
        return (dayValue ~/ 7, _s('周', 'weeks'));
      case CountdownUnit.month:
        final CountdownDuration d = _duration(e, now);
        return (d.years * 12 + d.months, _s('个月', 'months'));
      case CountdownUnit.year:
        final CountdownDuration d = _duration(e, now);
        return (d.years, _s('年', 'years'));
    }
  }

  CountdownDuration _duration(CountdownEvent e, DateTime now) {
    if (CountdownEngine.effectiveMode(e, now) == CountdownMode.countdown) {
      final DateTime next = CountdownEngine.occurrenceOnOrAfter(e, now);
      final DateTime to = DateTime(
        next.year,
        next.month,
        next.day,
        e.hasTime ? e.target.hour : 0,
        e.hasTime ? e.target.minute : 0,
        e.hasTime ? e.target.second : 0,
      );
      return CountdownEngine.durationBetween(now, to);
    }
    final DateTime base = CountdownEngine.lastOccurrenceBefore(e, now) ?? e.target;
    return CountdownEngine.durationBetween(base, now);
  }

  Widget _unitRow(CountdownEvent e, AppPalette palette) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        CountdownChip(
          key: const ValueKey<String>('cd_unit_day'),
          label: _s('天', 'Day'),
          selected: _unit == CountdownUnit.day,
          onTap: () => setState(() => _unit = CountdownUnit.day),
        ),
        CountdownChip(
          key: const ValueKey<String>('cd_unit_week'),
          label: _s('周', 'Week'),
          selected: _unit == CountdownUnit.week,
          onTap: () => setState(() => _unit = CountdownUnit.week),
        ),
        CountdownChip(
          key: const ValueKey<String>('cd_unit_month'),
          label: _s('月', 'Month'),
          selected: _unit == CountdownUnit.month,
          onTap: () => setState(() => _unit = CountdownUnit.month),
        ),
        CountdownChip(
          key: const ValueKey<String>('cd_unit_year'),
          label: _s('年', 'Year'),
          selected: _unit == CountdownUnit.year,
          onTap: () => setState(() => _unit = CountdownUnit.year),
        ),
        if (e.workdayMode)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              _en
                  ? 'Workdays: ${CountdownEngine.effectiveMode(e, DateTime.now()) == CountdownMode.countdown ? CountdownEngine.workdaysUntil(e, DateTime.now()) : CountdownEngine.workdaysSince(e, DateTime.now())}'
                  : '工作日：${CountdownEngine.effectiveMode(e, DateTime.now()) == CountdownMode.countdown ? CountdownEngine.workdaysUntil(e, DateTime.now()) : CountdownEngine.workdaysSince(e, DateTime.now())} 天',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ),
      ],
    );
  }

  Widget _exactBlock(CountdownEvent e, AppPalette palette) {
    final DateTime now = DateTime.now();
    final CountdownDuration d = _duration(e, now);
    final bool counting = CountdownEngine.effectiveMode(e, now) == CountdownMode.countdown;
    // 没设具体时间时，精确到时分秒会和「还剩 N 天」对不上，这里只报自然日
    final String text = e.hasTime
        ? d.text
        : _s('${d.totalDays} 天', '${d.totalDays} ${d.totalDays == 1 ? 'day' : 'days'}');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          _en
              ? '${counting ? 'Left' : 'Elapsed'} $text'
              : '${counting ? '还剩' : '已过'} $text',
          key: const ValueKey<String>('cd_exact_text'),
          style: TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          e.hasTime
              ? _s(
                  '按日历拆分：年/月按整段算，剩余落到天、时、分、秒；每秒刷新。',
                  'Split by the calendar: whole months and years first, the rest in days, hours, '
                      'minutes and seconds; refreshed every second.',
                )
              : _s(
                  '没设具体时间，按自然日算；打开「时间」开关后这里会精确到时分秒。',
                  'No specific time is set, so this counts whole days. Turn on the time switch '
                      'to see hours, minutes and seconds.',
                ),
          style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
        ),
      ],
    );
  }

  String _reminderText(CountdownEvent e) {
    if (!e.hasAnyReminder) return _s('未开启', 'Off');
    final List<String> parts = <String>[];
    if (e.remindBeforeDays >= 0) {
      parts.add(_en ? '${e.remindBeforeDays} days before' : '提前 ${e.remindBeforeDays} 天');
    }
    if (e.remindOnDay) parts.add(_s('当天', 'On the day'));
    final String time = CountdownEngine.hourMinuteText(e.remindHour, e.remindMinute);
    return _en ? '${parts.join(', ')} · $time' : '${parts.join('、')} · $time';
  }

  /// 真正排上的那一刻；排不上就说排不上，别让用户以为设了就一定会响
  String _nextReminderText(CountdownEvent e) {
    if (!e.hasAnyReminder) return _s('未开启', 'Off');
    final DateTime? next = CountdownReminder.nextTime(e, DateTime.now());
    return next == null
        ? _s('没有可排的未来时刻', 'No future time to schedule')
        : CountdownEngine.dateTimeTextWithClock(next);
  }

  String _reminderNote(CountdownEvent e) {
    if (!e.hasAnyReminder) {
      return _s('开启「提前提醒」或「当天提醒」后才会排系统通知。', 'Turn on an advance reminder or the day-of reminder to schedule notifications.');
    }
    final DateTime now = DateTime.now();
    final DateTime? next = CountdownReminder.nextTime(e, now);
    if (next == null) {
      return _s(
        '配置的提醒时刻都已经过去，系统里没有排上任何闹钟，所以不会响。'
            '把提醒时刻改到今天之后，或者把目标日期改到未来，才会重新排期。',
        'Every configured reminder time has passed, so nothing is scheduled and nothing will ring. '
            'Move the reminder time to later today, or move the target date into the future, '
            'to schedule again.',
      );
    }
    if (!CountdownEngine.sameDay(next, now)) {
      return _s(
        '今天是 ${CountdownEngine.hourMinuteText(e.remindHour, e.remindMinute)} 提醒，'
            '这个时刻已经过了，所以今天不会再响；最近一次在 ${CountdownEngine.dateTimeTextWithClock(next)}。',
        'Today’s reminder is at ${CountdownEngine.hourMinuteText(e.remindHour, e.remindMinute)}, '
            'which has already passed, so nothing rings today. The next one is at '
            '${CountdownEngine.dateTimeTextWithClock(next)}.',
      );
    }
    return _s(
      '到点由系统发通知（精确闹钟，可能差几十秒）。下面「系统检查」会读出手机上的真实状态，'
          '哪一项被关掉就点对应的按钮去开。',
      'The system posts the notification at the scheduled time (an exact alarm, accurate to '
          'within a few dozen seconds). The system check below reads the real state of the phone; '
          'if something is off, use the matching button to turn it on.',
    );
  }

  bool get _healthBad {
    final Map<String, Object?>? h = _health;
    if (h == null) return false;
    if (h['notificationsEnabled'] != true) return true;
    final int importance = (h['channelImportance'] as num?)?.toInt() ?? -1;
    if (importance >= 0 && importance < 4) return true;
    if (h['channelSound'] == false && h['channelVibration'] == false) return true;
    if (h['canExact'] == false) return true;
    return false;
  }

  /// 「系统检查」这一行：把真机上可能挡住通知的几项逐条读出来
  String _healthText() {
    final Map<String, Object?>? h = _health;
    if (h == null) return _s('读不到原生状态，点「重新检查」', 'Cannot read native status; tap check again');
    final List<String> problems = <String>[];
    if (h['notificationsEnabled'] != true) {
      problems.add(_s('通知未授权或被关闭', 'Notifications are not allowed or are turned off'));
    }
    final int importance = (h['channelImportance'] as num?)?.toInt() ?? -1;
    if (importance >= 0 && importance < 4) {
      problems.add(_s('「倒计时提醒」通道被降级，不弹横幅', 'The countdown reminder channel is lowered, so no banner appears'));
    }
    if (h['channelSound'] == false && h['channelVibration'] == false) {
      problems.add(_s('「倒计时提醒」通道静音，无声音无震动', 'The countdown reminder channel is silent: no sound, no vibration'));
    }
    if (h['canExact'] == false) {
      problems.add(_s('「闹钟与提醒」未允许，会晚几分钟', 'Alarms and reminders are not allowed, so it may run a few minutes late'));
    }
    if (problems.isNotEmpty) return problems.join(_s('；', '; '));
    final int count = (h['alarmCount'] as num?)?.toInt() ?? 0;
    if (count == 0) return _s('权限正常；系统里当前没有已排闹钟', 'Permissions look fine; no alarms are scheduled');
    final int nearest = (h['nearestAt'] as num?)?.toInt() ?? 0;
    if (nearest <= 0) return _s('权限正常；已排 $count 条', 'Permissions look fine; $count scheduled');
    final DateTime at = DateTime.fromMillisecondsSinceEpoch(nearest);
    return _s(
      '权限正常；已排 $count 条，最近 ${CountdownEngine.dateTimeTextWithClock(at)}',
      'Permissions look fine; $count scheduled, next at ${CountdownEngine.dateTimeTextWithClock(at)}',
    );
  }

  /// 机型是否属于「划掉后台就冻结进程」那类（小米 / 红米 / OPPO / vivo / 华为等）
  bool get _aggressiveRom => _health?['aggressiveRom'] == true;

  String get _romName => '${_health?['romName'] ?? ''}'.trim();

  bool get _backgroundBad => _health?['batteryUnrestricted'] == false;

  /// 「后台限制」这一行：电池优化是否已豁免，没豁免时划掉任务就会被系统停掉
  String _backgroundText() {
    final Map<String, Object?>? h = _health;
    if (h == null) return _s('读不到原生状态，点「重新检查」', 'Cannot read native status; tap check again');
    if (h['batteryUnrestricted'] == false) {
      return _s('未豁免电池优化，划掉任务后会被冻结', 'Not exempt from battery optimisation; swiping the app away freezes it');
    }
    return _s('已豁免电池优化', 'Exempt from battery optimisation');
  }

  Future<void> _openEdit(CountdownEvent e) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CountdownEditPage(event: e)));
    await _loadHealth();
  }

  Future<void> _moreAction(CountdownEvent e, String action) async {
    if (action == 'archive') {
      await _store.setArchived(e.id, true);
      await CountdownReminder.sync(_store);
      if (!mounted) return;
      Navigator.of(context).maybePop();
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(_s('删除这条？', 'Delete this entry?')),
        content: Text(
          _en
              ? '“${titleLabel(e.title)}” will disappear from the list, and its reminder and widget entry will be cleared.'
              : '「${e.title}」会从列表里消失，提醒与小组件同步清掉。',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_s('取消', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_s('删除', 'Delete'), style: TextStyle(color: paletteOf(context).danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.remove(e.id);
    await CountdownReminder.sync(_store);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _openShareCard(CountdownEvent e) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => _ShareCardDialog(event: e, store: _store),
    );
  }
}

/// 分享卡片：先在对话框里预览，点「分享」时把这块 320×420 的画布截成 PNG
class _ShareCardDialog extends StatefulWidget {
  const _ShareCardDialog({required this.event, required this.store});

  final CountdownEvent event;
  final CountdownStore store;

  @override
  State<_ShareCardDialog> createState() => _ShareCardDialogState();
}

class _ShareCardDialogState extends State<_ShareCardDialog> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final RenderRepaintBoundary? boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final Uint8List bytes = data.buffer.asUint8List();
      final bool ok = await CountdownExport.shareCard(
        bytes,
        title: _en ? '${titleLabel(widget.event.title)} · Countdown' : '${widget.event.title}·倒计时',
      );
      if (!mounted) return;
      if (ok) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CountdownEvent e = widget.event;
    final DateTime now = DateTime.now();
    final CountdownCategory cat = widget.store.categoryOf(e.categoryId);
    final CountdownMode mode = CountdownEngine.effectiveMode(e, now);
    final int days = CountdownEngine.signedDays(e, now);
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      content: SingleChildScrollView(
        child: RepaintBoundary(
          key: _cardKey,
          child: Container(
            width: 320,
            height: 420,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: const Color(0xFFF8F9FF), borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: cat.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(categoryNameLabel(cat.name), style: TextStyle(fontSize: 12, color: cat.color)),
                    ),
                    const Spacer(),
                    Text(mode.label, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  titleLabel(e.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF14161C),
                  ),
                ),
                const Spacer(),
                Text(
                  '${days.abs()}',
                  style: TextStyle(
                    fontSize: 84,
                    height: 1,
                    letterSpacing: -2,
                    fontWeight: FontWeight.w700,
                    color: cat.color,
                  ),
                ),
                Text(
                  mode == CountdownMode.countdown
                      ? _s('天后到来', 'days to go')
                      : _s('天前发生', 'days ago'),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF5A6070)),
                ),
                const SizedBox(height: 16),
                Text(
                  '${CountdownEngine.dateTextOf(e.target)} ${CountdownEngine.weekdayLabel(e.target)}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF14161C)),
                ),
                const SizedBox(height: 4),
                Text(
                  <String>[
                    if (LunarHelper.label(e.target).isNotEmpty) LunarHelper.label(e.target),
                    if (LunarHelper.holidayName(e.target).isNotEmpty) LunarHelper.holidayName(e.target),
                    if (e.repeat != CountdownRepeat.none) e.repeat.label,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A8F9C)),
                ),
                const Spacer(),
                Text(
                  _s('寻烬工具箱 · 倒计时与纪念日', 'Xunji Toolbox · Countdowns'),
                  style: const TextStyle(fontSize: 11, color: Color(0xFF8A8F9C)),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(_s('关闭', 'Close'))),
        FilledButton(
          key: const ValueKey<String>('cd_share_confirm'),
          onPressed: _busy ? null : _share,
          child: Text(_busy ? _s('生成中…', 'Generating…') : _s('分享', 'Share')),
        ),
      ],
    );
  }
}
