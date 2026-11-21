import '../../i18n/app_language.dart';
import '../data/countdown_lunar.dart';
import '../models/countdown_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 英文里 1 与复数分开写
String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

/// 一天里的时长拆分（按日历算，不是按 30 天/月凑）
class CountdownDuration {
  const CountdownDuration({
    required this.years,
    required this.months,
    required this.days,
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.totalDays,
  });

  final int years;
  final int months;
  final int days;
  final int hours;
  final int minutes;
  final int seconds;

  /// 总天数（按日期差算，不看时分）
  final int totalDays;

  bool get isEmpty => totalDays == 0 && hours == 0 && minutes == 0 && seconds == 0;

  /// 「1 年 2 个月 3 天 4 小时 5 分 6 秒」，为 0 的段不写
  String get text {
    if (_en) {
      final List<String> parts = <String>[];
      if (years > 0) parts.add(_count(years, 'year', 'years'));
      if (months > 0) parts.add(_count(months, 'month', 'months'));
      if (days > 0) parts.add(_count(days, 'day', 'days'));
      if (hours > 0) parts.add(_count(hours, 'hour', 'hours'));
      if (minutes > 0) parts.add(_count(minutes, 'minute', 'minutes'));
      if (seconds > 0) parts.add(_count(seconds, 'second', 'seconds'));
      if (parts.isEmpty) return 'Today';
      return parts.join(' ');
    }
    final List<String> parts = <String>[];
    if (years > 0) parts.add('$years 年');
    if (months > 0) parts.add('$months 个月');
    if (days > 0) parts.add('$days 天');
    if (hours > 0) parts.add('$hours 小时');
    if (minutes > 0) parts.add('$minutes 分');
    if (seconds > 0) parts.add('$seconds 秒');
    if (parts.isEmpty) return '就是今天';
    return parts.join(' ');
  }
}

/// 倒计时的全部日期算术：放这里而不是页面里，页面只负责显示
///
/// 时间一律按**本机时区**算；比较天数时把两端归零到「当天 0 点」，避免
/// 23:59 与 00:01 被算成两天（跨夏令时的地区也不会因为 23/25 小时出错，
/// 因为用的是本地日历差而不是毫秒差）。
class CountdownEngine {
  CountdownEngine._();

  static DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// 两个日期相差几天（to - from，可负）
  static int dayDiff(DateTime from, DateTime to) {
    final DateTime a = dateOnly(from);
    final DateTime b = dateOnly(to);
    return b.difference(a).inDays;
  }

  static int _clampDay(int year, int month, int day) {
    final int last = DateTime(year, month + 1, 0).day;
    return day > last ? last : day;
  }

  static DateTime _addMonths(DateTime base, int months) {
    final int year = base.year + (base.month - 1 + months) ~/ 12;
    final int month = (base.month - 1 + months) % 12 + 1;
    return DateTime(year, month, _clampDay(year, month, base.day));
  }

