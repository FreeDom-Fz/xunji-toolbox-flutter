import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 默认分类在英文界面里的显示名；用户改过名的分类原样显示
String categoryNameLabel(String name) {
  if (!_en) return name;
  const Map<String, String> map = <String, String>{
    '生日': 'Birthday',
    '节日': 'Holiday',
    '工作': 'Work',
    '生活': 'Life',
    '学习': 'Study',
  };
  return map[name] ?? name;
}

/// 解析时补的占位标题在英文界面里写 Untitled
String titleLabel(String title) =>
    _en && title == '未命名' ? 'Untitled' : title;

/// 重复规则：不重复 / 每天 / 每周 / 每月 / 每年（公历）/ 每年（农历）
enum CountdownRepeat { none, everyDay, everyWeek, everyMonth, everyYear, lunarYear }

extension CountdownRepeatLabel on CountdownRepeat {
  String get label {
    switch (this) {
      case CountdownRepeat.none:
        return _s('不重复', 'None');
      case CountdownRepeat.everyDay:
        return _s('每天', 'Every day');
      case CountdownRepeat.everyWeek:
        return _s('每周', 'Every week');
      case CountdownRepeat.everyMonth:
        return _s('每月', 'Every month');
      case CountdownRepeat.everyYear:
        return _s('每年', 'Every year');
      case CountdownRepeat.lunarYear:
        return _s('每年农历', 'Lunar yearly');
    }
  }
}

/// 展示口径：未来日期看「还剩几天」，过去日期看「已过几天」
enum CountdownMode { countdown, countUp }

extension CountdownModeLabel on CountdownMode {
  String get label =>
      this == CountdownMode.countdown ? _s('倒计时', 'Countdown') : _s('正计时', 'Count up');
}

/// 一目了然的时长单位（详情页可切换）
enum CountdownUnit { day, week, month, year }

extension CountdownUnitLabel on CountdownUnit {
  String get label {
    switch (this) {
      case CountdownUnit.day:
        return _s('天', 'Day');
      case CountdownUnit.week:
        return _s('周', 'Week');
      case CountdownUnit.month:
        return _s('月', 'Month');
      case CountdownUnit.year:
        return _s('年', 'Year');
    }
  }
}

/// 分类：名称 + 颜色（颜色只影响左侧色条与分类 chip，不改全局主题）
class CountdownCategory {
  const CountdownCategory({required this.id, required this.name, required this.colorValue});

  final String id;
  final String name;
  final int colorValue;

  Color get color => Color(colorValue);

  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'name': name, 'color': colorValue};

  static CountdownCategory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = '${raw['id'] ?? ''}';
    if (id.isEmpty) return null;
    return CountdownCategory(
      id: id,
      name: '${raw['name'] ?? '未命名'}',
      colorValue: (raw['color'] as num?)?.toInt() ?? 0xFF4A7DFF,
    );
  }

  CountdownCategory copyWith({String? name, int? colorValue}) =>
      CountdownCategory(id: id, name: name ?? this.name, colorValue: colorValue ?? this.colorValue);
}

/// 一条倒计时 / 纪念日
class CountdownEvent {
  const CountdownEvent({
    required this.id,
    required this.title,
    required this.target,
    this.note = '',
    this.hasTime = false,
    this.mode = CountdownMode.countdown,
    this.repeat = CountdownRepeat.none,
    this.categoryId = 'life',
    this.archived = false,
    this.sortIndex = 0,
    this.remindBeforeDays = -1,
    this.remindOnDay = false,
    this.remindHour = 9,
    this.remindMinute = 0,
    this.inclusiveDay = false,
    this.workdayMode = false,
    this.createdAt,
  });

  final String id;
  final String title;

  /// 目标日期（含时分，hasTime 为 false 时时分恒为 0）
  final DateTime target;
  final String note;
  final bool hasTime;
  final CountdownMode mode;
  final CountdownRepeat repeat;
  final String categoryId;
  final bool archived;

  /// 手动排序用：越小越靠前
  final int sortIndex;

  /// 提前几天提醒；-1 表示关闭
  final int remindBeforeDays;

