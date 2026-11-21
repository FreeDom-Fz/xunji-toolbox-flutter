import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/simple_sheet.dart';
import '../data/countdown_lunar.dart';
import '../data/countdown_store.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import '../services/countdown_reminder.dart';
import '../widgets/countdown_widgets.dart';
import 'countdown_detail_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 新建 / 编辑：一页搞定日期、模式、重复、分类、提醒与两个计数开关
class CountdownEditPage extends StatefulWidget {
  const CountdownEditPage({super.key, this.event});

  final CountdownEvent? event;

  @override
  State<CountdownEditPage> createState() => _CountdownEditPageState();
}

class _CountdownEditPageState extends State<CountdownEditPage> {
  final CountdownStore _store = CountdownStore.instance;

  late final TextEditingController _titleCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _daysCtrl;

  late DateTime _date;
  late TimeOfDay _time;
  late bool _hasTime;
  late CountdownMode _mode;
  late CountdownRepeat _repeat;
  late bool _inclusive;
  late bool _workday;
  late String _categoryId;
  late bool _remindBefore;
  late bool _remindOnDay;
  late int _hour;
  late int _minute;

  bool get _isNew => widget.event == null;

  @override
  void initState() {
    super.initState();
    final CountdownEvent? e = widget.event;
    final DateTime now = DateTime.now();
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _date =
        e?.target ??
        DateTime(now.year, now.month, now.day).add(const Duration(days: 7));
    _time = TimeOfDay(hour: e?.target.hour ?? 0, minute: e?.target.minute ?? 0);
    _hasTime = e?.hasTime ?? false;
    _mode = e?.mode ?? CountdownMode.countdown;
    _repeat = e?.repeat ?? CountdownRepeat.none;
    _inclusive = e?.inclusiveDay ?? false;
    _workday = e?.workdayMode ?? false;
    _categoryId = e?.categoryId ?? 'life';
    _remindBefore = (e?.remindBeforeDays ?? -1) >= 0;
    _remindOnDay = e?.remindOnDay ?? false;
    final int initialDays = e?.remindBeforeDays ?? 3;
    _daysCtrl = TextEditingController(
      text: '${initialDays >= 0 ? initialDays : 3}',
    );
    _hour = e?.remindHour ?? 9;
    _minute = e?.remindMinute ?? 0;
    if (!_store.loaded) unawaited(_store.load());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            CountdownTopBar(
              title: _isNew ? _s('新建条目', 'New entry') : _s('编辑条目', 'Edit entry'),
              actions: <Widget>[
                TextButton(
                  key: const ValueKey<String>('cd_save'),
                  onPressed: _save,
                  child: Text(
                    _s('保存', 'Save'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.brandBlueDark,
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                children: <Widget>[
                  CountdownSectionTitle(_s('名称', 'Name')),
                  CountdownCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: TextField(
                      key: const ValueKey<String>('cd_field_title'),
                      controller: _titleCtrl,
                      cursorColor: palette.brandBlue,
                      maxLength: 30,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _s('例如：妈妈的生日', "e.g. Mom's birthday"),
                        border: InputBorder.none,
                        counterText: '',
                        hintStyle: TextStyle(
                          fontSize: 15,
                          color: palette.textTertiary,
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),

                  CountdownSectionTitle(_s('模式', 'Mode')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      CountdownChip(
                        key: const ValueKey<String>('cd_mode_countdown'),
                        label: _s('倒计时（未来）', 'Countdown (future)'),
                        selected: _mode == CountdownMode.countdown,
                        onTap: () =>
                            setState(() => _mode = CountdownMode.countdown),
                      ),
                      CountdownChip(
                        key: const ValueKey<String>('cd_mode_countup'),
                        label: _s('正计时（过去）', 'Count up (past)'),
                        selected: _mode == CountdownMode.countUp,
                        onTap: () =>
                            setState(() => _mode = CountdownMode.countUp),
                      ),
                    ],
                  ),

                  CountdownSectionTitle(_s('日期', 'Date')),
                  CountdownCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                    child: Column(
                      children: <Widget>[
                        InkWell(
                          key: const ValueKey<String>('cd_pick_date'),
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: <Widget>[
                                Text(
                                  _s('目标日期', 'Target date'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${CountdownEngine.dateTextOf(_date)} ${CountdownEngine.weekdayLabel(_date)}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                  color: palette.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(height: 1, color: palette.cardStroke),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _hasTime
                                    ? _s(
                                        '具体时间 ${CountdownEngine.hourMinuteText(_time.hour, _time.minute)}',
                                        'At ${CountdownEngine.hourMinuteText(_time.hour, _time.minute)}',
                                      )
                                    : _s('不限时间（按自然日算）', 'No time, count by day'),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            if (_hasTime)
                              TextButton(
                                key: const ValueKey<String>('cd_pick_time'),
                                onPressed: _pickTime,
                                style: TextButton.styleFrom(
                                  foregroundColor: palette.brandBlueDark,
                                  minimumSize: const Size(0, 34),
                                ),
                                child: Text(
                                  _s('改时间', 'Change'),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            Switch(
                              key: const ValueKey<String>('cd_has_time'),
                              value: _hasTime,
                              onChanged: (bool v) =>
                                  setState(() => _hasTime = v),
                            ),
                          ],
                        ),
                        if (LunarHelper.label(_date).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                LunarHelper.label(_date),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textTertiary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  if (_modeMismatchNote != null)
                    Padding(
                      key: const ValueKey<String>('cd_mode_hint'),
                      padding: const EdgeInsets.only(top: 8),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _modeMismatchNote!,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: Color(0xFF8A5A00),
                              ),
                            ),
                            Wrap(
                              spacing: 4,
                              children: <Widget>[
                                TextButton(
                                  key: const ValueKey<String>(
                                    'cd_hint_fix_mode',
                                  ),
                                  onPressed: () => setState(() {
                                    _mode = _mode == CountdownMode.countdown
                                        ? CountdownMode.countUp
                                        : CountdownMode.countdown;
                                  }),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF1F5FA8),
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: Text(
                                    _mode == CountdownMode.countdown
                                        ? _s('改成正计时', 'Switch to count-up')
                                        : _s('改成倒计时', 'Switch to countdown'),
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                TextButton(
                                  key: const ValueKey<String>(
                                    'cd_hint_fix_repeat',
                                  ),
                                  onPressed: () => setState(
                                    () => _repeat = CountdownRepeat.everyYear,
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF1F5FA8),
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: Text(
                                    _s('改成每年重复', 'Repeat yearly'),
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                  CountdownSectionTitle(_s('重复', 'Repeat')),
                  Row(
                    children: <Widget>[
                      CountdownSelectPill(
                        key: const ValueKey<String>('cd_repeat_open'),
                        label: _repeat.label,
                        onTap: _openRepeatSheet,
                      ),
                    ],
                  ),
                  if (_repeat == CountdownRepeat.lunarYear)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _s(
                          '按农历同月同日推算：闰月生日在平年落到同号平月，农历小月没有 30 日时自动落到 29。',
                          'Follows the same lunar month and day each year. A leap-month birthday falls back to '
                              'the regular month in ordinary years, and a 30th day in a short lunar month '
                              'becomes the 29th.',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.6,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),

                  CountdownSectionTitle(_s('分类', 'Category')),
                  Wrap(
                    // 五颗分类胶囊带色点后比原来宽一点，间距 8 → 6 才排得进一行
                    spacing: 6,
                    runSpacing: 8,
                    children: _store.categories.map((CountdownCategory c) {
                      return CountdownChip(
                        key: ValueKey<String>('cd_cat_${c.id}'),
                        label: categoryNameLabel(c.name),
                        accent: c.color,
                        selected: _categoryId == c.id,
                        onTap: () => setState(() => _categoryId = c.id),
                      );
                    }).toList(),
                  ),

                  CountdownSectionTitle(_s('计数口径', 'Counting')),
                  CountdownCard(
                    padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
                    child: Column(
                      children: <Widget>[
                        _switchRow(
                          key: 'cd_inclusive',
                          palette: palette,
                          title: _s('含当天', 'Include the day'),
                          subtitle: _s(
                            '生日当天就算满一年；关掉则当天显示 0 天',
                            'The birthday counts as a full year on the day itself; off shows 0 days that day',
                          ),
                          value: _inclusive,
                          onChanged: (bool v) => setState(() => _inclusive = v),
                        ),
                        Container(height: 1, color: palette.cardStroke),
                        _switchRow(
                          key: 'cd_workday',
                          palette: palette,
                          title: _s('按工作日显示', 'Count workdays'),
                          subtitle: _s(
                            '排除周末与法定节假日，含调休上班日',
                            'Skips weekends and public holidays, counts make-up workdays',
                          ),
                          value: _workday,
                          onChanged: (bool v) => setState(() => _workday = v),
                        ),
                      ],
                    ),
                  ),

                  CountdownSectionTitle(_s('提醒', 'Reminders')),
                  CountdownCard(
                    padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
                    child: Column(
                      children: <Widget>[
                        _switchRow(
                          key: 'cd_remind_before',
                          palette: palette,
                          title: _s('提前提醒', 'Advance reminder'),
                          subtitle: _s(
                            '在目标日前 N 天的提醒时刻响',
                            'Rings the chosen number of days before the target date, at the reminder time',
                          ),
                          value: _remindBefore,
                          onChanged: (bool v) =>
                              setState(() => _remindBefore = v),
                        ),
                        if (_remindBefore)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: 8,
                              bottom: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Text(
                                      _s('提前', 'Remind'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 64,
                                      child: TextField(
                                        key: const ValueKey<String>(
                                          'cd_remind_days',
                                        ),
                                        controller: _daysCtrl,
                                        keyboardType: TextInputType.number,
                                        textAlign: TextAlign.center,
                                        inputFormatters: <TextInputFormatter>[
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: palette.textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          filled: true,
                                          fillColor:
                                              palette.surfaceContainer,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                vertical: 8,
                                              ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _s('天', 'days before'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    _s('0 表示当天', '0 means the same day'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: palette.textTertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(height: 1, color: palette.cardStroke),
                        _switchRow(
                          key: 'cd_remind_onday',
                          palette: palette,
                          title: _s('当天提醒', 'Reminder on the day'),
                          subtitle: _s(
                            '目标日当天按下面的时刻提醒',
                            'Rings on the target date at the time below',
                          ),
                          value: _remindOnDay,
                          onChanged: (bool v) =>
                              setState(() => _remindOnDay = v),
                        ),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _s('提醒时刻', 'Reminder time'),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                            TextButton(
                              key: const ValueKey<String>(
                                'cd_pick_remind_time',
                              ),
                              onPressed: _pickRemindTime,
                              style: TextButton.styleFrom(
                                foregroundColor: palette.brandBlueDark,
                                minimumSize: const Size(0, 34),
                              ),
                              child: Text(
                                CountdownEngine.hourMinuteText(_hour, _minute),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                        Text(
                          _s(
                            '选择器是 12 小时制：中午 12:00 要选「下午 12:00」，'
                                '选「上午 12:00」是午夜零点（显示为「凌晨 0:00」）。',
                            'The picker uses a 12-hour clock: noon is 12:00 PM, while 12:00 AM is midnight.',
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_reminderHint != null)
                    Padding(
                      key: const ValueKey<String>('cd_reminder_hint'),
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _reminderHint!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: Color(0xFF8A5A00),
                        ),
                      ),
                    ),

                  CountdownSectionTitle(_s('备注', 'Note')),
                  CountdownCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: TextField(
                      key: const ValueKey<String>('cd_field_note'),
                      controller: _noteCtrl,
                      cursorColor: palette.brandBlue,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 120,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: palette.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _s('可选：地点、礼物清单、还款金额……', 'Optional: place, gift list, amount due…'),
                        border: InputBorder.none,
                        counterStyle: TextStyle(
                          fontSize: 10,
                          color: palette.textTertiary,
                        ),
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _s(
                      '提醒依赖系统通知权限；如果之前拒绝过，请到系统设置里给「寻烬工具箱」打开通知。',
                      'Reminders need notification permission. If you denied it before, turn notifications '
                          'on for Xunji Toolbox in system settings.',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: palette.textTertiary,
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

  Widget _switchRow({
    required String key,
    required AppPalette palette,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(fontSize: 14, color: palette.textPrimary),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Switch(key: ValueKey<String>(key), value: value, onChanged: onChanged),
      ],
    );
  }

  /// 模式与日期打架时的提示文案；不打架返回 null
  /// 重复规则用下拉胶囊打开，七项排成一个底部选择。
  ///
  /// 原来七颗胶囊平铺在页面上，「每年农历」必被挤到第二行，换行后整块不齐；
  /// 六组胶囊叠在一起也把「日期 / 分类 / 计数口径」这些真正要看的项压没了。
  Future<void> _openRepeatSheet() async {
    final CountdownRepeat? picked = await showAppSheet<CountdownRepeat>(
      context,
      title: _s('多久重复一次', 'How often it repeats'),
      children: <Widget>[
        for (final CountdownRepeat r in CountdownRepeat.values)
          SheetRow(
            key: ValueKey<String>('cd_repeat_${r.name}'),
            title: r.label,
            checked: _repeat == r,
            showChevron: false,
            onTap: () => Navigator.of(context).pop(r),
          ),
      ],
    );
    if (picked != null && mounted) setState(() => _repeat = picked);
  }

  ///
  /// 不重复的条目只有一个日期，日期在未来就该是倒计时、已经过去就该是正计时，
  /// 硬凑在一起会算出「还剩 -30 天」这种自相矛盾的数，所以在保存前拦住。
  String? get _modeMismatchNote {
    if (_repeat != CountdownRepeat.none) return null;
    final int diff = CountdownEngine.dayDiff(
      CountdownEngine.dateOnly(DateTime.now()),
      CountdownEngine.dateOnly(_date),
    );
    if (_mode == CountdownMode.countdown && diff < 0) {
      return _s(
        '这天已经过去 ${-diff} 天了，倒计时只能指向今天或之后。'
            '记生日、纪念日可以改成正计时，或改成每年重复。',
        'That date is ${-diff} days in the past, and a countdown can only point to today or later. '
            'For birthdays and anniversaries, switch to count-up or repeat yearly.',
      );
    }
    if (_mode == CountdownMode.countUp && diff > 0) {
      return _s(
        '这天还没到（还有 $diff 天），正计时只能记已经过去的日期。'
            '想等它到来请改成倒计时。',
        'That date is $diff days away, and count-up can only record past dates. '
            'Switch to countdown if you want to wait for it.',
      );
    }
    return null;
  }

  int get _modeMismatchDays => CountdownEngine.dayDiff(
    CountdownEngine.dateOnly(DateTime.now()),
    CountdownEngine.dateOnly(_date),
  );

  /// 提醒时刻落在今天但已经过去时的提示；不会响就该当场说
  String? get _reminderHint {
    if (!_remindOnDay && !_remindBefore) return null;
    final DateTime now = DateTime.now();
    if (!CountdownEngine.sameDay(_date, now)) return null;
    final DateTime configured = DateTime(
      now.year,
      now.month,
      now.day,
      _hour,
      _minute,
    );
    if (!configured.isBefore(now)) return null;
    return _s(
      '今天 ${CountdownEngine.hourMinuteText(_hour, _minute)} 已经过了，今天的提醒排不上，'
          '要等下一次目标日才会响。想今天就收到，把提醒时刻改到现在之后。',
      'It is already past ${CountdownEngine.hourMinuteText(_hour, _minute)} today, so no reminder '
          'can be scheduled for today; it will ring on the next target date. To get one today, '
          'set the reminder time to later today.',
    );
  }

  /// 保存前的拦截框：返回 'mode'（改模式）/ 'repeat'（改成每年）/ null（回去改日期）
  Future<String?> _askModeMismatch(int diff) async {
    final bool past = _mode == CountdownMode.countdown;
    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(
          past ? _s('这天已经过去了', 'That date has passed') : _s('这天还没到', 'That date is still ahead'),
        ),
        content: Text(
          past
              ? _s(
                  '${CountdownEngine.dateTextOf(_date)} 已经过去 ${-diff} 天，'
                      '倒计时只能指向今天或之后的日期。\n\n'
                      '生日、纪念日这类每年都会回来的日期，建议改成「每年重复」；'
                      '只记这一次的话可以改成正计时。',
                  '${CountdownEngine.dateTextOf(_date)} was ${-diff} days ago, and a countdown can only '
                      'point to today or a later date.\n\n'
                      'For dates that come back every year, such as birthdays and anniversaries, '
                      'switch to yearly repeat; for a one-off date, switch to count-up.',
                )
              : _s(
                  '${CountdownEngine.dateTextOf(_date)} 还有 $diff 天，'
                      '正计时只能记已经过去的日期。想等它到来请改成倒计时。',
                  '${CountdownEngine.dateTextOf(_date)} is $diff days away, and count-up can only '
                      'record past dates. Switch to countdown if you want to wait for it.',
                ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: Text(_s('改日期', 'Change the date')),
          ),
          if (past)
            TextButton(
              key: const ValueKey<String>('cd_fix_repeat'),
              onPressed: () => Navigator.of(dialogContext).pop('repeat'),
              child: Text(_s('改成每年重复', 'Repeat yearly')),
            ),
          FilledButton(
            key: const ValueKey<String>('cd_fix_mode'),
            onPressed: () => Navigator.of(dialogContext).pop('mode'),
            child: Text(past ? _s('改成正计时', 'Switch to count-up') : _s('改成倒计时', 'Switch to countdown')),
          ),
        ],
      ),
    );
    return choice;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 120),
      lastDate: DateTime(now.year + 200),
    );
    if (picked == null) return;
    setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked == null) return;
    setState(() {
      _time = picked;
      _hour = picked.hour;
      _minute = picked.minute;
    });
  }

  Future<void> _pickRemindTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked == null) return;
    setState(() {
      _hour = picked.hour;
      _minute = picked.minute;
    });
  }

  Future<void> _save() async {
    final String title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      AppToast.show(context,
        SnackBar(
          content: Text(_s('先给条目起个名字', 'Give this entry a name first')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final int beforeDays = int.tryParse(_daysCtrl.text.trim()) ?? 3;
    if (_remindBefore && (beforeDays < 0 || beforeDays > 365)) {
      AppToast.show(context,
        SnackBar(
          content: Text(_s('提前天数写 0–365 之间', 'Advance days must be between 0 and 365')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_repeat == CountdownRepeat.none) {
      final int diff = _modeMismatchDays;
      final bool pastCountdown = _mode == CountdownMode.countdown && diff < 0;
      final bool futureCountUp = _mode == CountdownMode.countUp && diff > 0;
      if (pastCountdown || futureCountUp) {
        final String? choice = await _askModeMismatch(diff);
        if (!mounted) return;
        if (choice == 'mode') {
          _mode = pastCountdown
              ? CountdownMode.countUp
              : CountdownMode.countdown;
        } else if (choice == 'repeat') {
          _repeat = CountdownRepeat.everyYear;
        } else {
          return;
        }
      }
    }
    final DateTime target = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _hasTime ? _time.hour : 0,
      _hasTime ? _time.minute : 0,
    );
    final CountdownEvent base =
        widget.event ??
        CountdownEvent(
          id: 'cd_${DateTime.now().microsecondsSinceEpoch}',
          title: title,
          target: target,
          createdAt: DateTime.now(),
        );
    final CountdownEvent saved = base.copyWith(
      title: title,
      target: target,
      note: _noteCtrl.text.trim(),
      hasTime: _hasTime,
      mode: _mode,
      repeat: _repeat,
      categoryId: _categoryId,
      archived: false,
      remindBeforeDays: _remindBefore ? beforeDays : -1,
      remindOnDay: _remindOnDay,
      remindHour: _hour,
      remindMinute: _minute,
      inclusiveDay: _inclusive,
      workdayMode: _workday,
    );
    await _store.upsert(saved);
    // 闹钟与小组件在后台对齐，不阻塞「保存」的跳转
    unawaited(CountdownReminder.sync(_store));
    if (!mounted) return;
    if (_isNew) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => CountdownDetailPage(eventId: saved.id),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }
}
