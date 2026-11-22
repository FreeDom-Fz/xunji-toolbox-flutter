import 'dart:convert';

import '../data/mistake_store.dart';
import '../models/mistake_models.dart';
import '../services/mistake_native.dart';
import '../../export/export_writer.dart';
import '../../i18n/app_language.dart';
import '../../services/transfer_service.dart';

/// 错题本导出：CSV 给表格工具看，JSON 保留完整字段与重做日志
///
/// 图片字段只写文件名，不写绝对路径：换手机后路径会变，文件名仍然有效。
class MistakeExport {
  MistakeExport._();

  /// 列序固定：标题 / 科目 / 章节 / 标签 / 错因 / 阶段 / 还错次数 /
  /// 录入 / 修改 / 下次复习 / 最近重做 / 题干 / 答案 / 复盘 / 题干图 / 答案图 / 编号
  static const List<String> columns = <String>[
    '标题',
    '科目',
    '章节',
    '标签',
    '错因',
    '阶段',
    '还错次数',
    '录入时间',
    '最后修改',
    '下次复习',
    '最近重做',
    '题干',
    '答案',
    '复盘',
    '题干图',
    '答案图',
    '编号',
  ];

  /// 英文界面下导出的表头与分隔符；中文态保持原表头，便于既有表格模板沿用
  static const List<String> _columnsEn = <String>[
    'Title',
    'Subject',
    'Chapter',
    'Tags',
    'Cause',
    'Stage',
    'Misses',
    'Created',
    'Updated',
    'Next review',
    'Last redo',
    'Question',
    'Answer',
    'Note',
    'Question image',
    'Answer image',
    'ID',
  ];

  static List<String> _columns() => LanguageStore.instance.isEnglish ? _columnsEn : columns;

  static String buildCsv(MistakeStore store) {
    final bool en = LanguageStore.instance.isEnglish;
    return ExportWriter.csv(<Iterable<String>>[
      _columns(),
      for (final MistakeItem e in store.items)
        <String>[
          e.title,
          e.subject,
          e.chapter,
          e.tags.join(en ? ', ' : '、'),
          e.cause.label,
          e.stage.label,
          '${e.wrongCount}',
          ExportWriter.dateTime(e.createdAt),
          ExportWriter.dateTime(e.updatedAt),
          ExportWriter.dateTime(e.nextReviewAt),
          ExportWriter.dateTime(e.lastReviewAt),
          e.question,
          e.answerText,
          e.note,
          e.promptImage,
          e.answerImage,
          e.id,
        ],
    ]);
  }

  /// 明文导出结构：字段与库内一致，另外带上重做日志；不含提醒设置
  ///
  /// 不用 `backupJson()`，因为那份是给恢复用的，带 `savedAt` 这种每次都会变的字段。
  static String buildJson(MistakeStore store) {
    final List<MistakeItem> items = store.items;
    final Map<String, Object?> payload = <String, Object?>{
      'format': 'xunjin-mistake-export',
      'v': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': items.length,
      'items': items.map((MistakeItem e) => e.toJson()).toList(growable: false),
      'reviewLog': store.logs.map((ReviewLog e) => e.toJson()).toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<String?> shareCsv(MistakeStore store) {
    final bool en = LanguageStore.instance.isEnglish;
    return ExportWriter.shareText(
      content: buildCsv(store),
      fileName: en ? 'Xunji-Mistakes-${ExportWriter.stamp()}.csv' : '寻烬-错题本-${ExportWriter.stamp()}.csv',
      mime: 'text/csv',
    );
  }

  static Future<String?> shareJson(MistakeStore store) {
    final bool en = LanguageStore.instance.isEnglish;
    return ExportWriter.shareText(
      content: buildJson(store),
      fileName: en ? 'Xunji-Mistakes-backup-${ExportWriter.stamp()}.json' : '寻烬-错题本备份-${ExportWriter.stamp()}.json',
      mime: 'application/json',
    );
  }

  /// 整包 zip：题目 JSON + 全部图片，换手机可整体恢复。
  /// 导出数据页与错题本共用，原来这段逻辑长在错题本页面里。
  static Future<String?> shareZip(MistakeStore store) async {
    final List<String> images = <String>[];
    for (final MistakeItem e in store.allItems) {
      if (e.promptImage.isNotEmpty) images.add(e.promptImage);
      if (e.answerImage.isNotEmpty) images.add(e.answerImage);
    }
    final bool en = LanguageStore.instance.isEnglish;
    String two(int v) => v.toString().padLeft(2, '0');
    final DateTime now = DateTime.now();
    final String fileName = en
        ? 'Xunji-Mistakes-${now.year}${two(now.month)}${two(now.day)}.zip'
        : '寻烬-错题本-${now.year}${two(now.month)}${two(now.day)}.zip';
    final String? path = await MistakeNative.exportZip(
      json: store.backupJson(),
      images: images,
      fileName: fileName,
    );
    if (path == null) return null;
    final bool ok = await TransferService.shareFile(
      path: path,
      mime: 'application/zip',
      title: fileName,
    );
    return ok ? path : null;
  }
}
