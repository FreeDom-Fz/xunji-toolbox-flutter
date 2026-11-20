import 'dart:math';

import '../../i18n/app_language.dart';
import '../data/memo_store.dart';
import '../models/memo_models.dart';

/// 便签的纯逻辑层：时间文案、按日分组、区间筛选、月度/年度统计、月历网格
///
/// 全部是无状态的静态方法，页面只负责排版；测试里可以直接拿它做断言。
class MemoEngine {
  MemoEngine._();

  static DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

  /// 记录 id：时间戳 + 随机后缀，够用且不依赖 uuid 包
  static String newId() {
    final int stamp = DateTime.now().microsecondsSinceEpoch;
    final int salt = Random().nextInt(1 << 20);
    return 'm$stamp${salt.toRadixString(16)}';
  }

  static String _pad(int v) => v.toString().padLeft(2, '0');

  static String dateText(DateTime t) =>
      '${t.year}-${_pad(t.month)}-${_pad(t.day)}';

  static String timeText(DateTime t) => '${_pad(t.hour)}:${_pad(t.minute)}';

  /// 完整时间戳（详情页用，精确到秒，不可编辑）
  static String stampText(DateTime t) =>
      '${dateText(t)} ${_pad(t.hour)}:${_pad(t.minute)}:${_pad(t.second)}';

