import '../../i18n/app_language.dart';
import '../models/mistake_models.dart';

const List<String> _monthsEn = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// 错题本的排期与显示口径（纯函数，方便测试）
///
/// 排期故意做得「笨」：第一次三天后、第二次一周后，两次都过就掌握。
/// 不做 SM-2 的参数化间隔，也不按「今天新增多少」限流——自用工具，
/// 规则可解释比算法先进更重要。
class MistakeEngine {
  MistakeEngine._();

  /// 提醒统一落在当天 09:00；晚上录入的题不会在半夜响
  static const int reviewHour = 9;

  static DateTime atNine(DateTime day) => DateTime(day.year, day.month, day.day, reviewHour);

  /// 录入后的第一次：三天后的 09:00；如果这个点已经过去（比如凌晨录入当天的
  /// 09:00 还没到就不会过期），就往后再推一天，保证下一次一定在未来
  static DateTime firstDue(DateTime createdAt, {DateTime? now}) {
    final DateTime base = now ?? createdAt;
    DateTime due = atNine(createdAt.add(const Duration(days: 3)));
    while (!due.isAfter(base)) {
      due = atNine(due.add(const Duration(days: 1)));
    }
    return due;
  }

  /// 「还错」：重新排三天后；「会了」：第一次进一周后，第二次直接掌握
  static MistakeItem afterReview(MistakeItem item, {required bool known, required DateTime now}) {
    if (!known) {
      return item.copyWith(
        wrongCount: item.wrongCount + 1,
        stage: ReviewStage.first,
        nextReviewAt: _future(now, 3, now),
        lastReviewAt: now,
        updatedAt: now,
      );
    }
    if (item.stage == ReviewStage.first) {
      return item.copyWith(
        stage: ReviewStage.second,
        nextReviewAt: _future(now, 7, now),
        lastReviewAt: now,
        updatedAt: now,
      );
    }
    return item.copyWith(stage: ReviewStage.mastered, clearNextReview: true, lastReviewAt: now, updatedAt: now);
  }

  static DateTime _future(DateTime from, int days, DateTime now) {
    DateTime due = atNine(from.add(Duration(days: days)));
    while (!due.isAfter(now)) {
      due = atNine(due.add(const Duration(days: 1)));
    }
    return due;
  }

  /// 掌握后再想练：从今天起重新走一轮三天后
  static MistakeItem reArm(MistakeItem item, {required DateTime now}) {
    return item.copyWith(
      stage: ReviewStage.first,
      nextReviewAt: _future(now, 3, now),
      lastReviewAt: null,
      updatedAt: now,
    );
  }

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// 列表右侧的状态文案
  static String statusText(MistakeItem item, DateTime now) {
    final bool en = LanguageStore.instance.isEnglish;
    if (item.mastered) return en ? 'Mastered' : '已掌握';
    final DateTime? next = item.nextReviewAt;
    if (next == null) return en ? 'Not scheduled' : '未排期';
    if (sameDay(next, now)) return en ? 'Redo today' : '今天重做';
    if (next.isBefore(atNine(now))) {
      return en ? 'Overdue · ${dayText(next, now)}' : '已过期 ${dayText(next, now)}';
    }
    return en ? 'Redo · ${dayText(next, now)}' : '${dayText(next, now)} 重做';
  }

  /// 9/17 这种短日期；跨年带上年份。英文走 `Sep 17` / `Sep 17, 2025`
  static String dayText(DateTime time, DateTime now) {
    if (LanguageStore.instance.isEnglish) {
      final String md = '${_monthsEn[time.month - 1]} ${time.day}';
      return time.year == now.year ? md : '$md, ${time.year}';
    }
    if (time.year == now.year) return '${time.month}/${time.day}';
    return '${time.year}/${time.month}/${time.day}';
  }

  /// 录入不填标题时自动取：题干首行 → 科目 + 日期
  static String suggestedTitle({
    required String question,
    required String subject,
    required String chapter,
    required DateTime now,
  }) {
    final String line = question
        .split('\n')
        .map((String e) => e.trim())
        .firstWhere((String e) => e.isNotEmpty, orElse: () => '');
    if (line.isNotEmpty) {
      return line.length > 24 ? '${line.substring(0, 24)}…' : line;
    }
    final String tail = '${now.month} 月 ${now.day} 日';
    if (chapter.trim().isNotEmpty) {
      return '${subject.isEmpty ? '错题' : subject} · $chapter';
    }
    if (subject.trim().isNotEmpty) return '$subject · $tail';
    return '错题 · $tail';
  }

  /// 本周从周一零点算
  static DateTime weekStart(DateTime now) {
    final DateTime day = DateTime(now.year, now.month, now.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  static List<String> defaultSubjects() => const <String>['数学', '语文', '英语', '物理', '化学', '生物', '编程', '专业课'];

  /// 默认科目的英文名：只影响显示，写进题目仍是中文科目
  static String subjectLabel(String zh) {
    if (!LanguageStore.instance.isEnglish) return zh;
    return switch (zh) {
      '数学' => 'Math',
      '语文' => 'Chinese',
      '英语' => 'English',
      '物理' => 'Physics',
      '化学' => 'Chemistry',
      '生物' => 'Biology',
      '编程' => 'Programming',
      '专业课' => 'Coursework',
      '未分科目' => 'Unassigned',
      _ => zh,
    };
  }
}