  /// 下一次（含今天）发生的日期；不重复的事件直接返回原始目标日期
  static DateTime occurrenceOnOrAfter(CountdownEvent e, DateTime now) {
    final DateTime today = dateOnly(now);
    final DateTime target = dateOnly(e.target);
    switch (e.repeat) {
      case CountdownRepeat.none:
        return e.target;
      case CountdownRepeat.everyDay:
        return e.hasTime && now.isAfter(_timeOn(today, e)) ? today.add(const Duration(days: 1)) : today;
      case CountdownRepeat.everyWeek:
        int delta = target.weekday - today.weekday;
        if (delta < 0) delta += 7;
        if (delta == 0 && e.hasTime && now.isAfter(_timeOn(today, e))) delta = 7;
        return today.add(Duration(days: delta));
      case CountdownRepeat.everyMonth:
        DateTime candidate = DateTime(today.year, today.month, _clampDay(today.year, today.month, target.day));
        if (candidate.isBefore(today)) candidate = _addMonths(today, 1);
        if (sameDay(candidate, today) && e.hasTime && now.isAfter(_timeOn(candidate, e))) {
          candidate = _addMonths(candidate, 1);
        }
        return candidate;
      case CountdownRepeat.everyYear:
        DateTime candidate = DateTime(today.year, target.month, _clampDay(today.year, target.month, target.day));
        if (candidate.isBefore(today)) {
          candidate = DateTime(today.year + 1, target.month, _clampDay(today.year + 1, target.month, target.day));
        }
        if (sameDay(candidate, today) && e.hasTime && now.isAfter(_timeOn(candidate, e))) {
          candidate = DateTime(
            candidate.year + 1,
            target.month,
            _clampDay(candidate.year + 1, target.month, target.day),
          );
        }
        return candidate;
      case CountdownRepeat.lunarYear:
        final ({int month, int day, bool leap})? md = LunarHelper.monthDay(e.target);
        if (md == null) return e.target;
        final DateTime? next = LunarHelper.nextOccurrence(month: md.month, day: md.day, from: now);
        return next ?? e.target;
    }
  }

  /// 已过去的最近一次（正计时重复事件用）
  static DateTime? lastOccurrenceBefore(CountdownEvent e, DateTime now) {
    if (!e.repeating) return e.target.isBefore(now) ? e.target : null;
    final DateTime today = dateOnly(now);
    switch (e.repeat) {
      case CountdownRepeat.none:
        return e.target;
      case CountdownRepeat.everyDay:
        return today.subtract(const Duration(days: 1));
      case CountdownRepeat.everyWeek:
        int delta = today.weekday - e.target.weekday;
        if (delta < 0) delta += 7;
        if (delta == 0) delta = 7;
        return today.subtract(Duration(days: delta));
      case CountdownRepeat.everyMonth:
        DateTime candidate = DateTime(today.year, today.month, _clampDay(today.year, today.month, e.target.day));
        if (!candidate.isBefore(today)) candidate = _addMonths(today, -1);
        return candidate;
      case CountdownRepeat.everyYear:
        DateTime candidate = DateTime(today.year, e.target.month, _clampDay(today.year, e.target.month, e.target.day));
        if (!candidate.isBefore(today)) {
          candidate = DateTime(today.year - 1, e.target.month, _clampDay(today.year - 1, e.target.month, e.target.day));
        }
        return candidate;
      case CountdownRepeat.lunarYear:
        final ({int month, int day, bool leap})? md = LunarHelper.monthDay(e.target);
        if (md == null) return null;
        DateTime? best;
        for (int y = today.year; y >= today.year - 2; y--) {
          final DateTime? solar = LunarHelper.solarOf(year: y, month: md.month, day: md.day);
          if (solar == null) continue;
          if (solar.isBefore(today)) {
            best = solar;
            break;
          }
        }
        return best;
    }
  }

  static DateTime _timeOn(DateTime day, CountdownEvent e) =>
      DateTime(day.year, day.month, day.day, e.hasTime ? e.target.hour : 0, e.hasTime ? e.target.minute : 0);

  static const List<String> _weekdays = <String>['一', '二', '三', '四', '五', '六', '日'];
  static const List<String> _weekdaysEn = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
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

  static String weekdayLabel(DateTime t) =>
      _en ? _weekdaysEn[t.weekday - 1] : '周${_weekdays[t.weekday - 1]}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String dateTextOf(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';

  static String monthDayText(DateTime t) =>
      _en ? '${_monthsEn[t.month - 1]} ${t.day}' : '${t.month} 月 ${t.day} 日';