  static const List<String> _monthsEn = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _weekdaysEn = <String>[
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  /// 英文月份短名，供本模块各处日期文案共用
  static String monthName(int month) => _monthsEn[month - 1];

  static String weekdayLabel(DateTime t) {
    if (LanguageStore.instance.isEnglish) return _weekdaysEn[t.weekday - 1];
    return '周${'一二三四五六日'[t.weekday - 1]}';
  }

  /// 日记编辑页标题下那行元信息：「11月18日 下午3:28」
  /// 12 小时制不补零，和系统时钟显示习惯一致。
  static String diaryStampText(DateTime t) {
    final int hour12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    if (LanguageStore.instance.isEnglish) {
      final String period = t.hour < 12 ? 'AM' : 'PM';
      return '${monthName(t.month)} ${t.day}, $hour12:${_pad(t.minute)} $period';
    }
    final String period = t.hour < 12 ? '上午' : '下午';
    return '${t.month}月${t.day}日 $period$hour12:${_pad(t.minute)}';
  }

  /// 分组头部的主文案：今天 / 昨天 / 11月13日
  static String dayHeadline(DateTime day) {
    final bool en = LanguageStore.instance.isEnglish;
    final DateTime today = dateOnly(DateTime.now());
    final int diff = today.difference(dateOnly(day)).inDays;
    if (diff == 0) return en ? 'Today' : '今天';
    if (diff == 1) return en ? 'Yesterday' : '昨天';
    if (en) {
      final String md = '${monthName(day.month)} ${day.day}';
      return day.year == today.year ? md : '$md, ${day.year}';
    }
    if (day.year == today.year) return '${day.month}月${day.day}日';
    return '${day.year}年${day.month}月${day.day}日';
  }

  /// 截止时间的说法：今天 18:00 / 已逾期 2 天 / 明天 09:00
  static String dueText(DateTime due, {DateTime? now}) {
    final bool en = LanguageStore.instance.isEnglish;
    final DateTime at = now ?? DateTime.now();
    final DateTime dueDay = dateOnly(due);
    final int diff = dueDay.difference(dateOnly(at)).inDays;
    final String time = timeText(due);
    if (diff == 0) return en ? 'Today $time' : '今天 $time';
    if (diff == 1) return en ? 'Tomorrow $time' : '明天 $time';
    if (diff == -1) return en ? 'Overdue 1 day' : '已逾期 1 天';
    if (diff < -1) return en ? 'Overdue ${-diff} days' : '已逾期 ${-diff} 天';
    if (due.year == at.year) {
      return en
          ? '${monthName(due.month)} ${due.day} $time'
          : '${due.month}月${due.day}日 $time';
    }
    return '${dateText(due)} $time';
  }

  /// 回收站剩余天数：30 天到期
  static int trashDaysLeft(DateTime deletedAt, {DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    final int passed = at.difference(deletedAt).inDays;
    final int left = 30 - passed;
    return left < 0 ? 0 : left;
  }

  /// 按「归属日期」（创建日）分组；组内与组间都按 [sort] 倒序
  static List<MemoDayGroup> group(List<MemoItem> items, MemoSort sort) {
    final List<MemoItem> sorted = List<MemoItem>.from(items)
      ..sort((MemoItem a, MemoItem b) {
        final DateTime at = sort == MemoSort.created
            ? a.createdAt
            : a.updatedAt;
        final DateTime bt = sort == MemoSort.created
            ? b.createdAt
            : b.updatedAt;
        return bt.compareTo(at);
      });
    final Map<String, List<MemoItem>> buckets = <String, List<MemoItem>>{};
    for (final MemoItem e in sorted) {
      buckets
          .putIfAbsent(dateText(dateOnly(e.createdAt)), () => <MemoItem>[])
          .add(e);
    }
    final List<MemoDayGroup> groups = buckets.entries
        .map(
          (MapEntry<String, List<MemoItem>> entry) => MemoDayGroup(
            date: dateOnly(entry.value.first.createdAt),
            items: entry.value,
          ),
        )
        .toList();
    groups.sort((MemoDayGroup a, MemoDayGroup b) => b.date.compareTo(a.date));
    return groups;
  }

  /// 周期统计：日记篇数、待办条数与完成率、随手记条数
  static MemoStats stats(List<MemoItem> items, MemoRange range) {
    int diary = 0;
    int todo = 0;
    int done = 0;
    int quick = 0;
    for (final MemoItem e in items) {
      if (e.deleted) continue;
      if (!range.contains(e.createdAt)) continue;
      switch (e.kind) {
        case MemoKind.diary:
          diary++;
        case MemoKind.todo:
          todo++;
          if (e.done) done++;
        case MemoKind.quick:
          quick++;
      }
    }
    return MemoStats(diary: diary, todo: todo, todoDone: done, quick: quick);
  }

  /// 有记录的日期（月历打点用）
  static Set<String> daysWithRecords(List<MemoItem> items) {
    return items
        .where((MemoItem e) => !e.deleted)
        .map((MemoItem e) => dateText(dateOnly(e.createdAt)))
        .toSet();
  }
}

/// 一天的分组
class MemoDayGroup {
  const MemoDayGroup({required this.date, required this.items});

  final DateTime date;
  final List<MemoItem> items;
}

/// 周期统计结果
class MemoStats {
  const MemoStats({
    required this.diary,
    required this.todo,
    required this.todoDone,
    required this.quick,
  });

  final int diary;
  final int todo;
  final int todoDone;
  final int quick;

  bool get empty => diary == 0 && todo == 0 && quick == 0;

  /// 完成率（0~1）；没有待办时为 0
  double get doneRate => todo == 0 ? 0 : todoDone / todo;

  /// 「11 篇日记 · 待办 8 完成 5（63%）· 随手记 12 条」
  String get line {
    final bool en = LanguageStore.instance.isEnglish;
    if (empty) return en ? 'No records in this period' : '这个周期还没有记录';
    final List<String> parts = <String>[];
    if (diary > 0) {
      parts.add(
        en
            ? (diary == 1 ? '1 diary' : '$diary diaries')
            : '$diary 篇日记',
      );
    }
    if (todo > 0) {
      final int percent = (doneRate * 100).round();
      parts.add(
        en
            ? 'To-dos $todo, $todoDone done ($percent%)'
            : '待办 $todo 完成 $todoDone（$percent%）',
      );
    }
    if (quick > 0) {
      parts.add(
        en
            ? (quick == 1 ? '1 quick note' : '$quick quick notes')
            : '随手记 $quick 条',
      );
    }
    return parts.join(' · ');
  }
}

/// 时间筛选区间：全部 / 某天 / 某月 / 某年
enum MemoRangeKind { all, day, month, year }

class MemoRange {
  const MemoRange._(this.kind, this.anchor);

  const MemoRange.all() : kind = MemoRangeKind.all, anchor = null;

  factory MemoRange.day(DateTime day) =>
      MemoRange._(MemoRangeKind.day, MemoEngine.dateOnly(day));

  factory MemoRange.month(DateTime anyDay) =>
      MemoRange._(MemoRangeKind.month, DateTime(anyDay.year, anyDay.month));

  factory MemoRange.year(DateTime anyDay) =>
      MemoRange._(MemoRangeKind.year, DateTime(anyDay.year));

  final MemoRangeKind kind;
  final DateTime? anchor;

  bool get isAll => kind == MemoRangeKind.all;

  /// 胶囊上的文案
  String get label {
    final bool en = LanguageStore.instance.isEnglish;
    final DateTime? a = anchor;
    if (kind == MemoRangeKind.all || a == null) {
      return en ? 'All time' : '全部时间';
    }
    if (kind == MemoRangeKind.day) {
      if (en) {
        final String md = '${MemoEngine.monthName(a.month)} ${a.day}';
        return a.year == DateTime.now().year ? md : '$md, ${a.year}';
      }
      if (a.year == DateTime.now().year) return '${a.month}月${a.day}日';
      return '${a.year}年${a.month}月${a.day}日';
    }
    if (kind == MemoRangeKind.month) {
      return en
          ? '${MemoEngine.monthName(a.month)} ${a.year}'
          : '${a.year}年${a.month}月';
    }
    return en ? '${a.year}' : '${a.year}年';
  }

  bool contains(DateTime t) {
    final DateTime? a = anchor;
    if (kind == MemoRangeKind.all || a == null) return true;
    switch (kind) {
      case MemoRangeKind.all:
        return true;
      case MemoRangeKind.day:
        return t.year == a.year && t.month == a.month && t.day == a.day;
      case MemoRangeKind.month:
        return t.year == a.year && t.month == a.month;
      case MemoRangeKind.year:
        return t.year == a.year;
    }
  }
}
