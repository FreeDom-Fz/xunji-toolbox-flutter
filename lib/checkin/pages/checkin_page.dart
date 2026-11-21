import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../checkin_router.dart';
import '../data/checkin_store.dart';
import '../engine/checkin_engine.dart';
import '../models/checkin_models.dart';
import 'checkin_editor.dart';
import 'checkin_icons.dart';
import 'checkin_widgets.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;
String _days(int n) => _en ? '$n ${n == 1 ? 'day' : 'days'}' : '$n 天';

class CheckInPage extends StatefulWidget {
  const CheckInPage({super.key});

  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> with WidgetsBindingObserver {
  final CheckInStore _store = CheckInStore.instance;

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
    // 跨过午夜再回到前台时，今日状态要重新算一次
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> _add() async {
    final CheckInDraft? draft = await showCheckInEditor(context);
    if (draft == null || !mounted) return;
    final CheckInHabit? habit = await _store.addHabit(
      name: draft.name,
      icon: draft.icon,
    );
    if (!mounted) return;
    if (habit == null) {
      _toast(_en ? 'Up to ${CheckInEngine.maxHabits} check-in items' : '最多 ${CheckInEngine.maxHabits} 个打卡项');
      return;
    }
    _toast(_en ? 'Created "${habit.name}"' : '已新建「${habit.name}」');
  }

  Future<void> _toggle(CheckInHabit habit, DateTime now) async {
    final bool? checked = await _store.toggleDay(habit.id, now);
    if (!mounted || checked == null) return;
    if (!checked) {
      HapticFeedback.selectionClick();
      _toast(_s('已取消打卡', 'Check-in undone'));
      return;
    }

    final CheckInHabit? after = _store.habitById(habit.id);
    final List<CheckInHabit> habits = _store.habits;
    final int done = habits.where((CheckInHabit h) => h.checkedOn(now)).length;
    final bool allDone = habits.isNotEmpty && done == habits.length;

    if (allDone) {
      HapticFeedback.heavyImpact();
      _toast(_s('今天全部完成', 'Everything done today'));
      return;
    }
    HapticFeedback.mediumImpact();
    if (after != null) {
      final int streak = CheckInEngine.stats(after, now).current;
      _toast(_en
          ? 'Streak: $streak ${streak == 1 ? 'day' : 'days'}'
          : '连续 $streak 天');
    }
  }

  void _toast(String text) {
    AppToast.show(context,
        SnackBar(
          content: Text(text),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime now = DateTime.now();

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _store,
          builder: (BuildContext context, _) {
            if (!_store.loaded) {
              return const Center(child: CircularProgressIndicator());
            }
            final List<CheckInHabit> habits = _store.habits;
            final List<CheckInStats> stats = <CheckInStats>[
              for (final CheckInHabit habit in habits)
                CheckInEngine.stats(habit, now),
            ];
            final int doneToday = habits
                .where((CheckInHabit h) => h.checkedOn(now))
                .length;
            final int maxCurrent = stats.fold(
              0,
              (int a, CheckInStats b) => a > b.current ? a : b.current,
            );
            final int maxLongest = stats.fold(
              0,
              (int a, CheckInStats b) => a > b.longest ? a : b.longest,
            );
            final int total = stats.fold(
              0,
              (int a, CheckInStats b) => a + b.total,
            );
            final int thisMonth = stats.fold(
              0,
              (int a, CheckInStats b) => a + b.thisMonth,
            );

            return Column(
              children: <Widget>[
                ModuleTopBar(
                  title: _s('打卡', 'Check-in'),
                  actions: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('checkin_add'),
                      onPressed: _add,
                      tooltip: _s('新建打卡项', 'New check-in item'),
                      icon: Icon(
                        Icons.add_rounded,
                        size: 22,
                        color: palette.textPrimary,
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
                  child: habits.isEmpty
                      ? _EmptyCheckIn(onAdd: _add)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                          children: <Widget>[
                            _TodayHero(
                              done: doneToday,
                              total: habits.length,
                              current: maxCurrent,
                              longest: maxLongest,
                              allTotal: total,
                              thisMonth: thisMonth,
                            ),
                            const SizedBox(height: 16),
                            for (final CheckInHabit habit in habits)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _HabitCard(
                                  habit: habit,
                                  now: now,
                                  onOpen: () => CheckInRouter.openDetail(
                                    context,
                                    habit.id,
                                  ),
                                  onToggle: () => _toggle(habit, now),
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

class _TodayHero extends StatelessWidget {
  const _TodayHero({
    required this.done,
    required this.total,
    required this.current,
    required this.longest,
    required this.allTotal,
    required this.thisMonth,
  });

  final int done;
  final int total;
  final int current;
  final int longest;
  final int allTotal;
  final int thisMonth;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool allDone = done == total;
    final Color top = Color.alphaBlend(
      palette.brandBlue.withValues(alpha: dark ? 0.30 : 0.18),
      palette.surfaceContainer,
    );
    final Color bottom = Color.alphaBlend(
      palette.brandBlue.withValues(alpha: dark ? 0.06 : 0.02),
      palette.surface,
    );
    final Color inner = dark
        ? palette.surface.withValues(alpha: 0.42)
        : Colors.white.withValues(alpha: 0.64);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[top, bottom],
        ),
        border: Border.all(
          color: palette.brandBlue.withValues(alpha: dark ? 0.34 : 0.22),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.brandBlue.withValues(alpha: dark ? 0.16 : 0.10),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -44,
            top: -70,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    palette.brandBlue.withValues(alpha: dark ? 0.22 : 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -54,
            bottom: -86,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    checkInGold.withValues(alpha: dark ? 0.12 : 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CheckInProgressRing(
                      size: 102,
                      strokeWidth: 9,
                      progress: total == 0 ? 0 : done / total,
                      color: allDone ? checkInGold : palette.brandBlue,
                      trackColor: palette.surface.withValues(
                        alpha: dark ? 0.18 : 0.52,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '$done / $total',
                            style: TextStyle(
                              fontSize: 22,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _s('今日', 'Today'),
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            allDone
                                ? _s('全部完成', 'All done')
                                : _en
                                    ? '${total - done} left'
                                    : '还差 ${total - done} 项',
                            style: TextStyle(
                              fontSize: 24,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.local_fire_department_rounded,
                                size: 15,
                                color: checkInGold,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                current > 0
                                    ? (_en
                                        ? 'Streak: $current ${current == 1 ? 'day' : 'days'}'
                                        : '连续 $current 天')
                                    : _s('从今天开始', 'Start today'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: current > 0
                                      ? checkInGoldText(context)
                                      : palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 11, 6, 10),
                  decoration: BoxDecoration(
                    color: inner,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: palette.cardStroke.withValues(
                        alpha: dark ? 0.55 : 0.35,
                      ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      _HeroStat(
                        icon: Icons.emoji_events_outlined,
                        value: _days(longest),
                        label: _s('最长', 'Longest'),
                        tint: checkInGoldText(context),
                        palette: palette,
                      ),
                      _HeroDivider(
                        color: palette.cardStroke.withValues(alpha: 0.6),
                      ),
                      _HeroStat(
                        icon: Icons.calendar_month_outlined,
                        value: _days(allTotal),
                        label: _s('累计', 'Total'),
                        tint: palette.brandBlueDark,
                        palette: palette,
                      ),
                      _HeroDivider(
                        color: palette.cardStroke.withValues(alpha: 0.6),
                      ),
                      _HeroStat(
                        icon: Icons.date_range_outlined,
                        value: _days(thisMonth),
                        label: _s('本月', 'This month'),
                        tint: palette.textSecondary,
                        palette: palette,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
    required this.palette,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tint;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 15, color: tint.withValues(alpha: 0.9)),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(fontSize: 9, color: palette.textTertiary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 30, color: color);
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    required this.habit,
    required this.now,
    required this.onOpen,
    required this.onToggle,
  });

  final CheckInHabit habit;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final CheckInStats stats = CheckInEngine.stats(habit, now);
    final bool checked = habit.checkedOn(now);

    return Container(
      key: ValueKey<String>('checkin_habit_${habit.id}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: checked
                ? palette.brandBlue.withValues(alpha: dark ? 0.14 : 0.10)
                : const Color(0x0F111827),
            blurRadius: checked ? 14 : 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: checked ? null : palette.surface,
          gradient: checked
              ? LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: <Color>[
                    palette.brandBlue.withValues(alpha: dark ? 0.20 : 0.13),
                    palette.surface,
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: checked
                ? palette.brandBlue.withValues(alpha: 0.34)
                : palette.cardStroke,
            width: checked ? 1.2 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 11),
              child: Row(
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: checked
                            ? <Color>[palette.brandBlue, palette.brandBlueDark]
                            : <Color>[
                                palette.brandBlue.withValues(alpha: 0.15),
                                palette.brandBlue.withValues(alpha: 0.05),
                              ],
                      ),
                    ),
                    child: Icon(
                      checkInIconOf(habit.icon),
                      size: 23,
                      color: checked ? Colors.white : palette.brandBlueDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          habit.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 13,
                              color: checkInGold,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              _en
                                  ? 'Streak: ${stats.current} ${stats.current == 1 ? 'day' : 'days'}'
                                  : '连续 ${stats.current} 天',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: stats.current > 0
                                    ? checkInGoldText(context)
                                    : palette.textSecondary,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Container(
                                width: 2.5,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: palette.textTertiary.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              _en
                                  ? 'Total: ${stats.total} ${stats.total == 1 ? 'day' : 'days'}'
                                  : '累计 ${stats.total} 天',
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textTertiary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        CheckInWeekDots(
                          habit: habit,
                          now: now,
                          dotSize: 6,
                          gap: 5,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CheckButton(
                    checked: checked,
                    onTap: onToggle,
                    key: ValueKey<String>('checkin_toggle_${habit.id}'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckButton extends StatefulWidget {
  const _CheckButton({required this.checked, required this.onTap, super.key});

  final bool checked;
  final VoidCallback onTap;

  @override
  State<_CheckButton> createState() => _CheckButtonState();
}

class _CheckButtonState extends State<_CheckButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(covariant _CheckButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.checked && !oldWidget.checked) _burst.forward(from: 0);
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Semantics(
      button: true,
      label: widget.checked
          ? _s('取消今天的打卡', 'Undo today\'s check-in')
          : _s('打卡', 'Check in'),
      child: TweenAnimationBuilder<double>(
        key: ValueKey<bool>(widget.checked),
        tween: Tween<double>(begin: widget.checked ? 0.74 : 1, end: 1),
        duration: const Duration(milliseconds: 430),
        curve: Curves.elasticOut,
        builder: (BuildContext context, double scale, Widget? child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: AnimatedBuilder(
          animation: _burst,
          builder: (BuildContext context, Widget? child) {
            final double t = _burst.value;
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: <Widget>[
                if (t > 0 && t < 1)
                  Opacity(
                    opacity: 1 - t,
                    child: Transform.scale(
                      scale: 1 + t * 0.9,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: checkInGold.withValues(alpha: 0.8),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: widget.onTap,
                    customBorder: const CircleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.checked ? null : palette.surfaceContainer,
                        gradient: widget.checked
                            ? LinearGradient(
                                colors: <Color>[
                                  palette.brandBlue,
                                  palette.brandBlueDark,
                                ],
                              )
                            : null,
                        border: widget.checked
                            ? null
                            : Border.all(color: palette.cardStroke),
                        boxShadow: widget.checked
                            ? <BoxShadow>[
                                BoxShadow(
                                  color: palette.brandBlue.withValues(
                                    alpha: 0.32,
                                  ),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Icon(
                        widget.checked
                            ? Icons.check_rounded
                            : Icons.check_outlined,
                        size: 21,
                        color: widget.checked
                            ? Colors.white
                            : palette.textTertiary,
                      ),
                    ),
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

class _EmptyCheckIn extends StatelessWidget {
  const _EmptyCheckIn({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 144,
          height: 144,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: 144,
                height: 144,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.brandBlue.withValues(alpha: 0.14),
                    width: 1,
                  ),
                ),
              ),
              Container(
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      palette.brandBlue.withValues(alpha: dark ? 0.16 : 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[palette.brandBlue, palette.brandBlueDark],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: palette.brandBlue.withValues(alpha: 0.28),
                      blurRadius: 20,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
              Positioned(
                right: 30,
                top: 30,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: checkInGold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _s('还没有打卡项', 'No check-in items yet'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _s('新建一个，今天就能打', 'Create one and start today'),
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 72),
          child: ModuleActionButton(
            key: const ValueKey<String>('checkin_empty_add'),
            onTap: onAdd,
            label: _s('新建打卡项', 'New check-in item'),
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }
}
