import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../models/checkin_models.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 打卡页专用的两个强调色：连续用暖金，达成用品牌蓝。
/// 只服务这个模块，不写进全局主题，避免换肤时把全站带成两种色相。
const Color checkInGold = Color(0xFFFFB557);
const Color checkInGoldDeep = Color(0xFFF59E0B);

Color checkInGoldText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? checkInGoldDeep : const Color(0xFFB45309);

/// 圆环进度：今天完成了几项、本月完成率都用它，数字放在环心。
class CheckInProgressRing extends StatelessWidget {
  const CheckInProgressRing({
    super.key,
    required this.progress,
    required this.child,
    this.size = 96,
    this.strokeWidth = 8,
    this.color,
    this.trackColor,
  });

  final double progress;
  final Widget child;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Color ringColor = color ?? palette.brandBlue;
    final Color track = trackColor ?? palette.cardStroke;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(progress: value, color: ringColor, track: track, strokeWidth: strokeWidth),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.color, required this.track, required this.strokeWidth});

  final double progress;
  final Color color;
  final Color track;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Rect.fromCircle(center: size.center(Offset.zero), radius: (size.shortestSide - strokeWidth) / 2);
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, base);

    if (progress <= 0) return;
    final Paint arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.track != track ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 最近 7 天的小圆点：蓝色是打过，空心是没打，今天用金色描边。
class CheckInWeekDots extends StatelessWidget {
  const CheckInWeekDots({super.key, required this.habit, required this.now, this.dotSize = 7, this.gap = 6});

  final CheckInHabit habit;
  final DateTime now;
  final double dotSize;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime today = checkInDayOnly(now);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 6; i >= 0; i--)
          Padding(
            padding: EdgeInsets.only(right: i == 0 ? 0 : gap),
            child: _WeekDot(
              checked: habit.checkedOn(today.subtract(Duration(days: i))),
              today: i == 0,
              size: dotSize,
              active: palette.brandBlue,
              todayColor: checkInGold,
              missed: palette.textTertiary.withValues(alpha: 0.55),
            ),
          ),
      ],
    );
  }
}

class _WeekDot extends StatelessWidget {
  const _WeekDot({
    required this.checked,
    required this.today,
    required this.size,
    required this.active,
    required this.todayColor,
    required this.missed,
  });

  final bool checked;
  final bool today;
  final double size;
  final Color active;
  final Color todayColor;
  final Color missed;

  @override
  Widget build(BuildContext context) {
    final Color color = today && checked ? todayColor : active;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked ? color : Colors.transparent,
        border: checked ? null : Border.all(color: today ? todayColor.withValues(alpha: 0.8) : missed, width: 1),
        boxShadow: checked && today
            ? <BoxShadow>[BoxShadow(color: todayColor.withValues(alpha: 0.28), blurRadius: 8, spreadRadius: 1)]
            : null,
      ),
    );
  }
}

/// 四个连续里程碑：3 / 7 / 30 / 100 天。
/// 已达成填品牌蓝，下一个目标用金色描边，未达成只留图标。
class CheckInMilestones extends StatelessWidget {
  const CheckInMilestones({super.key, required this.longest});

  final int longest;

  static const List<int> goals = <int>[3, 7, 30, 100];

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int? next = goals.cast<int?>().firstWhere((int? goal) => goal! > longest, orElse: () => null);
    final int remain = next == null ? 0 : next - longest;
    final String nextText = next == null
        ? _s('全部达成', 'All reached')
        : (_en ? '$remain ${remain == 1 ? 'day' : 'days'} to go · ${next}d' : '再 $remain 天到 $next 天');
    final double progress = next == null ? 1 : (longest / next).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              _s('里程碑', 'Milestones'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
            ),
            const Spacer(),
            Text(
              nextText,
              style: TextStyle(fontSize: 11, color: next == null ? checkInGoldText(context) : palette.textTertiary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double value, Widget? _) {
              return LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: palette.cardStroke,
                valueColor: AlwaysStoppedAnimation<Color>(next == null ? checkInGold : palette.brandBlue),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            for (final int goal in goals)
              Expanded(
                child: _MilestoneBadge(goal: goal, achieved: longest >= goal, active: goal == next, palette: palette),
              ),
          ],
        ),
      ],
    );
  }
}

class _MilestoneBadge extends StatelessWidget {
  const _MilestoneBadge({required this.goal, required this.achieved, required this.active, required this.palette});

  final int goal;
  final bool achieved;
  final bool active;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final Color border = achieved
        ? palette.brandBlue
        : active
        ? checkInGold
        : palette.cardStroke;
    final Color iconColor = achieved
        ? palette.brandBlueDark
        : active
        ? checkInGoldText(context)
        : palette.textTertiary;

    return Column(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: achieved ? palette.brandBlue.withValues(alpha: 0.14) : Colors.transparent,
            border: Border.all(color: border, width: active ? 1.4 : 1),
          ),
          child: Icon(
            achieved
                ? Icons.check_rounded
                : active
                ? Icons.local_fire_department_rounded
                : Icons.lock_outline_rounded,
            size: 17,
            color: iconColor,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _en ? '${goal}d' : '$goal 天',
          style: TextStyle(
            fontSize: 10,
            fontWeight: achieved || active ? FontWeight.w600 : FontWeight.w400,
            color: achieved
                ? palette.brandBlueDark
                : active
                ? checkInGoldText(context)
                : palette.textTertiary,
          ),
        ),
      ],
    );
  }
}
