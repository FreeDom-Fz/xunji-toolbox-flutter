import '../../i18n/app_language.dart';

/// 工时与工资模块的领域模型
///
/// 金额一律「分」的 int、时长一律「分钟」的 int，和记账模块同一口径。
/// 一条班次同时记录正常工时与加班工时，分别乘各自的时薪，不再用全局百分比。
class WorkShift {
  const WorkShift({
    required this.id,
    required this.day,
    this.normalMinutes = 0,
    this.overtimeMinutes = 0,
    this.normalHourlyCents = 1600,
    this.overtimeHourlyCents = 2400,
    this.startMinute,
    this.endMinute,
    this.breakMinutes = 0,
    this.note = '',
  });

  final String id;

  /// 上班那天（只取日期）
  final DateTime day;

  /// 正常工时与加班工时，互不重叠；工资分两段计算后相加。
  final int normalMinutes;
  final int overtimeMinutes;

  final int normalHourlyCents;
  final int overtimeHourlyCents;

  /// 旧数据保留的上下班时刻，仅用于展示与迁移；新记录可以不填。
  final int? startMinute;
  final int? endMinute;
  final int breakMinutes;

  final String note;

  int get totalMinutes => normalMinutes + overtimeMinutes;

  bool get hasNormal => normalMinutes > 0;

  bool get hasOvertime => overtimeMinutes > 0;

  bool get hasTimes => startMinute != null && endMinute != null;

  /// 用于旧字段 `k` 与搜索标识，不参与工资计算。
  String get kindName {
    if (hasNormal && hasOvertime) return 'mixed';
    return hasOvertime ? 'overtime' : 'normal';
  }

  String get kindLabel {
    final bool en = LanguageStore.instance.isEnglish;
    if (hasNormal && hasOvertime) return en ? 'Regular + Overtime' : '正常 + 加班';
    return hasOvertime
        ? (en ? 'Overtime' : '加班')
        : (en ? 'Regular' : '正常');
  }

  WorkShift copyWith({
    DateTime? day,
    int? normalMinutes,
    int? overtimeMinutes,
    int? normalHourlyCents,
    int? overtimeHourlyCents,
    int? startMinute,
    int? endMinute,
    int? breakMinutes,
    String? note,
  }) {
    return WorkShift(
      id: id,
      day: day ?? this.day,
      normalMinutes: normalMinutes ?? this.normalMinutes,
      overtimeMinutes: overtimeMinutes ?? this.overtimeMinutes,
      normalHourlyCents: normalHourlyCents ?? this.normalHourlyCents,
      overtimeHourlyCents: overtimeHourlyCents ?? this.overtimeHourlyCents,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = <String, dynamic>{
      'id': id,
      'd': _dateText(day),
      'nm': normalMinutes,
      'om': overtimeMinutes,
      'nhr': normalHourlyCents,
      'othr': overtimeHourlyCents,
      'br': breakMinutes,
      'note': note,
      // 旧版本只认 hr / k，保留一份降级字段；新版本计算不读它们。
      'hr': normalHourlyCents,
      'k': hasOvertime && !hasNormal ? 'overtime' : 'normal',
    };
    if (startMinute != null) json['st'] = startMinute;
    if (endMinute != null) json['en'] = endMinute;
    return json;
  }

  static WorkShift? fromJson(
    Object? raw, {
    int defaultNormalHourlyCents = 1600,
    int defaultOvertimeHourlyCents = 2400,
  }) {
    if (raw is! Map) return null;
    final String id = (raw['id'] ?? '') as String;
    final DateTime? day = _parseDate((raw['d'] ?? '') as String);
    if (id.isEmpty || day == null) return null;

    final bool hasNewFields =
        raw.containsKey('nm') || raw.containsKey('om') || raw.containsKey('nhr') || raw.containsKey('othr');
    if (hasNewFields) {
      final int? st = raw.containsKey('st') ? _int(raw['st'], 0) : null;
      final int? en = raw.containsKey('en') ? _int(raw['en'], 0) : null;
      return WorkShift(
        id: id,
        day: day,
        normalMinutes: _nonNegative(raw['nm']),
        overtimeMinutes: _nonNegative(raw['om']),
        normalHourlyCents: _positive(raw['nhr'], defaultNormalHourlyCents),
        overtimeHourlyCents: _nonNegativeOr(raw['othr'], defaultOvertimeHourlyCents),
        startMinute: st,
        endMinute: en,
        breakMinutes: _nonNegative(raw['br']),
        note: (raw['note'] ?? '') as String,
      );
    }

    // 旧格式：一条班次只有正常/加班二选一，加班用全局百分比。
    final int start = _int(raw['st'], 480);
    final int end = _int(raw['en'], 1080);
    final int brk = _nonNegative(raw['br']);
    int span = end - start;
    if (span < 0) span += 24 * 60;
    final int net = span - brk < 0 ? 0 : span - brk;
    final bool overtime = (raw['k'] ?? 'normal') == 'overtime';
    final int rate = _positive(raw['hr'], defaultNormalHourlyCents);
    return WorkShift(
      id: id,
      day: day,
      normalMinutes: overtime ? 0 : net,
      overtimeMinutes: overtime ? net : 0,
      normalHourlyCents: rate,
      overtimeHourlyCents: defaultOvertimeHourlyCents,
      startMinute: start,
      endMinute: end,
      breakMinutes: brk,
      note: (raw['note'] ?? '') as String,
    );
  }
}

/// 工时模块的设置：默认正常时薪、默认加班时薪、发薪日
class WorkSettings {
  const WorkSettings({this.normalHourlyCents = 1600, this.overtimeHourlyCents = 2400, this.payDay = 10});

  final int normalHourlyCents;

  /// 加班时薪直接填写，不按正常时薪的百分比推算。
  final int overtimeHourlyCents;

  /// 每月几号发薪（记到账本时用）
  final int payDay;

  WorkSettings copyWith({int? normalHourlyCents, int? overtimeHourlyCents, int? payDay}) {
    return WorkSettings(
      normalHourlyCents: normalHourlyCents ?? this.normalHourlyCents,
      overtimeHourlyCents: overtimeHourlyCents ?? this.overtimeHourlyCents,
      payDay: payDay ?? this.payDay,
    );
  }

  Map<String, dynamic> toJson() {
    final int legacyPercent = normalHourlyCents <= 0 ? 150 : (overtimeHourlyCents * 100 / normalHourlyCents).round();
    return <String, dynamic>{
      'nhr': normalHourlyCents,
      'othr': overtimeHourlyCents,
      'pd': payDay,
      // 旧版本兼容字段；新版本不读。
      'hr': normalHourlyCents,
      'ot': legacyPercent,
    };
  }

  static WorkSettings fromJson(Object? raw) {
    if (raw is! Map) return const WorkSettings();
    final int normal = _positive(raw['nhr'], _positive(raw['hr'], 1600));
    final int overtime = raw.containsKey('othr')
        ? _nonNegativeOr(raw['othr'], 2400)
        : (normal * _int(raw['ot'], 150)) ~/ 100;
    return WorkSettings(normalHourlyCents: normal, overtimeHourlyCents: overtime, payDay: _int(raw['pd'], 10));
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

int _nonNegative(Object? raw) {
  final int value = _int(raw, 0);
  return value < 0 ? 0 : value;
}

int _positive(Object? raw, int fallback) {
  final int value = _int(raw, fallback);
  return value <= 0 ? fallback : value;
}

int _nonNegativeOr(Object? raw, int fallback) {
  final int value = _int(raw, fallback);
  return value < 0 ? 0 : value;
}
