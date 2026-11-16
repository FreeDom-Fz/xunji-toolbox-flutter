import '../checkin/data/checkin_store.dart';
import '../checkin/models/checkin_models.dart';
import '../countdown/data/countdown_store.dart';
import '../countdown/models/countdown_models.dart';
import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../fit/data/fit_store.dart';
import '../fit/models/fit_models.dart';
import '../focus/data/focus_store.dart';
import '../focus/models/focus_models.dart';
import '../ledger/data/ledger_store.dart';
import '../ledger/models/ledger_models.dart';
import '../memo/data/memo_store.dart';
import '../memo/models/memo_models.dart';
import '../mistake/data/mistake_store.dart';
import '../mistake/models/mistake_models.dart';
import '../work/data/work_store.dart';
import '../work/engine/work_engine.dart';
import '../work/models/work_models.dart';
import 'review_models.dart';

/// 把各模块已有的记录读成「按天/按月/按年」的只读统计。
///
/// 这里不新增任何存储键，也不接管模块的写入；年视图和日回放都只是这些
/// 模块数据的一种呈现。调用前需要保证各 store 已加载，页面统一走
/// `SearchService.ensureLoaded()`。
class ReviewService {
  ReviewService._();

  /// 统计某一年。只保留该年的记录，页面按 12 个月拆开。
  ///
  /// [now] 只给测试固定“今天”；正式运行时取系统日期。目标日晚于今天的
  /// 倒计时不计入，避免年汇总把未来计划算成已经发生的记录。
  static YearReview year(int year, {DateTime? now}) {
    final DateTime clock = now ?? DateTime.now();
    final DateTime today = DateTime(clock.year, clock.month, clock.day);
    final Map<String, _DayAccumulator> byDay = <String, _DayAccumulator>{};

    // 专注
    for (final FocusSession s in FocusStore.instance.sessions) {
      final _DayAccumulator? a = _at(byDay, s.startedAt, year);
      if (a == null) continue;
      a.records++;
      a.focusMinutes += s.minutes;
    }

    // 记账（跨账本汇总，和年视图「这一年花了多少」的口径一致）
    for (final LedgerEntry e in LedgerStore.instance.allEntries) {
      final _DayAccumulator? a = _at(byDay, e.time, year);
      if (a == null) continue;
      a.records++;
      if (e.type == EntryType.expense) a.expenseCents += e.amountCents;
      if (e.type == EntryType.income) a.incomeCents += e.amountCents;
    }

    // 工时
    for (final WorkShift s in WorkStore.instance.shifts) {
      final _DayAccumulator? a = _at(byDay, s.day, year);
      if (a == null) continue;
      a.records++;
      a.workMinutes += WorkEngine.minutesOf(s);
    }

    // 体重与训练
    for (final WeightRecord w in FitStore.instance.weights) {
      final _DayAccumulator? a = _at(byDay, w.day, year);
      if (a == null) continue;
      a.records++;
    }
    for (final WorkoutRecord t in FitStore.instance.workouts) {
      final _DayAccumulator? a = _at(byDay, t.day, year);
      if (a == null) continue;
      a.records++;
      a.workoutSets += t.sets;
    }

    // 打卡：一个习惯在一天里算一条
    for (final CheckInHabit habit in CheckInStore.instance.habits) {
      for (final String key in habit.days) {
        final DateTime? day = checkInParseDay(key);
        if (day == null) continue;
        final _DayAccumulator? a = _at(byDay, day, year);
        if (a == null) continue;
        a.records++;
        a.checkins++;
      }
    }

    // 便签：随手记 / 日记按创建日，待办按完成日（没完成就按创建日）
    for (final MemoItem item in MemoStore.instance.activeItems) {
      final DateTime at = item.kind == MemoKind.todo
          ? (item.doneAt ?? item.createdAt)
          : item.createdAt;
      final _DayAccumulator? a = _at(byDay, at, year);
      if (a == null) continue;
      a.records++;
      if (item.kind != MemoKind.todo) a.notes++;
    }

    // 认知树：只统计笔记，文件夹不算活动；按最后修改日
    for (final TreeItem tree in TreeRepository.instance.trees) {
      _walkCognition(tree, tree.nodes, byDay, year);
    }

    // 错题：录入与重做都算
    for (final MistakeItem item in MistakeStore.instance.allItems) {
      final _DayAccumulator? a = _at(byDay, item.createdAt, year);
      if (a == null) continue;
      a.records++;
      a.mistakes++;
    }
    for (final ReviewLog log in MistakeStore.instance.logs) {
      final _DayAccumulator? a = _at(byDay, log.at, year);
      if (a == null) continue;
      a.records++;
      a.mistakes++;
    }

    // 倒计时：目标/纪念日当天算一条；归档和未来目标都不算
    for (final CountdownEvent e in CountdownStore.instance.activeEvents) {
      final DateTime targetDay = DateTime(
        e.target.year,
        e.target.month,
        e.target.day,
      );
      if (targetDay.isAfter(today)) continue;
      final _DayAccumulator? a = _at(byDay, e.target, year);
      if (a == null) continue;
      a.records++;
    }

    final List<MonthReview> months = <MonthReview>[];
    for (int month = 1; month <= 12; month++) {
      months.add(_month(year, month, byDay));
    }
    return _year(year, months);
  }

