import '../../i18n/app_language.dart';

/// 学习专注模块的领域模型
///
/// 一次专注 = 一条记录（开始时刻 + 分钟数 + 科目）。正在跑的「这一轮」由
/// [FocusRun] 单独持有：只记绝对结束时间与剩余秒数，不记 tick 状态——切后台、
/// 锁屏甚至进程被杀，回来都能按 deadline 续上或补记（build31 起）。
enum FocusSubject { code, math, english, major, other }

String focusSubjectLabel(FocusSubject s) {
  final bool en = LanguageStore.instance.isEnglish;
  switch (s) {
    case FocusSubject.code:
      return en ? 'Code' : '编程';
    case FocusSubject.math:
      return en ? 'Math' : '数学';
    case FocusSubject.english:
      return en ? 'English' : '英语';
    case FocusSubject.major:
      return en ? 'Major' : '专业课';
    case FocusSubject.other:
      return en ? 'Other' : '其他';
  }
}

FocusSubject focusSubjectOf(String name) {
  for (final FocusSubject s in FocusSubject.values) {
    if (s.name == name) return s;
  }
  return FocusSubject.other;
}

class FocusSession {
  const FocusSession({
    required this.id,
    required this.startedAt,
    required this.minutes,
    this.subject = FocusSubject.other,
    this.note = '',
  });

  final String id;
  final DateTime startedAt;
  final int minutes;
  final FocusSubject subject;
  final String note;

  DateTime get day => DateTime(startedAt.year, startedAt.month, startedAt.day);

  FocusSession copyWith({int? minutes, String? note}) => FocusSession(
    id: id,
    startedAt: startedAt,
    minutes: minutes ?? this.minutes,
    subject: subject,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'at': startedAt.toIso8601String(),
    'min': minutes,
    's': subject.name,
    'note': note,
  };

  static FocusSession? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = (raw['id'] ?? '') as String;
    final DateTime? at = DateTime.tryParse((raw['at'] ?? '') as String);
    if (id.isEmpty || at == null) return null;
    final int minutes = raw['min'] is int ? raw['min'] as int : 0;
    if (minutes <= 0) return null;
    return FocusSession(
      id: id,
      startedAt: at,
      minutes: minutes,
      subject: focusSubjectOf((raw['s'] ?? 'other') as String),
      note: (raw['note'] ?? '') as String,
    );
  }
}

/// 现场两种：专注中、其后的休息段
enum FocusRunKind { focus, rest }

/// 专注中：时间以绝对截止时刻为准。
///
/// 开始即写 `deadline`，页面只算 `deadline - now`，后台或被杀都不影响时长；
/// 暂停时无 deadline，只留 `remainingSeconds`。
///
/// [kind] 为 [FocusRunKind.rest] 时表示休息中：不计入统计，仅落盘结束时刻。
class FocusRun {
  const FocusRun({
    required this.subject,
    required this.plannedMinutes,
    required this.startedAt,
    required this.remainingSeconds,
    required this.running,
    this.kind = FocusRunKind.focus,
    this.deadline,
  });

  final FocusRunKind kind;

  final FocusSubject subject;

  /// 本次总时长（进度环与记录分钟数均按它）
  final int plannedMinutes;

  /// 首次点「开始」的时刻
  final DateTime startedAt;

  /// 暂停时的剩余秒数；running 时以 [deadline] 为准，这个值只作兜底
  final int remainingSeconds;

  final bool running;

  /// 只在 running 时有值：这一轮应该结束的时刻
  final DateTime? deadline;

  int get totalSeconds => plannedMinutes * 60;

  /// 某一刻还剩多少秒（向上取整，避免 24:59 → 24:00 的跳秒）
  int remainingAt(DateTime now) {
    if (!running || deadline == null) {
      return remainingSeconds.clamp(0, totalSeconds);
    }
    final int ms = deadline!.millisecondsSinceEpoch - now.millisecondsSinceEpoch;
    if (ms <= 0) return 0;
    return ((ms + 999) ~/ 1000).clamp(0, totalSeconds);
  }

  bool endedAt(DateTime now) => running && remainingAt(now) <= 0;