  static String timeText(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

  /// 12 小时制 + 中文时段的写法：0:00 写「凌晨 0:00」、12:00 写「中午 12:00」、17:00 写「下午 5:00」
  ///
  /// 用来消掉「时间选择器显示上午 12、页面却显示 0:00」这种同一时刻两种写法的混淆：
  /// 选择器里的「上午 12:00」是午夜零点，中午必须选「下午 12:00」（= 12:00）。
  static String hourMinuteText(int hour, int minute) {
    final int h = hour % 24;
    if (_en) {
      final int shown = h % 12 == 0 ? 12 : h % 12;
      return '$shown:${_two(minute)} ${h < 12 ? 'AM' : 'PM'}';
    }
    final String period = h < 5
        ? '凌晨'
        : h < 8
        ? '早晨'
        : h < 12
        ? '上午'
        : h == 12
        ? '中午'
        : h < 18
        ? '下午'
        : h < 23
        ? '晚上'
        : '深夜';
    final int shown = h == 0 ? 0 : (h % 12 == 0 ? 12 : h % 12);
    return '$period $shown:${_two(minute)}';
  }

  static String timeOfDayText(DateTime t) => hourMinuteText(t.hour, t.minute);

  /// 带时段写法的完整时间（提醒排期用；零点也要写出时间，不能只剩日期）
  static String dateTimeTextWithClock(DateTime t) => '${dateTextOf(t)} ${hourMinuteText(t.hour, t.minute)}';

  /// 带时分的完整文本
  static String dateTimeText(DateTime t) =>
      t.hour == 0 && t.minute == 0 ? dateTextOf(t) : '${dateTextOf(t)} ${timeText(t)}';

  /// 距离下一次还有多少天（0 = 今天）
  static int daysUntilNext(CountdownEvent e, DateTime now) {
    final DateTime next = dateOnly(occurrenceOnOrAfter(e, now));
    final int days = dayDiff(dateOnly(now), next);
    return e.inclusiveDay ? days + 1 : days;
  }

  /// 已经过去多少天（从最近一次发生算）
  static int daysSinceLast(CountdownEvent e, DateTime now) {
    final DateTime base = lastOccurrenceBefore(e, now) ?? e.target;
    final int days = dayDiff(base, dateOnly(now));
    return e.inclusiveDay ? days + 1 : days;
  }

  /// 实际的展示模式
  ///
  /// 不重复的条目只有一个日期，日期在未来就是倒计时、已经过去就是正计时，
  /// 存下来的 mode 只是用户的意图；两者打架时一律按日期算，不撒谎。
  /// 重复条目（每天 / 每周 / 每月 / 每年 / 农历）永远有「下一次」，模式是
  /// 用户选的展示偏好，原样返回。
  static CountdownMode effectiveMode(CountdownEvent e, DateTime now) {
    if (e.repeating) return e.mode;
    final int diff = dayDiff(dateOnly(now), dateOnly(e.target));
    if (diff > 0) return CountdownMode.countdown;
    if (diff < 0) return CountdownMode.countUp;
    return e.mode;
  }

  /// 按实际展示模式算出的天数：正数 = 还要等几天，负数 = 已过去几天
  static int signedDays(CountdownEvent e, DateTime now) =>
      effectiveMode(e, now) == CountdownMode.countdown ? daysUntilNext(e, now) : daysSinceLast(e, now);

  /// 首页卡片 / 小组件要的一句话：还剩 3 天 / 已过 12 天 / 就是今天
  static String headline(CountdownEvent e, DateTime now) {
    final CountdownMode mode = effectiveMode(e, now);
    final int days = signedDays(e, now);
    if (_en) {
      if (days == 0) return 'Today';
      final String unit = e.workdayMode ? 'workday' : 'day';
      final String units = e.workdayMode ? 'workdays' : 'days';
      if (days < 0) return _count(-days, '$unit past', '$units past');
      return mode == CountdownMode.countdown
          ? _count(days, '$unit left', '$units left')
          : _count(days, '$unit elapsed', '$units elapsed');
    }
    if (days == 0) return '就是今天';
    final String unit = e.workdayMode ? '个工作日' : '天';
    // 兜底：真正走到负数（例如跨时区的边界）也按「已过」说，不写成「还有」
    if (days < 0) return '已过 ${-days} $unit';
    return mode == CountdownMode.countdown ? '还剩 $days $unit' : '已过 $days $unit';
  }

  /// 大号数字（不带单位），负数表示已在过去
  static int bigNumber(CountdownEvent e, DateTime now) => signedDays(e, now);

  /// 按「工作日」数还剩多少天（排除周末与法定节假日，含调休上班日）
  static int workdaysUntil(CountdownEvent e, DateTime now) {
    final DateTime next = dateOnly(occurrenceOnOrAfter(e, now));
    return workdaysBetween(dateOnly(now), next, inclusiveEnd: true);
  }

  /// 已过去的工作日数
  static int workdaysSince(CountdownEvent e, DateTime now) {
    final DateTime base = dateOnly(lastOccurrenceBefore(e, now) ?? e.target);
    return workdaysBetween(base, dateOnly(now), inclusiveStart: true);
  }

  /// 两个日期之间的工作日数量
  ///
  /// 规则：周六周日不算；法定节假日不算；**调休上班日算**（`Holiday.isWork()`）。
  /// 数据来自 `lunar` 包内的法定节假日表（2001 年底至 2027 年国庆），
  /// 表格之外的年份按「只排除周末」处理。
  static int workdaysBetween(DateTime start, DateTime end, {bool inclusiveStart = false, bool inclusiveEnd = false}) {
    DateTime a = dateOnly(start);
    DateTime b = dateOnly(end);
    if (b.isBefore(a)) {
      final DateTime t = a;
      a = b;
      b = t;
    }
    int count = 0;
    DateTime cursor = a;
    while (!cursor.isAfter(b)) {
      bool inRange = true;
      if (sameDay(cursor, a) && !inclusiveStart) inRange = false;
      if (sameDay(cursor, b) && !inclusiveEnd) inRange = false;
      if (inRange && isWorkday(cursor)) count++;
      cursor = cursor.add(const Duration(days: 1));
    }
    return count;
  }

  /// 某一天是不是工作日
  static bool isWorkday(DateTime day) {
    final bool weekend = day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    final holiday = LunarHelper.holiday(day);
    if (holiday != null) {
      // 调休上班日：哪怕是周末也算工作日
      if (holiday.isWork()) return true;
      return false;
    }
    return !weekend;
  }

  /// 日历感知的时长拆分（年 → 月 → 天 → 时 → 分 → 秒）
  static CountdownDuration durationBetween(DateTime from, DateTime to) {
    final bool future = to.isAfter(from);
    final DateTime start = future ? from : to;
    final DateTime end = future ? to : from;

    DateTime keepTime(DateTime date) =>
        DateTime(date.year, date.month, date.day, start.hour, start.minute, start.second);

    int years = end.year - start.year;
    DateTime anchor = DateTime(start.year + years, start.month, _clampDay(start.year + years, start.month, start.day));
    if (anchor.isAfter(end)) {
      years -= 1;
      anchor = DateTime(start.year + years, start.month, _clampDay(start.year + years, start.month, start.day));
    }
    int months = 0;
    DateTime monthAnchor = keepTime(anchor);
    while (months < 11) {
      final DateTime next = keepTime(_addMonths(monthAnchor, 1));
      if (next.isAfter(end)) break;
      monthAnchor = next;
      months++;
    }
    int days = dayDiff(monthAnchor, end);
    int hours = end.hour - monthAnchor.hour;
    int minutes = end.minute - monthAnchor.minute;
    int seconds = end.second - monthAnchor.second;
    if (seconds < 0) {
      seconds += 60;
      minutes -= 1;
    }
    if (minutes < 0) {
      minutes += 60;
      hours -= 1;
    }
    if (hours < 0) {
      hours += 24;
      days -= 1;
    }
    return CountdownDuration(
      years: years,
      months: months,
      days: days,
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      totalDays: dayDiff(start, end),
    );
  }
}