  static MonthReview _month(
    int year,
    int month,
    Map<String, _DayAccumulator> byDay,
  ) {
    final int daysInMonth = DateTime(year, month + 1, 0).day;
    final List<DayReview> days = <DayReview>[];
    int activeDays = 0;
    int records = 0;
    int focusMinutes = 0;
    int workMinutes = 0;
    int expenseCents = 0;
    int incomeCents = 0;
    int checkins = 0;
    int notes = 0;
    int workoutSets = 0;
    int mistakes = 0;

    for (int day = 1; day <= daysInMonth; day++) {
      final DateTime date = DateTime(year, month, day);
      final _DayAccumulator? a = byDay[_key(date)];
      final DayReview item = a == null
          ? DayReview(day: date)
          : DayReview(
              day: date,
              records: a.records,
              focusMinutes: a.focusMinutes,
              workMinutes: a.workMinutes,
              expenseCents: a.expenseCents,
              incomeCents: a.incomeCents,
              checkins: a.checkins,
              notes: a.notes,
              workoutSets: a.workoutSets,
              mistakes: a.mistakes,
            );
      days.add(item);
      if (item.hasData) activeDays++;
      records += item.records;
      focusMinutes += item.focusMinutes;
      workMinutes += item.workMinutes;
      expenseCents += item.expenseCents;
      incomeCents += item.incomeCents;
      checkins += item.checkins;
      notes += item.notes;
      workoutSets += item.workoutSets;
      mistakes += item.mistakes;
    }

    return MonthReview(
      year: year,
      month: month,
      days: days,
      activeDays: activeDays,
      records: records,
      focusMinutes: focusMinutes,
      workMinutes: workMinutes,
      expenseCents: expenseCents,
      incomeCents: incomeCents,
      checkins: checkins,
      notes: notes,
      workoutSets: workoutSets,
      mistakes: mistakes,
    );
  }

  static YearReview _year(int year, List<MonthReview> months) {
    int activeDays = 0;
    int records = 0;
    int focusMinutes = 0;
    int workMinutes = 0;
    int expenseCents = 0;
    int incomeCents = 0;
    int checkins = 0;
    int notes = 0;
    int workoutSets = 0;
    int mistakes = 0;

    for (final MonthReview m in months) {
      activeDays += m.activeDays;
      records += m.records;
      focusMinutes += m.focusMinutes;
      workMinutes += m.workMinutes;
      expenseCents += m.expenseCents;
      incomeCents += m.incomeCents;
      checkins += m.checkins;
      notes += m.notes;
      workoutSets += m.workoutSets;
      mistakes += m.mistakes;
    }

    return YearReview(
      year: year,
      months: months,
      activeDays: activeDays,
      records: records,
      focusMinutes: focusMinutes,
      workMinutes: workMinutes,
      expenseCents: expenseCents,
      incomeCents: incomeCents,
      checkins: checkins,
      notes: notes,
      workoutSets: workoutSets,
      mistakes: mistakes,
    );
  }

  static void _walkCognition(
    TreeItem tree,
    List<TreeNode> nodes,
    Map<String, _DayAccumulator> byDay,
    int year,
  ) {
    for (final TreeNode node in nodes) {
      if (!node.isFolder) {
        final DateTime at = DateTime.fromMillisecondsSinceEpoch(node.updatedAt);
        final _DayAccumulator? a = _at(byDay, at, year);
        if (a != null) {
          a.records++;
          a.notes++;
        }
      }
      if (node.children.isNotEmpty) {
        _walkCognition(tree, node.children, byDay, year);
      }
    }
  }

  static _DayAccumulator? _at(
    Map<String, _DayAccumulator> byDay,
    DateTime at,
    int year,
  ) {
    if (at.year != year) return null;
    final DateTime day = DateTime(at.year, at.month, at.day);
    return byDay.putIfAbsent(_key(day), () => _DayAccumulator(day));
  }

  static String _key(DateTime day) {
    final String month = day.month.toString().padLeft(2, '0');
    final String date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }
}

class _DayAccumulator {
  _DayAccumulator(this.day);

  final DateTime day;
  int records = 0;
  int focusMinutes = 0;
  int workMinutes = 0;
  int expenseCents = 0;
  int incomeCents = 0;
  int checkins = 0;
  int notes = 0;
  int workoutSets = 0;
  int mistakes = 0;
}
