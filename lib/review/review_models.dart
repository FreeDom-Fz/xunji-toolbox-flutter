import 'package:flutter/foundation.dart';

import '../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 英文态用的月份缩写，与中文「N 月」并列，避免两页各写一套。
const List<String> reviewMonthShort = <String>[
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

/// 某一天的记录量。只做只读统计，不参与任何模块的写入。
@immutable
class DayReview {
  const DayReview({
    required this.day,
    this.records = 0,
    this.focusMinutes = 0,
    this.workMinutes = 0,
    this.expenseCents = 0,
    this.incomeCents = 0,
    this.checkins = 0,
    this.notes = 0,
    this.workoutSets = 0,
    this.mistakes = 0,
  });

  final DateTime day;

  /// 当天记录的总条数，年视图格子的深浅按这个值分档
  final int records;
  final int focusMinutes;
  final int workMinutes;
  final int expenseCents;
  final int incomeCents;
  final int checkins;
  final int notes;
  final int workoutSets;
  final int mistakes;

  bool get hasData => records > 0;
}

/// 一个月的格子与汇总
@immutable
class MonthReview {
  const MonthReview({
    required this.year,
    required this.month,
    required this.days,
    required this.activeDays,
    required this.records,
    required this.focusMinutes,
    required this.workMinutes,
    required this.expenseCents,
    required this.incomeCents,
    required this.checkins,
    required this.notes,
    required this.workoutSets,
    required this.mistakes,
  });

  final int year;
  final int month;

  /// 从 1 号到月末，长度等于当月天数
  final List<DayReview> days;

  final int activeDays;
  final int records;
  final int focusMinutes;
  final int workMinutes;
  final int expenseCents;
  final int incomeCents;
  final int checkins;
  final int notes;
  final int workoutSets;
  final int mistakes;
}

/// 一整年的记录概览
@immutable
class YearReview {
  const YearReview({
    required this.year,
    required this.months,
    required this.activeDays,
    required this.records,
    required this.focusMinutes,
    required this.workMinutes,
    required this.expenseCents,
    required this.incomeCents,
    required this.checkins,
    required this.notes,
    required this.workoutSets,
    required this.mistakes,
  });

  final int year;
  final List<MonthReview> months;
  final int activeDays;
  final int records;
  final int focusMinutes;
  final int workMinutes;
  final int expenseCents;
  final int incomeCents;
  final int checkins;
  final int notes;
  final int workoutSets;
  final int mistakes;

  bool get isEmpty => records == 0;
}

/// 年度回顾里时长的统一写法：60 分钟起进位到小时，整点不拖「0 分」。
/// 年视图与年度卡片共用这一份，避免两处口径漂移。
String reviewDuration(int minutes) {
  if (_en) {
    if (minutes <= 0) return '0 min';
    if (minutes < 60) return '$minutes min';
    final int hours = minutes ~/ 60;
    final int rest = minutes % 60;
    return rest == 0 ? '${hours}h' : '${hours}h $rest min';
  }
  if (minutes <= 0) return '0 分钟';
  if (minutes < 60) return '$minutes 分钟';
  final int hours = minutes ~/ 60;
  final int rest = minutes % 60;
  return rest == 0 ? '$hours 小时' : '$hours 小时 $rest 分';
}

/// 金额：整元不带小数，有分则固定两位。
String reviewMoney(int cents) {
  final int yuan = cents ~/ 100;
  final int fen = cents % 100;
  return fen == 0 ? '¥$yuan' : '¥$yuan.${fen.toString().padLeft(2, '0')}';
}
