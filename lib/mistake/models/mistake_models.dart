import 'package:flutter/foundation.dart';

import '../../i18n/app_language.dart';

/// 错题本的数据模型
///
/// 这一版的核心不是「存图」，而是「录入 → 三天后重做 → 一周后再重做 →
/// 标掌握」这条链路，所以每道题都带 [ReviewStage] 与 [nextReviewAt]。
/// 图片只存文件名，绝对路径由目录拼出来：备份/恢复换手机时文件名仍然有效。

/// 错因：只留四类，够用来筛「概念不清」和「粗心」这两类最该回头看的错
enum MistakeCause { concept, calculation, careless, unknown }

extension MistakeCauseX on MistakeCause {
  String get label {
    final bool en = LanguageStore.instance.isEnglish;
    switch (this) {
      case MistakeCause.concept:
        return en ? 'Concept unclear' : '概念不清';
      case MistakeCause.calculation:
        return en ? 'Calculation error' : '计算失误';
      case MistakeCause.careless:
        return en ? 'Careless misread' : '粗心看错';
      case MistakeCause.unknown:
        return en ? 'No idea at all' : '完全不会';
    }
  }

  String get shortLabel {
    final bool en = LanguageStore.instance.isEnglish;
    switch (this) {
      case MistakeCause.concept:
        return en ? 'Concept' : '概念';
      case MistakeCause.calculation:
        return en ? 'Calculation' : '计算';
      case MistakeCause.careless:
        return en ? 'Careless' : '粗心';
      case MistakeCause.unknown:
        return en ? 'Unknown' : '不会';
    }
  }

  static MistakeCause parse(Object? raw) {
    if (raw is String) {
      for (final MistakeCause c in MistakeCause.values) {
        if (c.name == raw) return c;
      }
    }
    return MistakeCause.unknown;
  }
}

/// 复习阶段：第一次三天后、第二次一周后、两次都过就标掌握
enum ReviewStage { first, second, mastered }

extension ReviewStageX on ReviewStage {
  String get label {
    final bool en = LanguageStore.instance.isEnglish;
    switch (this) {
      case ReviewStage.first:
        return en ? 'In 3 days' : '三天后';
      case ReviewStage.second:
        return en ? 'In a week' : '一周后';
      case ReviewStage.mastered:
        return en ? 'Mastered' : '已掌握';
    }
  }

  static ReviewStage parse(Object? raw) {
    if (raw is String) {
      for (final ReviewStage s in ReviewStage.values) {
        if (s.name == raw) return s;
      }
    }
    return ReviewStage.first;
  }
}

@immutable
class MistakeItem {
  const MistakeItem({
    required this.id,
    required this.title,
    this.subject = '',
    this.chapter = '',
    this.tags = const <String>[],
    this.cause = MistakeCause.unknown,
    this.question = '',
    this.promptImage = '',
    this.answerImage = '',
    this.answerText = '',
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.wrongCount = 0,
    this.stage = ReviewStage.first,
    this.nextReviewAt,
    this.lastReviewAt,
  });

  final String id;

  /// 列表与搜索里显示的一行标题，录入时不填就自动从题干里取
  final String title;
  final String subject;
  final String chapter;
  final List<String> tags;
  final MistakeCause cause;

  /// 纯文字题干（没有题干图时用它）
  final String question;

  /// 题干图 / 答案图的文件名（不是绝对路径）
  final String promptImage;
  final String answerImage;

  /// 纯文字答案
  final String answerText;

  /// 错因复盘、正确思路这类补充
  final String note;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// 重做时「还错」的累计次数，统计页按它排反复错
  final int wrongCount;

  final ReviewStage stage;

  /// 下一次要重做的时间；已掌握时是 null
  final DateTime? nextReviewAt;

  final DateTime? lastReviewAt;

  bool get mastered => stage == ReviewStage.mastered;

  bool get hasPrompt => promptImage.isNotEmpty || question.trim().isNotEmpty;

  bool get hasAnswer => answerImage.isNotEmpty || answerText.trim().isNotEmpty;

  bool dueAt(DateTime now) {
    if (mastered) return false;
    final DateTime? next = nextReviewAt;
    return next != null && !next.isAfter(now);
  }

  MistakeItem copyWith({
    String? title,
    String? subject,
    String? chapter,
    List<String>? tags,
    MistakeCause? cause,
    String? question,
    String? promptImage,
    String? answerImage,
    String? answerText,
    String? note,
    DateTime? updatedAt,
    int? wrongCount,
    ReviewStage? stage,
    DateTime? nextReviewAt,
    bool clearNextReview = false,
    DateTime? lastReviewAt,
  }) {
    return MistakeItem(
      id: id,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      chapter: chapter ?? this.chapter,
      tags: tags ?? this.tags,
      cause: cause ?? this.cause,
      question: question ?? this.question,
      promptImage: promptImage ?? this.promptImage,
      answerImage: answerImage ?? this.answerImage,
      answerText: answerText ?? this.answerText,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      wrongCount: wrongCount ?? this.wrongCount,
      stage: stage ?? this.stage,
      nextReviewAt: clearNextReview ? null : (nextReviewAt ?? this.nextReviewAt),
      lastReviewAt: lastReviewAt ?? this.lastReviewAt,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'subject': subject,
    'chapter': chapter,
    'tags': tags,
    'cause': cause.name,
    'question': question,
    'promptImage': promptImage,
    'answerImage': answerImage,
    'answerText': answerText,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'wrongCount': wrongCount,
    'stage': stage.name,
    'nextReviewAt': nextReviewAt?.toIso8601String(),
    'lastReviewAt': lastReviewAt?.toIso8601String(),
  };

  static MistakeItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? createdAt = raw['createdAt'];
    if (id is! String || id.isEmpty) return null;
    final DateTime created = _parseTime(createdAt) ?? DateTime.now();
    final Object? tags = raw['tags'];
    return MistakeItem(
      id: id,
      title: (raw['title'] as String?) ?? '',
      subject: (raw['subject'] as String?) ?? '',
      chapter: (raw['chapter'] as String?) ?? '',
      tags: tags is List
          ? tags.map((Object? e) => e?.toString().trim() ?? '').where((String e) => e.isNotEmpty).toList()
          : const <String>[],
      cause: MistakeCauseX.parse(raw['cause']),
      question: (raw['question'] as String?) ?? '',
      promptImage: (raw['promptImage'] as String?) ?? '',
      answerImage: (raw['answerImage'] as String?) ?? '',
      answerText: (raw['answerText'] as String?) ?? '',
      note: (raw['note'] as String?) ?? '',
      createdAt: created,
      updatedAt: _parseTime(raw['updatedAt']) ?? created,
      wrongCount: (raw['wrongCount'] as num?)?.toInt() ?? 0,
      stage: ReviewStageX.parse(raw['stage']),
      nextReviewAt: _parseTime(raw['nextReviewAt']),
      lastReviewAt: _parseTime(raw['lastReviewAt']),
    );
  }

  static DateTime? _parseTime(Object? raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }
}

/// 一次重做记录：只用来算「本周重做多少、会了多少」，不参与排期
@immutable
class ReviewLog {
  const ReviewLog({required this.itemId, required this.at, required this.known});

  final String itemId;
  final DateTime at;
  final bool known;

  Map<String, Object?> toJson() => <String, Object?>{'itemId': itemId, 'at': at.toIso8601String(), 'known': known};

  static ReviewLog? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final DateTime? at = MistakeItem._parseTime(raw['at']);
    if (at == null) return null;
    return ReviewLog(itemId: (raw['itemId'] as String?) ?? '', at: at, known: raw['known'] == true);
  }
}
