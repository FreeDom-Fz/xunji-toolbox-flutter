import '../../i18n/app_language.dart';
import '../models/work_models.dart';

/// 工时与工资的纯函数：算时长、算钱、按月汇总、格式化
///
/// 全部静态方法、不碰存储与 UI，方便单元测试直接钉住边界
/// （跨零点、休息扣减、两段分别取整、不足一分钟的舍入）。
class WorkEngine {
  WorkEngine._();

  /// 一个班次的净工作时长（分钟），等于正常工时 + 加班工时
  static int minutesOf(WorkShift shift) => shift.normalMinutes + shift.overtimeMinutes;

  static bool crossesMidnight(WorkShift shift) {
    final int? start = shift.startMinute;
    final int? end = shift.endMinute;
    return start != null && end != null && end < start;
  }

  /// 一个班次的工资（分）：正常段与加班段分别乘各自时薪、分别取整后相加。
  static int payCents(WorkShift shift) {
    final int normalPay = (shift.normalMinutes * shift.normalHourlyCents) ~/ 60;
    final int overtimePay = (shift.overtimeMinutes * shift.overtimeHourlyCents) ~/ 60;
    return normalPay + overtimePay;
  }

  static bool inMonth(WorkShift shift, DateTime month) =>
      shift.day.year == month.year && shift.day.month == month.month;

  static List<WorkShift> ofMonth(List<WorkShift> all, DateTime month) {
    final List<WorkShift> out = all.where((WorkShift s) => inMonth(s, month)).toList()
      ..sort((WorkShift a, WorkShift b) {
        final int d = a.day.compareTo(b.day);
        return d != 0 ? d : (a.startMinute ?? 24 * 60).compareTo(b.startMinute ?? 24 * 60);
      });
    return out;
  }

  static WorkMonthSummary summarize(List<WorkShift> all, DateTime month) {
    int minutes = 0;
    int pay = 0;
    int overtime = 0;
    int count = 0;
    for (final WorkShift s in all) {
      if (!inMonth(s, month)) continue;
      count++;
      minutes += minutesOf(s);
      pay += payCents(s);
      overtime += s.overtimeMinutes;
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
      final List<WorkShift> list = e.value
        ..sort((WorkShift a, WorkShift b) {
          final int byStart = (a.startMinute ?? 24 * 60).compareTo(b.startMinute ?? 24 * 60);
          return byStart != 0 ? byStart : a.id.compareTo(b.id);
        });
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
    final String prefix = nextDay
        ? (LanguageStore.instance.isEnglish ? 'Next day ' : '次日 ')
        : '';
    return '$prefix$h:$mm';
  }

  /// 班次的时间段文案：旧数据有上下班时刻时显示 `18:00 – 次日 06:00`；
  /// 新数据没有时刻时显示 `正常 8 小时 + 加班 2 小时`。
  static String spanText(WorkShift shift) {
    final int? start = shift.startMinute;
    final int? end = shift.endMinute;
    if (start != null && end != null) {
      return '${hhmm(start)} – ${hhmm(end, nextDay: crossesMidnight(shift))}';
    }
    return workloadText(shift.normalMinutes, shift.overtimeMinutes);
  }

  /// 正常段与加班段的工时文案
  static String workloadText(int normalMinutes, int overtimeMinutes) {
    final bool en = LanguageStore.instance.isEnglish;
    final List<String> parts = <String>[];
    if (normalMinutes > 0) {
      parts.add('${en ? 'Regular' : '正常'} ${durationText(normalMinutes)}');
    }
    if (overtimeMinutes > 0) {
      parts.add('${en ? 'Overtime' : '加班'} ${durationText(overtimeMinutes)}');
    }
    return parts.isEmpty ? (en ? '0 min' : '0 分钟') : parts.join(' + ');
  }

  /// 分钟 → `8 小时 30 分` / `45 分钟` / `0 分钟`
  static String durationText(int minutes) {
    final bool en = LanguageStore.instance.isEnglish;
    if (minutes <= 0) return en ? '0 min' : '0 分钟';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    if (h == 0) return en ? '$m min' : '$m 分钟';
    if (m == 0) return en ? '$h h' : '$h 小时';
    return en ? '$h h $m min' : '$h 小时 $m 分';
  }

  /// 「本月」→ 当月第一天（时不分秒清零）
  static DateTime monthOnly(DateTime d) => DateTime(d.year, d.month);

  static DateTime shiftMonth(DateTime month, int delta) => DateTime(month.year, month.month + delta);

  static String monthLabel(DateTime month) => LanguageStore.instance.isEnglish
      ? '${_monthsEn[month.month - 1]} ${month.year}'
      : '${month.year} 年 ${month.month} 月';

  /// 日期 → `Nov 20` / `11 月 20 日`
  static String dayLabel(DateTime d) => LanguageStore.instance.isEnglish
      ? '${_monthsEn[d.month - 1]} ${d.day}'
      : '${d.month} 月 ${d.day} 日';

  static const List<String> _monthsEn = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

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
    if (LanguageStore.instance.isEnglish) {
      const List<String> en = <String>[
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ];
      return en[day.weekday - 1];
    }
    return names[day.weekday - 1];
  }
}
