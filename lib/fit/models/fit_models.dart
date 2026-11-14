/// 体重与训练记录模块的领域模型
///
/// 体重用「0.1 公斤」的 int 存（`tenthKg`），避免浮点误差又保留一位小数；
/// 训练量 = 组数 × 次数 × 重量，重量同样按 0.1 公斤存。
class WeightRecord {
  const WeightRecord({required this.id, required this.day, required this.tenthKg, this.note = ''});

  final String id;
  final DateTime day;

  /// 体重，单位 0.1 公斤（600 = 60.0 kg）
  final int tenthKg;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{'id': id, 'd': _dateText(day), 'kg': tenthKg, 'note': note};

  static WeightRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = (raw['id'] ?? '') as String;
    final DateTime? day = _parseDate((raw['d'] ?? '') as String);
    final int tenthKg = raw['kg'] is int ? raw['kg'] as int : 0;
    if (id.isEmpty || day == null || tenthKg <= 0) return null;
    return WeightRecord(id: id, day: day, tenthKg: tenthKg, note: (raw['note'] ?? '') as String);
  }
}

class WorkoutRecord {
  const WorkoutRecord({
    required this.id,
    required this.day,
    required this.name,
    this.sets = 0,
    this.reps = 0,
    this.weightTenthKg = 0,
    this.minutes = 0,
    this.note = '',
  });

  final String id;
  final DateTime day;
  final String name;
  final int sets;
  final int reps;
  final int weightTenthKg;
  final int minutes;
  final String note;

  /// 总容量（0.1 公斤）：组数 × 次数 × 重量；自重组（重量 0）为 0
  int get volumeTenthKg => sets * reps * weightTenthKg;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'd': _dateText(day),
    'n': name,
    's': sets,
    'r': reps,
    'w': weightTenthKg,
    'min': minutes,
    'note': note,
  };

  static WorkoutRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = (raw['id'] ?? '') as String;
    final DateTime? day = _parseDate((raw['d'] ?? '') as String);
    final String name = (raw['n'] ?? '') as String;
    if (id.isEmpty || day == null || name.isEmpty) return null;
    int pick(Object? v, int fallback) => v is int ? v : fallback;
    return WorkoutRecord(
      id: id,
      day: day,
      name: name,
      sets: pick(raw['s'], 0),
      reps: pick(raw['r'], 0),
      weightTenthKg: pick(raw['w'], 0),
      minutes: pick(raw['min'], 0),
      note: (raw['note'] ?? '') as String,
    );
  }
}

class FitSettings {
  const FitSettings({this.goalTenthKg = 0, this.heightCm = 0});

  /// 目标体重（0 = 没设）
  final int goalTenthKg;
  final int heightCm;

  FitSettings copyWith({int? goalTenthKg, int? heightCm}) =>
      FitSettings(goalTenthKg: goalTenthKg ?? this.goalTenthKg, heightCm: heightCm ?? this.heightCm);

  Map<String, dynamic> toJson() => <String, dynamic>{'goal': goalTenthKg, 'h': heightCm};

  static FitSettings fromJson(Object? raw) {
    if (raw is! Map) return const FitSettings();
    int pick(Object? v, int fallback) => v is int ? v : fallback;
    return FitSettings(goalTenthKg: pick(raw['goal'], 0), heightCm: pick(raw['h'], 0));
  }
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
