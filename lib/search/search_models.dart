import 'package:flutter/material.dart';

import '../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 全局搜索与今日复盘共用的模型
///
/// 这两个页面是「横切」的：只读各模块已有的 store，不接管它们的写入，
/// 所以这里只有「一条可搜的索引」和「今天的一条流水」两种轻量结构，
/// 不复制任何模块自己的业务模型。

/// 十个模块（搜索结果的来源标签）
enum SearchModule {
  cognition,
  memo,
  ledger,
  focus,
  work,
  fit,
  checkin,
  countdown,
  calc,
  mistake,
}

extension SearchModuleX on SearchModule {
  String get label {
    switch (this) {
      case SearchModule.cognition:
        return _s('认知树', 'Cognition tree');
      case SearchModule.memo:
        return _s('极简便签', 'Notes');
      case SearchModule.ledger:
        return _s('记账', 'Ledger');
      case SearchModule.focus:
        return _s('学习专注', 'Focus');
      case SearchModule.work:
        return _s('工时与工资', 'Timesheet');
      case SearchModule.fit:
        return _s('体重与训练', 'Fitness');
      case SearchModule.checkin:
        return _s('打卡', 'Check-in');
      case SearchModule.countdown:
        return _s('倒计时与纪念日', 'Countdowns');
      case SearchModule.calc:
        return _s('计算器', 'Calculators');
      case SearchModule.mistake:
        return _s('错题本', 'Mistakes');
    }
  }

  IconData get icon {
    switch (this) {
      case SearchModule.cognition:
        return Icons.account_tree_rounded;
      case SearchModule.memo:
        return Icons.edit_note_rounded;
      case SearchModule.ledger:
        return Icons.receipt_long_rounded;
      case SearchModule.focus:
        return Icons.timer_rounded;
      case SearchModule.work:
        return Icons.engineering_rounded;
      case SearchModule.fit:
        return Icons.monitor_weight_rounded;
      case SearchModule.checkin:
        return Icons.task_alt_rounded;
      case SearchModule.countdown:
        return Icons.event_note_rounded;
      case SearchModule.calc:
        return Icons.calculate_rounded;
      case SearchModule.mistake:
        return Icons.menu_book_rounded;
    }
  }
}

/// 索引里的一条：标题用于显示与优先命中，正文参与匹配，meta 是模块内的附加信息
@immutable
class SearchDoc {
  const SearchDoc({
    required this.module,
    required this.title,
    this.body = '',
    this.meta = '',
    this.time,
    this.detail = '',
    this.entryId = '',
    this.parentId = '',
    this.entryKind = '',
  });

  final SearchModule module;
  final String title;
  final String body;

  /// 列表右侧那行灰字（时间、金额、所属账本这类）
  final String meta;
  final DateTime? time;

  /// 详情弹层里的完整正文（缺省用 body）
  final String detail;

  /// 条目 id：用来从搜索结果直达那一条，而不是只落到模块首页
  final String entryId;

  /// 认知树这类需要「树 id + 节点 id」两级的模块，这里放外层 id
  final String parentId;

  /// 同一模块里多种记录时区分用，例如体重和训练
  final String entryKind;

  String get plainDetail => detail.trim().isEmpty ? body : detail;
}

/// 今日时间线上的一条
@immutable
class TodayEntry {
  const TodayEntry({
    required this.module,
    required this.text,
    this.meta = '',
    this.time,
    this.amountText = '',
    this.good = false,
    this.icon,
    this.allDay = false,
    this.tag = '',
    this.entryId = '',
    this.parentId = '',
    this.entryKind = '',
  });

  final SearchModule module;
  final String text;
  final String meta;
  final DateTime? time;

  /// 模块内部的细分类型：`quick` / `diary` / `todo` / `note` …
  ///
  /// [meta] 是给人看的文案，随时可能改；首页「最近记录」要按类型取舍时
  /// 不能用它做判断，只能读这里。
  final String tag;

  /// 这一条在所属模块里的 id。点开抽屉里那个按钮时靠它落到具体某一条，
  /// 而不是只把用户扔到模块首页让他自己找。
  final String entryId;

  /// 认知树这类需要「树 id + 节点 id」两级的模块，这里放外层 id
  final String parentId;

  /// 同一模块里多种记录时区分用，例如体重和训练
  final String entryKind;

  /// 金额 / 时长这类右对齐的数字，空串表示不显示
  final String amountText;

  /// 收入、完成待办这类正向事件用绿色（这里只给页面一个标记，颜色由页面决定）
  final bool good;

  /// 同一模块下细分类型的图标。为空时回落到模块图标。
  final IconData? icon;

  /// 只有日期、没有具体时刻的记录（打卡、称重、训练、无上下班时刻的工时）。
  final bool allDay;
}

/// 今日复盘的一份快照
@immutable
class TodaySnapshot {
  const TodaySnapshot({
    required this.day,
    required this.focusMinutes,
    required this.expenseCents,
    required this.incomeCents,
    required this.workMinutes,
    required this.workPayCents,
    required this.workoutSets,
    required this.weightText,
    required this.todoDone,
    required this.todoOpen,
    this.mistakeAdded = 0,
    this.mistakeDue = 0,
    this.mistakeReviewed = 0,
    this.mistakeKnown = 0,
    required this.entries,
  });

  final DateTime day;
  final int focusMinutes;
  final int expenseCents;
  final int incomeCents;
  final int workMinutes;
  final int workPayCents;
  final int workoutSets;

  /// 今天称重的读数（如「60.4 kg」），没称就是空串
  final String weightText;

  final int todoDone;
  final int todoOpen;

  /// 错题本：今天新录 / 当前到期 / 今天重做次数 / 其中「会了」的次数
  final int mistakeAdded;
  final int mistakeDue;
  final int mistakeReviewed;
  final int mistakeKnown;

  final List<TodayEntry> entries;

  bool get isEmpty => entries.isEmpty;
}

/// 时间线排序：全天记录固定排在当天组首，其余按时刻正序。
///
/// 打卡、称重、训练、没填上下班时刻的工时都只带日期，原先靠「time 恰好是零点」
/// 意外排在最前；这里把它写成显式规则，改成别的时刻也不会挪走。
///
/// 先比日期再比 allDay：周 / 月视图按相邻日期分组，若让 allDay 全局优先，
/// 今天的全天条会被抬到前一天的前面，日期组就乱了序。
int compareTimelineEntries(TodayEntry a, TodayEntry b) {
  final DateTime? ta = a.time;
  final DateTime? tb = b.time;
  if (ta == null && tb == null) return 0;
  if (ta == null) return 1;
  if (tb == null) return -1;
  final DateTime dayA = DateTime(ta.year, ta.month, ta.day);
  final DateTime dayB = DateTime(tb.year, tb.month, tb.day);
  final int byDay = dayA.compareTo(dayB);
  if (byDay != 0) return byDay;
  if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
  return ta.compareTo(tb);
}