  int elapsedAt(DateTime now) => totalSeconds - remainingAt(now);

  bool get isBreak => kind == FocusRunKind.rest;

  FocusRun pausedAt(DateTime now) => FocusRun(
    kind: kind,
    subject: subject,
    plannedMinutes: plannedMinutes,
    startedAt: startedAt,
    remainingSeconds: remainingAt(now),
    running: false,
  );

  FocusRun resumedAt(DateTime now) => FocusRun(
    kind: kind,
    subject: subject,
    plannedMinutes: plannedMinutes,
    startedAt: startedAt,
    remainingSeconds: remainingAt(now),
    running: true,
    deadline: now.add(Duration(seconds: remainingAt(now))),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'k': kind.name,
    's': subject.name,
    'm': plannedMinutes,
    'at': startedAt.toIso8601String(),
    'rem': remainingSeconds,
    'run': running,
    'dl': deadline?.toIso8601String() ?? '',
  };

  static FocusRun? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final DateTime? startedAt = DateTime.tryParse((raw['at'] ?? '') as String);
    final int planned = raw['m'] is int ? raw['m'] as int : 0;
    if (startedAt == null || planned <= 0) return null;
    final bool running = raw['run'] == true;
    final DateTime? deadline = DateTime.tryParse((raw['dl'] ?? '') as String);
    if (running && deadline == null) return null;
    final int remaining = raw['rem'] is int
        ? raw['rem'] as int
        : (running && deadline != null
              ? ((deadline.millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch) ~/ 1000)
              : planned * 60);
    return FocusRun(
      // build31 存下来的现场没有 k，一律当专注；只有显式写了休息才是休息
      kind: (raw['k'] as String?) == 'rest' || (raw['k'] as String?) == 'break'
          ? FocusRunKind.rest
          : FocusRunKind.focus,
      subject: focusSubjectOf((raw['s'] ?? 'other') as String),
      plannedMinutes: planned,
      startedAt: startedAt,
      remainingSeconds: remaining,
      running: running,
      deadline: running ? deadline : null,
    );
  }
}

/// 可替换的「现在」：生产用系统时间；widget 测试换成假时钟，才能用 pump 推进
DateTime Function() focusNow = DateTime.now;

/// 专注设置：默认时长、休息时长、每日目标、结束行为、提醒方式
class FocusSettings {
  const FocusSettings({
    this.defaultMinutes = 25,
    this.breakMinutes = 5,
    this.dailyGoalMinutes = 120,
    this.autoBreak = true,
    this.vibrateOnly = false,
  });

  final int defaultMinutes;
  final int breakMinutes;
  final int dailyGoalMinutes;

  /// 结束后自动进休息（仅完整结束生效）
  final bool autoBreak;

  /// 到点提醒只震动、不响铃（走另一个静默渠道）
  final bool vibrateOnly;

  FocusSettings copyWith({
    int? defaultMinutes,
    int? breakMinutes,
    int? dailyGoalMinutes,
    bool? autoBreak,
    bool? vibrateOnly,
  }) => FocusSettings(
    defaultMinutes: defaultMinutes ?? this.defaultMinutes,
    breakMinutes: breakMinutes ?? this.breakMinutes,
    dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
    autoBreak: autoBreak ?? this.autoBreak,
    vibrateOnly: vibrateOnly ?? this.vibrateOnly,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'm': defaultMinutes,
    'b': breakMinutes,
    'goal': dailyGoalMinutes,
    'ab': autoBreak,
    'vo': vibrateOnly,
  };

  static FocusSettings fromJson(Object? raw) {
    if (raw is! Map) return const FocusSettings();
    int pick(Object? v, int fallback) => v is int ? v : fallback;
    bool pickBool(Object? v, bool fallback) => v is bool ? v : fallback;
    return FocusSettings(
      defaultMinutes: pick(raw['m'], 25),
      breakMinutes: pick(raw['b'], 5),
      dailyGoalMinutes: pick(raw['goal'], 120),
      // build31 及更早的备份没有这两个键：默认「自动休息开、响铃」
      autoBreak: pickBool(raw['ab'], true),
      vibrateOnly: pickBool(raw['vo'], false),
    );
  }
}
