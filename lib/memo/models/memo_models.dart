import 'package:flutter/foundation.dart';

import '../../data/note_doc.dart';
import '../../i18n/app_language.dart';

/// 三类记录：随手记 / 待办 / 日记
///
/// 三者共用一份数据与一条时间轴，只在字段使用上分工：
/// - 随手记：只有 [text]，没有标题，进页面就能写；
/// - 待办：[text] 是一条待办内容，另有 [done] / [doneAt] / [dueAt] / [sortIndex]；
/// - 日记：[title] 可选、[text] 是正文，一天可以有多篇。
enum MemoKind { quick, todo, diary }

extension MemoKindX on MemoKind {
  String get label {
    final bool en = LanguageStore.instance.isEnglish;
    switch (this) {
      case MemoKind.quick:
        return en ? 'Quick note' : '随手记';
      case MemoKind.todo:
        return en ? 'To-do' : '待办';
      case MemoKind.diary:
        return en ? 'Diary' : '日记';
    }
  }

  /// 卡片上的分类色点：与列表页其他地方共用同一套色相
  int get colorValue {
    switch (this) {
      case MemoKind.quick:
        return 0xFF4A7DFF;
      case MemoKind.todo:
        return 0xFFE0A33E;
      case MemoKind.diary:
        return 0xFF8B5CF6;
    }
  }

  static MemoKind fromName(String? name) {
    for (final MemoKind k in MemoKind.values) {
      if (k.name == name) return k;
    }
    return MemoKind.quick;
  }
}

/// 一条记录。`createdAt` 是归属日期（时间轴按它分组），`updatedAt` 是最后修改
/// 时间；两者都只由程序写入，界面上只能看、不能改。
@immutable
class MemoItem {
  const MemoItem({
    required this.id,
    required this.kind,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.done = false,
    this.doneAt,
    this.dueAt,
    this.sortIndex = 0,
    this.deletedAt,
  });

  final String id;
  final MemoKind kind;
  final String text;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool done;
  final DateTime? doneAt;
  final DateTime? dueAt;
  final int sortIndex;
  final DateTime? deletedAt;

  bool get deleted => deletedAt != null;

  /// 正文的纯文本形态。
  ///
  /// 日记的 `text` 存的是 `#xunji:doc:2:` 富文本（块 + 图片），随手记和待办仍是
  /// 纯文本；[NoteDoc.fromContent] 两种都能读（没有前缀就按换行拆段），
  /// 所以列表预览、搜索、导出、字数都走这里，不会把存储格式漏到界面上。
  String get body => NoteDoc.fromContent(text).toPlainText();

  /// 列表里显示的主标题：日记优先用标题，没写标题就用正文首行
  String get displayTitle {
    if (kind == MemoKind.diary && title.trim().isNotEmpty) return title.trim();
    final String first = body.trim().split('\n').first.trim();
    if (first.isNotEmpty) return first;
    return LanguageStore.instance.isEnglish ? '(Empty)' : '（空）';
  }

  /// 首行之外的剩余正文，用于卡片上那行灰字
  String get remainder {
    final String plain = body;
    final List<String> lines = plain.trim().split('\n');
    if (kind == MemoKind.diary && title.trim().isNotEmpty) return plain.trim();
    if (lines.length <= 1) return '';
    return lines.sublist(1).join(' ').trim();
  }

  MemoItem copyWith({
    String? id,
    MemoKind? kind,
    String? text,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? done,
    DateTime? doneAt,
    bool clearDoneAt = false,
    DateTime? dueAt,
    bool clearDueAt = false,
    int? sortIndex,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return MemoItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      text: text ?? this.text,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      done: done ?? this.done,
      doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
      dueAt: clearDueAt ? null : (dueAt ?? this.dueAt),
      sortIndex: sortIndex ?? this.sortIndex,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'kind': kind.name,
    'text': text,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'done': done,
    'doneAt': doneAt?.toIso8601String(),
    'dueAt': dueAt?.toIso8601String(),
    'sortIndex': sortIndex,
    'deletedAt': deletedAt?.toIso8601String(),
  };

  static MemoItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final String id = (raw['id'] as String?)?.trim() ?? '';
    if (id.isEmpty) return null;
    final DateTime? created = DateTime.tryParse(
      (raw['createdAt'] as String?) ?? '',
    );
    final DateTime? updated = DateTime.tryParse(
      (raw['updatedAt'] as String?) ?? '',
    );
    return MemoItem(
      id: id,
      kind: MemoKindX.fromName(raw['kind'] as String?),
      text: (raw['text'] as String?) ?? '',
      title: (raw['title'] as String?) ?? '',
      createdAt: created ?? DateTime.now(),
      updatedAt: updated ?? created ?? DateTime.now(),
      done: (raw['done'] as bool?) ?? false,
      doneAt: DateTime.tryParse((raw['doneAt'] as String?) ?? ''),
      dueAt: DateTime.tryParse((raw['dueAt'] as String?) ?? ''),
      sortIndex: (raw['sortIndex'] as num?)?.toInt() ?? 0,
      deletedAt: DateTime.tryParse((raw['deletedAt'] as String?) ?? ''),
    );
  }
}
