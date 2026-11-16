import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../widgets/module_ui.dart';
import '../data/checkin_store.dart';
import '../engine/checkin_engine.dart';
import '../models/checkin_models.dart';
import 'checkin_editor.dart';
import 'checkin_icons.dart';
import 'checkin_widgets.dart';

class CheckInDetailPage extends StatefulWidget {
  const CheckInDetailPage({super.key, required this.habitId});

  final String habitId;

  @override
  State<CheckInDetailPage> createState() => _CheckInDetailPageState();
}

class _CheckInDetailPageState extends State<CheckInDetailPage> with WidgetsBindingObserver {
  final CheckInStore _store = CheckInStore.instance;
  late DateTime _month = CheckInEngine.monthOf(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> _edit(CheckInHabit habit) async {
    final CheckInDraft? draft = await showCheckInEditor(context, habit: habit);
    if (draft == null || !mounted) return;
    final bool ok = await _store.updateHabit(habit.id, name: draft.name, icon: draft.icon);
    if (!mounted) return;
    if (ok) _toast('已保存');
  }

  Future<void> _delete(CheckInHabit habit) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('删除「${habit.name}」？'),
        content: const Text('这个打卡项和它的全部记录都会删除，不能撤销。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: paletteOf(ctx).danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _store.deleteHabit(habit.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _toggle(CheckInHabit habit, DateTime day) async {
    final bool? checked = await _store.toggleDay(habit.id, day);
    if (!mounted || checked == null) return;
    checked ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick();
    _toast(checked ? '已补上 ${day.month} 月 ${day.day} 日' : '已取消 ${day.month} 月 ${day.day} 日');
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(milliseconds: 1400)));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _store,
          builder: (BuildContext context, _) {
            final CheckInHabit? habit = _store.habitById(widget.habitId);
            if (!_store.loaded) return const Center(child: CircularProgressIndicator());
            if (habit == null) {
              return Column(
                children: <Widget>[
                  const ModuleTopBar(title: '打卡'),
                  const Expanded(
                    child: ModuleEmpty(icon: Icons.task_alt_rounded, title: '这个打卡项不在了', hint: '可能已经被删除'),
                  ),
                ],
              );
            }
            final DateTime now = DateTime.now();
            final CheckInStats stats = CheckInEngine.stats(habit, now);
            final int monthCount = CheckInEngine.monthCount(habit.days, _month.year, _month.month);
            final bool currentMonth = CheckInEngine.sameMonth(_month, now);
            final int monthElapsed = currentMonth ? now.day : CheckInEngine.daysInMonth(_month);
            final double monthProgress = monthElapsed == 0 ? 0 : (monthCount / monthElapsed).clamp(0.0, 1.0);

            return Column(
              children: <Widget>[
                ModuleTopBar(
                  title: habit.name,
                  actions: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('checkin_edit'),
                      onPressed: () => _edit(habit),
                      tooltip: '编辑',
                      icon: Icon(Icons.edit_outlined, size: 20, color: palette.textSecondary),
                      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      key: const ValueKey<String>('checkin_delete'),
                      onPressed: () => _delete(habit),
                      tooltip: '删除',
                      icon: Icon(Icons.delete_outline_rounded, size: 20, color: palette.textSecondary),
                      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    children: <Widget>[
                      _DetailHero(habit: habit, stats: stats, now: now),
                      const SizedBox(height: 14),
                      ModuleCard(
                        padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
                        child: Row(
                          children: <Widget>[
                            _Stat(
                              icon: Icons.local_fire_department_rounded,
                              tint: checkInGold,
                              label: '连续',
                              value: '${stats.current} 天',
                            ),
                            _Divider(color: palette.cardStroke),
                            _Stat(
                              icon: Icons.emoji_events_outlined,
                              tint: palette.brandBlueDark,
                              label: '最长',
                              value: '${stats.longest} 天',
                            ),
                            _Divider(color: palette.cardStroke),
                            _Stat(
                              icon: Icons.calendar_month_outlined,
                              tint: palette.textSecondary,
                              label: '累计',
                              value: '${stats.total} 天',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ModuleCard(child: CheckInMilestones(longest: stats.longest)),
                      const SizedBox(height: 14),
                      ModuleCard(
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                IconButton(
                                  key: const ValueKey<String>('checkin_prev_month'),
                                  onPressed: () => setState(() => _month = CheckInEngine.addMonths(_month, -1)),
                                  icon: Icon(Icons.chevron_left_rounded, size: 22, color: palette.textSecondary),
                                  constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                                  padding: EdgeInsets.zero,
                                ),
                                Expanded(
                                  child: Text(
                                    CheckInEngine.monthTitle(_month),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const ValueKey<String>('checkin_next_month'),
                                  onPressed: CheckInEngine.sameMonth(_month, now)
                                      ? null
                                      : () => setState(() => _month = CheckInEngine.addMonths(_month, 1)),
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    size: 22,
                                    color: CheckInEngine.sameMonth(_month, now)
                                        ? palette.textTertiary.withValues(alpha: 0.4)
                                        : palette.textSecondary,
                                  ),
                                  constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                                  padding: EdgeInsets.zero,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: <Widget>[
                                for (final String label in const <String>['一', '二', '三', '四', '五', '六', '日'])
                                  Expanded(
                                    child: Center(
                                      child: Text(label, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            _Calendar(
                              habit: habit,
                              month: _month,
                              now: now,
                              onTapDay: (DateTime day) => _toggle(habit, day),
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: monthProgress,
                                minHeight: 4,
                                backgroundColor: palette.cardStroke,
                                valueColor: AlwaysStoppedAnimation<Color>(palette.brandBlue),
                              ),
                            ),
                            const SizedBox(height: 9),
                            Row(
                              children: <Widget>[
                                Text(
                                  currentMonth ? '本月 $monthCount 天' : '${_month.month} 月 $monthCount 天',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                Text('点日期补卡或取消', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                              ],
                            ),
                          ],
                        ),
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
}

class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.habit, required this.stats, required this.now});

  final CheckInHabit habit;
  final CheckInStats stats;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color top = Color.alphaBlend(
      palette.brandBlue.withValues(alpha: dark ? 0.28 : 0.16),
      palette.surfaceContainer,
    );
    final Color bottom = Color.alphaBlend(checkInGold.withValues(alpha: dark ? 0.05 : 0.03), palette.surface);

    final Widget number = Text(
      '${stats.current}',
      style: const TextStyle(fontSize: 50, height: 1, fontWeight: FontWeight.w800, color: Colors.white),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: <Color>[top, bottom]),
        border: Border.all(color: palette.brandBlue.withValues(alpha: dark ? 0.32 : 0.20)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.brandBlue.withValues(alpha: dark ? 0.14 : 0.08),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -18,
            top: -26,
            child: Icon(
              Icons.local_fire_department_rounded,
              size: 138,
              color: checkInGold.withValues(alpha: dark ? 0.09 : 0.12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('当前连续', style: TextStyle(fontSize: 11, color: palette.textSecondary)),
                          const SizedBox(height: 5),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (Rect bounds) => LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: stats.current > 0
                                      ? <Color>[palette.brandBlueDark, checkInGoldText(context)]
                                      : <Color>[palette.textTertiary, palette.textSecondary],
                                ).createShader(bounds),
                                child: number,
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 6, bottom: 7),
                                child: Text(
                                  '天',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            stats.current > 0 ? '最长 ${stats.longest} 天 · 累计 ${stats.total} 天' : '今天打一次就开始',
                            style: TextStyle(fontSize: 12, color: palette.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: checkInGold.withValues(alpha: dark ? 0.13 : 0.12),
                        border: Border.all(color: checkInGold.withValues(alpha: 0.38)),
                      ),
                      child: Icon(checkInIconOf(habit.icon), size: 29, color: checkInGoldText(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    CheckInWeekDots(habit: habit, now: now, dotSize: 8, gap: 7),
                    const Spacer(),
                    Text('最近 7 天', style: TextStyle(fontSize: 10, color: palette.textTertiary)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.habit, required this.month, required this.now, required this.onTapDay});

  final CheckInHabit habit;
  final DateTime month;
  final DateTime now;
  final ValueChanged<DateTime> onTapDay;

  @override
  Widget build(BuildContext context) {
    final int blanks = CheckInEngine.leadingBlanks(month);
    final int days = CheckInEngine.daysInMonth(month);

    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 3,
      crossAxisSpacing: 3,
      childAspectRatio: 1.25,
      children: <Widget>[
        for (int i = 0; i < blanks; i++) const SizedBox.shrink(),
        for (int d = 1; d <= days; d++)
          _DayCell(
            day: DateTime(month.year, month.month, d),
            checked: habit.checkedOn(DateTime(month.year, month.month, d)),
            today: checkInDayKey(DateTime(month.year, month.month, d)) == checkInDayKey(now),
            future: CheckInEngine.isFutureDay(DateTime(month.year, month.month, d), now),
            onTap: onTapDay,
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.checked,
    required this.today,
    required this.future,
    required this.onTap,
  });

  final DateTime day;
  final bool checked;
  final bool today;
  final bool future;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = checked
        ? Colors.white
        : future
        ? palette.textTertiary.withValues(alpha: 0.42)
        : (today ? palette.brandBlueDark : palette.textPrimary);

    return Center(
      child: SizedBox(
        width: 38,
        height: 38,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            if (today)
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: checked ? checkInGold : palette.brandBlue, width: 1.2),
                ),
              ),
            Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                key: ValueKey<String>('checkin_day_${checkInDayKey(day)}'),
                onTap: future ? null : () => onTap(day),
                customBorder: const CircleBorder(),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: checked
                        ? LinearGradient(colors: <Color>[palette.brandBlue, palette.brandBlueDark])
                        : null,
                    color: checked ? null : Colors.transparent,
                    boxShadow: checked
                        ? <BoxShadow>[
                            BoxShadow(color: palette.brandBlue.withValues(alpha: dark ? 0.24 : 0.18), blurRadius: 8),
                          ]
                        : null,
                  ),
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: checked || today ? FontWeight.w600 : FontWeight.w400,
                      color: textColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.tint, required this.label, required this.value});

  final IconData icon;
  final Color tint;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Expanded(
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 14, color: tint.withValues(alpha: 0.9)),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: color);
  }
}
