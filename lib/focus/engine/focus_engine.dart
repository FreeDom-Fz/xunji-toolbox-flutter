import '../../i18n/app_language.dart';
import '../models/focus_models.dart';

/// 专注统计的纯函数：当日 / 本周 / 连续天数 / 按科目汇总
class FocusEngine {
  FocusEngine._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static List<FocusSession> ofDay(List<FocusSession> all, DateTime day) {
    final DateTime d = dateOnly(day);
    return all.where((FocusSession s) => sameDay(s.day, d)).toList()
      ..sort((FocusSession a, FocusSession b) => b.startedAt.compareTo(a.startedAt));
  }

  /// 本周（周一为第一天）的起点
  static DateTime weekStart(DateTime any) {
    final DateTime d = dateOnly(any);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  static List<FocusSession> ofWeek(List<FocusSession> all, DateTime any) {
    final DateTime start = weekStart(any);
    final DateTime end = start.add(const Duration(days: 7));
    return all.where((FocusSession s) {
      final DateTime d = dateOnly(s.startedAt);
      return !d.isBefore(start) && d.isBefore(end);
    }).toList();
  }

  static int totalMinutes(List<FocusSession> sessions) => sessions.fold(0, (int a, FocusSession s) => a + s.minutes);

  /// 连续有记录的天数：从今天往回数，遇到没记录的一天就停
  static int streakDays(List<FocusSession> all, DateTime now) {
    final Map<String, bool> days = <String, bool>{};
    for (final FocusSession s in all) {
      days['${s.day.year}-${s.day.month}-${s.day.day}'] = true;
    }
    int streak = 0;
    DateTime cursor = dateOnly(now);
    while (true) {
      final String key = '${cursor.year}-${cursor.month}-${cursor.day}';
      if (days[key] != true) break;
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static Map<FocusSubject, int> bySubject(List<FocusSession> sessions) {
    final Map<FocusSubject, int> out = <FocusSubject, int>{};
    for (final FocusSession s in sessions) {
      out[s.subject] = (out[s.subject] ?? 0) + s.minutes;
    }
    return out;
  }

  /// 最近 N 天每天的总分钟（含今天，按日期升序），用于柱状图
  static List<(DateTime, int)> lastDays(List<FocusSession> all, DateTime now, int days) {
    final DateTime today = dateOnly(now);
    final List<(DateTime, int)> out = <(DateTime, int)>[];
    for (int i = days - 1; i >= 0; i--) {
      final DateTime d = today.subtract(Duration(days: i));
      final int minutes = totalMinutes(ofDay(all, d));
      out.add((d, minutes));
    }
    return out;
  }

  /// 分钟 → `2 小时 15 分` / `45 分钟`
  static String durationText(int minutes) {
    final bool en = LanguageStore.instance.isEnglish;
    if (minutes <= 0) return en ? '0 min' : '0 分钟';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    if (h == 0) return en ? '$m min' : '$m 分钟';
    if (m == 0) return en ? '$h h' : '$h 小时';
    return en ? '$h h $m min' : '$h 小时 $m 分';
  }

  /// 秒 → `25:00`
  static String clockText(int seconds) {
    final int s = seconds < 0 ? 0 : seconds;
    final String mm = (s ~/ 60).toString().padLeft(2, '0');
    final String ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}
