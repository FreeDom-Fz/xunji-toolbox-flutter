import '../models/work_models.dart';

/// 工时与工资的纯函数：算时长、算钱、按月汇总、格式化
///
/// 全部静态方法、不碰存储与 UI，方便单元测试直接钉住边界
/// （跨零点、休息扣减、加班倍率、不足一分钟的舍入）。
class WorkEngine {
  WorkEngine._();

  /// 一个班次的净工作时长（分钟）
  ///
  /// 下班时刻 ≤ 上班时刻表示跨零点（例：18:00–06:00 是 12 小时），
  /// 但「完全相同」按 0 分钟算，避免手滑把上班下班填成同一时刻后凭空多出一天工资。
  static int minutesOf(WorkShift shift) {
    int span = shift.endMinute - shift.startMinute;
    if (span < 0) span += 24 * 60;
    final int net = span - shift.breakMinutes;
    return net < 0 ? 0 : net;
  }

  static bool crossesMidnight(WorkShift shift) => shift.endMinute < shift.startMinute;

  /// 一个班次的工资（分）：时长 × 时薪，加班再乘倍率
  static int payCents(WorkShift shift, {required int overtimePercent}) {
    final int minutes = minutesOf(shift);
    if (minutes <= 0) return 0;
    final int base = (minutes * shift.hourlyCents) ~/ 60;
    if (shift.kind == ShiftKind.overtime) {
      return (base * overtimePercent) ~/ 100;
    }
    return base;
  }

  static bool inMonth(WorkShift shift, DateTime month) =>
      shift.day.year == month.year && shift.day.month == month.month;

  static List<WorkShift> ofMonth(List<WorkShift> all, DateTime month) {
    final List<WorkShift> out = all.where((WorkShift s) => inMonth(s, month)).toList()
      ..sort((WorkShift a, WorkShift b) {
        final int d = a.day.compareTo(b.day);
        return d != 0 ? d : a.startMinute.compareTo(b.startMinute);
      });
    return out;
  }

  static WorkMonthSummary summarize(List<WorkShift> all, DateTime month, {required int overtimePercent}) {
    int minutes = 0;
    int pay = 0;
    int overtime = 0;
    int count = 0;
    for (final WorkShift s in all) {
      if (!inMonth(s, month)) continue;
      count++;
      minutes += minutesOf(s);
      pay += payCents(s, overtimePercent: overtimePercent);
      if (s.kind == ShiftKind.overtime) overtime += minutesOf(s);
    }
    return WorkMonthSummary(shiftCount: count, workMinutes: minutes, payCents: pay, overtimeMinutes: overtime);
  }

  /// 按日期归组（同一天多个班次并在一组），日期降序（最近的在上）
  static List<WorkDayGroup> groupByDay(List<WorkShift> shifts) {
    final Map<String, List<WorkShift>> map = <String, List<WorkShift>>{};
    for (final WorkShift s in shifts) {
      final String key = dateKey(s.day);
      map.putIfAbsent(key, () => <WorkShift>[]).add(s);
    }
    final List<WorkDayGroup> groups = <WorkDayGroup>[];
    for (final MapEntry<String, List<WorkShift>> e in map.entries) {
      final List<WorkShift> list = e.value..sort((WorkShift a, WorkShift b) => a.startMinute.compareTo(b.startMinute));
      groups.add(WorkDayGroup(day: list.first.day, shifts: list));
    }
    groups.sort((WorkDayGroup a, WorkDayGroup b) => b.day.compareTo(a.day));
    return groups;
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 分钟 → `08:05`；跨零点的下班时间前面带「次日」
  static String hhmm(int minutes, {bool nextDay = false}) {
    final int m = minutes % (24 * 60);
    final String h = (m ~/ 60).toString().padLeft(2, '0');
    final String mm = (m % 60).toString().padLeft(2, '0');
    return '${nextDay ? '次日 ' : ''}$h:$mm';
  }

  /// 班次的时间段文案：`18:00 – 次日 06:00`
  static String spanText(WorkShift shift) =>
      '${hhmm(shift.startMinute)} – '
      '${hhmm(shift.endMinute, nextDay: crossesMidnight(shift))}';

  /// 分钟 → `8 小时 30 分` / `45 分钟` / `0 分钟`
  static String durationText(int minutes) {
    if (minutes <= 0) return '0 分钟';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    if (h == 0) return '$m 分钟';
    if (m == 0) return '$h 小时';
    return '$h 小时 $m 分';
  }

  /// 「本月」→ 当月第一天（时不分秒清零）
  static DateTime monthOnly(DateTime d) => DateTime(d.year, d.month);

  static DateTime shiftMonth(DateTime month, int delta) => DateTime(month.year, month.month + delta);

  static String monthLabel(DateTime month) => '${month.year} 年 ${month.month} 月';

  static int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;
}

/// 一天的班次集合
class WorkDayGroup {
  const WorkDayGroup({required this.day, required this.shifts});

  final DateTime day;
  final List<WorkShift> shifts;

  int get minutes => shifts.fold(0, (int a, WorkShift s) => a + WorkEngine.minutesOf(s));

  String get weekdayLabel {
    const List<String> names = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return names[day.weekday - 1];
  }
}
