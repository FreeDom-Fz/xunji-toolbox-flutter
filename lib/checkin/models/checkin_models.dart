// 打卡模块的数据模型。
//
// 一个打卡项只记三件事：叫什么、用什么图标、哪些天打过卡。频率不建模，
// 因为“每天一次”已经是打卡最常见的口径，多出来的规则会让列表和日历都变复杂。

String checkInDayKey(DateTime day) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${day.year}-${two(day.month)}-${two(day.day)}';
}

DateTime checkInDayOnly(DateTime day) => DateTime(day.year, day.month, day.day);

DateTime? checkInParseDay(String key) {
  final DateTime? parsed = DateTime.tryParse(key);
  if (parsed == null) return null;
  return checkInDayOnly(parsed);
}

class CheckInHabit {
  CheckInHabit({
    required this.id,
    required this.name,
    required this.icon,
    required this.createdAt,
    required Set<String> days,
  }) : days = <String>{
         for (final String day in days)
           if (_validDayKey(day)) day,
       };

  final String id;
  final String name;
  final String icon;
  final DateTime createdAt;

  /// `yyyy-MM-dd` 形式的日期集合；只表示“这一天打过卡”，不带具体时刻。
  final Set<String> days;

  bool get isEmpty => days.isEmpty;

  int get totalDays => days.length;

  bool checkedOn(DateTime day) => days.contains(checkInDayKey(day));

  DateTime? get lastChecked {
    if (days.isEmpty) return null;
    final List<String> sorted = days.toList()..sort();
    return checkInParseDay(sorted.last);
  }

  CheckInHabit copyWith({String? name, String? icon, Set<String>? days}) {
    return CheckInHabit(
      id: id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      createdAt: createdAt,
      days: days ?? this.days,
    );
  }

  Map<String, Object?> toJson() {
    final List<String> sorted = days.toList()..sort();
    return <String, Object?>{
      'id': id,
      'name': name,
      'icon': icon,
      'createdAt': createdAt.toIso8601String(),
      'days': sorted,
    };
  }

  static CheckInHabit? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? name = raw['name'];
    if (id is! String || id.trim().isEmpty || name is! String || name.trim().isEmpty) return null;
    final DateTime createdAt = DateTime.tryParse((raw['createdAt'] as String?) ?? '') ?? DateTime.now();
    final Object? rawDays = raw['days'];
    final Set<String> days = <String>{};
    if (rawDays is List) {
      for (final Object? day in rawDays) {
        if (day is String && _validDayKey(day)) days.add(day);
      }
    }
    return CheckInHabit(
      id: id.trim(),
      name: name.trim(),
      icon: (raw['icon'] as String?)?.trim().isNotEmpty == true ? (raw['icon'] as String).trim() : 'check',
      createdAt: createdAt,
      days: days,
    );
  }

  static bool _validDayKey(String key) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) return false;
    final DateTime? parsed = DateTime.tryParse(key);
    return parsed != null && checkInDayKey(parsed) == key;
  }
}

/// 新建 / 编辑弹层交回的结果
class CheckInDraft {
  const CheckInDraft({required this.name, required this.icon});

  final String name;
  final String icon;
}

/// 打卡项的统计口径，页面和搜索共用
class CheckInStats {
  const CheckInStats({required this.current, required this.longest, required this.total, required this.thisMonth});

  final int current;
  final int longest;
  final int total;
  final int thisMonth;
}
