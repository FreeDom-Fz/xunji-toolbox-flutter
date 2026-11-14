import '../countdown/data/countdown_export.dart';
import '../countdown/data/countdown_store.dart';
import '../ledger/data/ledger_export.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_export.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_export.dart';
import '../mistake/data/mistake_store.dart';

/// 可导出的四类数据。计算器、专注、工时、体重训练暂不在这里：
/// 前者的数据是临时算式，后三者还没有稳定的明细导出字段。
enum DataExportKind { ledger, memo, countdown, mistake }

extension DataExportKindX on DataExportKind {
  String get label {
    switch (this) {
      case DataExportKind.ledger:
        return '记账';
      case DataExportKind.memo:
        return '极简便签';
      case DataExportKind.countdown:
        return '倒计时与纪念日';
      case DataExportKind.mistake:
        return '错题本';
    }
  }

  String get description {
    switch (this) {
      case DataExportKind.ledger:
        return '全部账本的流水；金额是不带货币符号的纯数字';
      case DataExportKind.memo:
        return '便签、日记与待办；回收站里的条目也会导出';
      case DataExportKind.countdown:
        return '进行中与已归档的条目；日期、农历、提醒都保留';
      case DataExportKind.mistake:
        return '题干、答案、错因与复习排期；图片只记文件名';
    }
  }
}

enum DataExportFormat { csv, json }

extension DataExportFormatX on DataExportFormat {
  String get label => this == DataExportFormat.csv ? 'CSV' : 'JSON';

  String get hint => this == DataExportFormat.csv ? '表格' : '完整字段';
}

/// 四类导出的统一入口：只负责加载、计数与转发，编码仍在各模块自己的 exporter
class DataExportService {
  DataExportService._();

  static const List<DataExportKind> kinds = <DataExportKind>[
    DataExportKind.ledger,
    DataExportKind.memo,
    DataExportKind.countdown,
    DataExportKind.mistake,
  ];

  static Future<void> ensureLoaded() async {
    if (!LedgerStore.instance.loaded) await LedgerStore.instance.load();
    if (!MemoStore.instance.loaded) await MemoStore.instance.load();
    if (!CountdownStore.instance.loaded) await CountdownStore.instance.load();
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
  }

  static int countOf(DataExportKind kind) {
    switch (kind) {
      case DataExportKind.ledger:
        return LedgerStore.instance.allEntries.length;
      case DataExportKind.memo:
        return MemoStore.instance.allItems.length;
      case DataExportKind.countdown:
        return CountdownStore.instance.allEvents.length;
      case DataExportKind.mistake:
        return MistakeStore.instance.total;
    }
  }

  static String summaryOf(DataExportKind kind) {
    switch (kind) {
      case DataExportKind.ledger:
        final int books = LedgerStore.instance.books.length;
        return '${countOf(kind)} 笔流水 · $books 个账本';
      case DataExportKind.memo:
        final int trashed = MemoStore.instance.trashedItems.length;
        return trashed == 0 ? '${countOf(kind)} 条记录' : '${countOf(kind)} 条记录 · 回收站 $trashed 条';
      case DataExportKind.countdown:
        final CountdownStore store = CountdownStore.instance;
        return '${store.activeEvents.length} 个进行中 · ${store.archivedEvents.length} 个已归档';
      case DataExportKind.mistake:
        final MistakeStore store = MistakeStore.instance;
        return '${store.total} 道题 · ${store.masteredCount} 道已掌握';
    }
  }

  static Future<String?> share(DataExportKind kind, DataExportFormat format) async {
    await ensureLoaded();
    final bool csv = format == DataExportFormat.csv;
    switch (kind) {
      case DataExportKind.ledger:
        final LedgerStore store = LedgerStore.instance;
        return csv ? LedgerExport.shareCsv(store.allEntries, store) : LedgerExport.shareBackup(store.backupJson());
      case DataExportKind.memo:
        final MemoStore store = MemoStore.instance;
        return csv ? MemoExport.shareCsv(store) : MemoExport.shareBackup(store);
      case DataExportKind.countdown:
        final CountdownStore store = CountdownStore.instance;
        return csv ? CountdownExport.shareCsv(store) : CountdownExport.shareBackup(store);
      case DataExportKind.mistake:
        final MistakeStore store = MistakeStore.instance;
        return csv ? MistakeExport.shareCsv(store) : MistakeExport.shareJson(store);
    }
  }
}
