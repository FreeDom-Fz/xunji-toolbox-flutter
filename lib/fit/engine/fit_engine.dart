import '../../i18n/app_language.dart';
import '../models/fit_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

const List<String> _monthsEn = <String>[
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

const List<String> _weekdaysEn = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// 体重与训练统计的纯函数
class FitEngine {
  FitEngine._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 同一天多次称重只取最后一次（按录入顺序，后加的算数）
  static List<WeightRecord> byDayDesc(List<WeightRecord> all) {
    final Map<String, WeightRecord> map = <String, WeightRecord>{};
    for (final WeightRecord w in all) {
      map[dateKey(w.day)] = w;
    }
    final List<WeightRecord> list = map.values.toList()
      ..sort((WeightRecord a, WeightRecord b) => b.day.compareTo(a.day));
    return list;
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 体重文本：60.5 / 60
  static String kgText(int tenthKg) {
    final int kg = tenthKg ~/ 10;
    final int t = tenthKg % 10;
    return t == 0 ? '$kg' : '$kg.$t';
  }

  /// 变化文案：`-1.2 kg` / `+0.4 kg` / `没变`
  static String deltaText(int fromTenth, int toTenth) {
    final int diff = toTenth - fromTenth;
    if (diff == 0) return _en ? 'No change' : '没变';
    final String sign = diff > 0 ? '+' : '-';
    return '$sign${kgText(diff.abs())} kg';
  }

  /// 月日：中文 `11 月 20 日`，英文 `Nov 20`
  static String dayLabel(DateTime d) =>
      _en ? '${_monthsEn[d.month - 1]} ${d.day}' : '${d.month} 月 ${d.day} 日';

  /// 完整日期：中文 `2026 年 11 月 20 日`，英文 `Nov 20, 2026`
  static String fullDayLabel(DateTime d) => _en
      ? '${_monthsEn[d.month - 1]} ${d.day}, ${d.year}'
      : '${d.year} 年 ${d.month} 月 ${d.day} 日';

  /// 训练分组抬头：中文 `11 月 20 日 周五`，英文 `Fri, Nov 20`
  static String dayHeadLabel(DateTime d) => _en
      ? '${weekdayLabel(d)}, ${_monthsEn[d.month - 1]} ${d.day}'
      : '${d.month} 月 ${d.day} 日 ${weekdayLabel(d)}';

  /// 最近 N 条记录的平均体重（0.1 公斤）
  static int averageOf(List<WeightRecord> byDayDesc, int n) {
    if (byDayDesc.isEmpty) return 0;
    final int take = n < byDayDesc.length ? n : byDayDesc.length;
    int sum = 0;
    for (int i = 0; i < take; i++) {
      sum += byDayDesc[i].tenthKg;
    }
    return sum ~/ take;
  }

  /// 最近 N 天（含今天）的体重点，按日期升序；同一天取最后一次
  static List<(DateTime, int)> series(List<WeightRecord> all, DateTime now, int days) {
    final Map<String, WeightRecord> byDay = <String, WeightRecord>{};
    for (final WeightRecord w in all) {
      byDay[dateKey(w.day)] = w;
    }
    final List<(DateTime, int)> out = <(DateTime, int)>[];
    for (int i = days - 1; i >= 0; i--) {
      final DateTime d = dateOnly(now.subtract(Duration(days: i)));
      final WeightRecord? w = byDay[dateKey(d)];
      if (w != null) out.add((d, w.tenthKg));
    }
    return out;
  }

  static List<WorkoutRecord> workoutsOfWeek(List<WorkoutRecord> all, DateTime now) {
    final DateTime d = dateOnly(now);
    final DateTime start = d.subtract(Duration(days: d.weekday - 1));
    final DateTime end = start.add(const Duration(days: 7));
    return all.where((WorkoutRecord w) {
      final DateTime day = dateOnly(w.day);
      return !day.isBefore(start) && day.isBefore(end);
    }).toList()..sort((WorkoutRecord a, WorkoutRecord b) => b.day.compareTo(a.day));
  }

  static int totalMinutes(List<WorkoutRecord> list) => list.fold(0, (int a, WorkoutRecord w) => a + w.minutes);

  static int totalVolumeTenthKg(List<WorkoutRecord> list) =>
      list.fold(0, (int a, WorkoutRecord w) => a + w.volumeTenthKg);

  static int totalSets(List<WorkoutRecord> list) => list.fold(0, (int a, WorkoutRecord w) => a + w.sets);

  /// 按日期归组（日期降序，组内保持录入顺序）
  static List<(DateTime, List<WorkoutRecord>)> groupByDay(List<WorkoutRecord> list) {
    final Map<String, List<WorkoutRecord>> map = <String, List<WorkoutRecord>>{};
    for (final WorkoutRecord w in list) {
      map.putIfAbsent(dateKey(w.day), () => <WorkoutRecord>[]).add(w);
    }
    final List<(DateTime, List<WorkoutRecord>)> out = <(DateTime, List<WorkoutRecord>)>[];
    for (final MapEntry<String, List<WorkoutRecord>> e in map.entries) {
      out.add((e.value.first.day, e.value));
    }
    out.sort((a, b) => b.$1.compareTo(a.$1));
    return out;
  }

  static String weekdayLabel(DateTime d) {
    const List<String> names = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return _en ? _weekdaysEn[d.weekday - 1] : names[d.weekday - 1];
  }
}
