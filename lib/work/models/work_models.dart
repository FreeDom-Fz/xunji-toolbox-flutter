/// 工时与工资模块的领域模型
///
/// 金额一律「分」的 int、时长一律「分钟」的 int，和记账模块同一口径；
/// 时间只存「当天第几分钟」，跨零点用 endMinute < startMinute 表达，
/// 不引 DateTime 做时长算术（夏令时 / 时区都跟打工时长无关）。
enum ShiftKind { normal, overtime }

String shiftKindLabel(ShiftKind kind) => kind == ShiftKind.overtime ? '加班' : '正常';

ShiftKind shiftKindOf(String name) {
  for (final ShiftKind k in ShiftKind.values) {
    if (k.name == name) return k;
  }
  return ShiftKind.normal;
}

/// 一个班次：上班那天、上班时刻、下班时刻、休息分钟、时薪、类型
class WorkShift {
  const WorkShift({
    required this.id,
    required this.day,
    required this.startMinute,
    required this.endMinute,
    this.breakMinutes = 0,
    this.hourlyCents = 1600,
    this.kind = ShiftKind.normal,
    this.note = '',
  });

  final String id;

  /// 上班那天（只取日期）
  final DateTime day;
  final int startMinute;
  final int endMinute;
  final int breakMinutes;
  final int hourlyCents;
  final ShiftKind kind;
  final String note;

  WorkShift copyWith({
    DateTime? day,
    int? startMinute,
    int? endMinute,
    int? breakMinutes,
    int? hourlyCents,
    ShiftKind? kind,
    String? note,
  }) {
    return WorkShift(
      id: id,
      day: day ?? this.day,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      hourlyCents: hourlyCents ?? this.hourlyCents,
      kind: kind ?? this.kind,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'd': _dateText(day),
    'st': startMinute,
    'en': endMinute,
    'br': breakMinutes,
    'hr': hourlyCents,
    'k': kind.name,
    'note': note,
  };

  static WorkShift? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = (raw['id'] ?? '') as String;
    final DateTime? day = _parseDate((raw['d'] ?? '') as String);
    if (id.isEmpty || day == null) return null;
    return WorkShift(
      id: id,
      day: day,
      startMinute: _int(raw['st'], 480),
      endMinute: _int(raw['en'], 1080),
      breakMinutes: _int(raw['br'], 0),
      hourlyCents: _int(raw['hr'], 1600),
      kind: shiftKindOf((raw['k'] ?? 'normal') as String),
      note: (raw['note'] ?? '') as String,
    );
  }
}

/// 工时模块的设置：默认时薪、加班倍率、发薪日
class WorkSettings {
  const WorkSettings({this.hourlyCents = 1600, this.overtimePercent = 150, this.payDay = 10});

  final int hourlyCents;

  /// 加班按正常时薪的百分之多少算，默认 150%
  final int overtimePercent;

  /// 每月几号发薪（记到账本时用）
  final int payDay;

  WorkSettings copyWith({int? hourlyCents, int? overtimePercent, int? payDay}) {
    return WorkSettings(
      hourlyCents: hourlyCents ?? this.hourlyCents,
      overtimePercent: overtimePercent ?? this.overtimePercent,
      payDay: payDay ?? this.payDay,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'hr': hourlyCents, 'ot': overtimePercent, 'pd': payDay};

  static WorkSettings fromJson(Object? raw) {
    if (raw is! Map) return const WorkSettings();
    return WorkSettings(
      hourlyCents: _int(raw['hr'], 1600),
      overtimePercent: _int(raw['ot'], 150),
      payDay: _int(raw['pd'], 10),
    );
  }
}

/// 一个月的小结
class WorkMonthSummary {
  const WorkMonthSummary({
    required this.shiftCount,
    required this.workMinutes,
    required this.payCents,
    required this.overtimeMinutes,
  });

  final int shiftCount;
  final int workMinutes;
  final int payCents;
  final int overtimeMinutes;

  bool get isEmpty => shiftCount == 0;

  /// 平均时薪（分/小时），没有工时时返回 0
  int get averageHourlyCents => workMinutes <= 0 ? 0 : (payCents * 60) ~/ workMinutes;
}

String _dateText(DateTime d) {
  final String m = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

DateTime? _parseDate(String raw) {
  final List<String> parts = raw.split('-');
  if (parts.length != 3) return null;
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  return DateTime(y, m, d);
}

int _int(Object? raw, int fallback) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? fallback;
  return fallback;
}