  /// 当天是否提醒
  final bool remindOnDay;

  /// 当天提醒的时刻（只取时分）
  final int remindHour;
  final int remindMinute;

  /// 计数是否含当天（生日当天算不算已满一年这类纠结）
  final bool inclusiveDay;

  /// 是否按「工作日」计数（排除周末与法定节假日，含调休上班日）
  final bool workdayMode;

  final DateTime? createdAt;

  bool get repeating => repeat != CountdownRepeat.none;

  bool get hasAnyReminder => remindBeforeDays >= 0 || remindOnDay;

  CountdownEvent copyWith({
    String? title,
    DateTime? target,
    String? note,
    bool? hasTime,
    CountdownMode? mode,
    CountdownRepeat? repeat,
    String? categoryId,
    bool? archived,
    int? sortIndex,
    int? remindBeforeDays,
    bool? remindOnDay,
    int? remindHour,
    int? remindMinute,
    bool? inclusiveDay,
    bool? workdayMode,
  }) {
    return CountdownEvent(
      id: id,
      title: title ?? this.title,
      target: target ?? this.target,
      note: note ?? this.note,
      hasTime: hasTime ?? this.hasTime,
      mode: mode ?? this.mode,
      repeat: repeat ?? this.repeat,
      categoryId: categoryId ?? this.categoryId,
      archived: archived ?? this.archived,
      sortIndex: sortIndex ?? this.sortIndex,
      remindBeforeDays: remindBeforeDays ?? this.remindBeforeDays,
      remindOnDay: remindOnDay ?? this.remindOnDay,
      remindHour: remindHour ?? this.remindHour,
      remindMinute: remindMinute ?? this.remindMinute,
      inclusiveDay: inclusiveDay ?? this.inclusiveDay,
      workdayMode: workdayMode ?? this.workdayMode,
      createdAt: createdAt,
    );
  }

  /// 当天提醒时刻对应的 DateTime（同一天）
  DateTime get remindAtSameDay => DateTime(target.year, target.month, target.day, remindHour, remindMinute);

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'target': target.toIso8601String(),
    'note': note,
    'hasTime': hasTime,
    'mode': mode.name,
    'repeat': repeat.name,
    'categoryId': categoryId,
    'archived': archived,
    'sortIndex': sortIndex,
    'remindBeforeDays': remindBeforeDays,
    'remindOnDay': remindOnDay,
    'remindHour': remindHour,
    'remindMinute': remindMinute,
    'inclusiveDay': inclusiveDay,
    'workdayMode': workdayMode,
    'createdAt': createdAt?.toIso8601String(),
  };

  static CountdownEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = '${raw['id'] ?? ''}';
    final String title = '${raw['title'] ?? ''}';
    final DateTime? target = DateTime.tryParse('${raw['target'] ?? ''}');
    if (id.isEmpty || target == null) return null;
    return CountdownEvent(
      id: id,
      title: title.isEmpty ? '未命名' : title,
      target: target,
      note: '${raw['note'] ?? ''}',
      hasTime: raw['hasTime'] == true,
      mode: CountdownMode.values.firstWhere(
        (CountdownMode m) => m.name == raw['mode'],
        orElse: () => CountdownMode.countdown,
      ),
      repeat: CountdownRepeat.values.firstWhere(
        (CountdownRepeat r) => r.name == raw['repeat'],
        orElse: () => CountdownRepeat.none,
      ),
      categoryId: '${raw['categoryId'] ?? 'life'}',
      archived: raw['archived'] == true,
      sortIndex: (raw['sortIndex'] as num?)?.toInt() ?? 0,
      remindBeforeDays: (raw['remindBeforeDays'] as num?)?.toInt() ?? -1,
      remindOnDay: raw['remindOnDay'] == true,
      remindHour: (raw['remindHour'] as num?)?.toInt() ?? 9,
      remindMinute: (raw['remindMinute'] as num?)?.toInt() ?? 0,
      inclusiveDay: raw['inclusiveDay'] == true,
      workdayMode: raw['workdayMode'] == true,
      createdAt: DateTime.tryParse('${raw['createdAt'] ?? ''}'),
    );
  }
}
