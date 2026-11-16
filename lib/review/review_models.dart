import 'package:flutter/foundation.dart';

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
