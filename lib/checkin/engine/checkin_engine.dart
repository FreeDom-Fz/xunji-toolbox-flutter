import '../../i18n/app_language.dart';
import '../models/checkin_models.dart';

/// 打卡的日期与连续天数计算。
///
/// 连续天数按“日历天”算，不按 24 小时算：今天没打但昨天打了，连续天数
/// 仍然保留到今晚结束；一旦断掉，就从最近一次打卡重新数。
class CheckInEngine {
  CheckInEngine._();

  static const int maxHabits = 200;
  static const int maxDaysPerHabit = 5000;

  static CheckInStats stats(CheckInHabit habit, DateTime now) {
    final DateTime today = checkInDayOnly(now);
    final int current = currentStreak(habit.days, today);
    final int longest = longestStreak(habit.days);
    return CheckInStats(
      current: current,
      longest: longest,
      total: habit.days.length,
      thisMonth: monthCount(habit.days, today.year, today.month),
    );
  }

  /// 以今天为终点：今天没打、但昨天打了，连续天数仍按昨天算。
  static int currentStreak(Set<String> days, DateTime now) {
    DateTime cursor = checkInDayOnly(now);
    if (!days.contains(checkInDayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(checkInDayKey(cursor))) return 0;
    }
    int count = 0;
    while (days.contains(checkInDayKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  static int longestStreak(Set<String> days) {
    if (days.isEmpty) return 0;
    final List<DateTime> sorted = <DateTime>[
      for (final String key in days)
        if (checkInParseDay(key) != null) checkInParseDay(key)!,
    ]..sort();
    int best = 0;
    int run = 0;
    DateTime? prev;
    for (final DateTime day in sorted) {
      bool consecutive = false;
      if (prev != null) {
        final int gap = DateTime.utc(
          day.year,
          day.month,
          day.day,
        ).difference(DateTime.utc(prev.year, prev.month, prev.day)).inDays;
        consecutive = gap == 1;
      }
      run = consecutive ? run + 1 : 1;
      if (run > best) best = run;
      prev = day;
    }
    return best;
  }

  static int monthCount(Set<String> days, int year, int month) {
    int count = 0;
    for (final String key in days) {
      final DateTime? day = checkInParseDay(key);
      if (day != null && day.year == year && day.month == month) count++;
    }
    return count;
  }

  /// 月历按周一开头，返回当月第一天之前要空出的格数。
  static int leadingBlanks(DateTime month) => DateTime(month.year, month.month, 1).weekday - 1;

  static int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

  static DateTime monthOf(DateTime day) => DateTime(day.year, day.month);

  static DateTime addMonths(DateTime month, int delta) => DateTime(month.year, month.month + delta);

  static bool sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

  static bool isFutureDay(DateTime day, DateTime now) => checkInDayOnly(day).isAfter(checkInDayOnly(now));

  static const List<String> _enMonths = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String monthTitle(DateTime month) =>
      LanguageStore.instance.isEnglish
          ? '${_enMonths[month.month - 1]} ${month.year}'
          : '${month.year} 年 ${month.month} 月';
}
