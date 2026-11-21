import '../countdown/data/countdown_export.dart';
import '../i18n/app_language.dart';
import '../countdown/data/countdown_store.dart';
import '../ledger/data/ledger_export.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_export.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_export.dart';
import '../mistake/data/mistake_store.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 可导出的四类数据。计算器、专注、工时、体重训练暂不在这里：
/// 前者的数据是临时算式，后三者还没有稳定的明细导出字段。
enum DataExportKind { ledger, memo, countdown, mistake }

extension DataExportKindX on DataExportKind {
  String get label {
    switch (this) {
      case DataExportKind.ledger:
        return _s('记账', 'Ledger');
      case DataExportKind.memo:
        return _s('极简便签', 'Notes');
      case DataExportKind.countdown:
        return _s('倒计时与纪念日', 'Countdowns');
      case DataExportKind.mistake:
        return _s('错题本', 'Mistakes');
    }
  }

  String get description {
    switch (this) {
      case DataExportKind.ledger:
        return _s('全部账本的流水；金额是不带货币符号的纯数字',
            'Flows from every ledger; amounts are plain numbers without a currency symbol');
      case DataExportKind.memo:
        return _s('便签、日记与待办；回收站里的条目也会导出',
            'Notes, diaries and to-dos; items in the recycle bin are exported as well');
      case DataExportKind.countdown:
        return _s('进行中与已归档的条目；日期、农历、提醒都保留',
            'Active and archived entries; dates, lunar dates and reminders are all kept');
      case DataExportKind.mistake:
        return _s('题干、答案、错因与复习排期；图片只记文件名',
            'Question, answer, cause and review schedule; images are recorded by file name only');
    }
  }
}

enum DataExportFormat { csv, json }

extension DataExportFormatX on DataExportFormat {
  String get label => this == DataExportFormat.csv ? 'CSV' : 'JSON';

  String get hint => this == DataExportFormat.csv ? _s('表格', 'Table') : _s('完整字段', 'All fields');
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
        final int n = countOf(kind);
        if (!_en) return '$n 笔流水 · $books 个账本';
        return '$n flow${n == 1 ? '' : 's'} · $books ledger${books == 1 ? '' : 's'}';
      case DataExportKind.memo:
        final int trashed = MemoStore.instance.trashedItems.length;
        final int n = countOf(kind);
        if (_en) {
          return trashed == 0
              ? '$n note${n == 1 ? '' : 's'}'
              : '$n note${n == 1 ? '' : 's'} · $trashed in the recycle bin';
        }
        return trashed == 0 ? '$n 条记录' : '$n 条记录 · 回收站 $trashed 条';
      case DataExportKind.countdown:
        final CountdownStore store = CountdownStore.instance;
        final int active = store.activeEvents.length;
        final int archived = store.archivedEvents.length;
        if (_en) return '$active active · $archived archived';
        return '$active 个进行中 · $archived 个已归档';
      case DataExportKind.mistake:
        final MistakeStore store = MistakeStore.instance;
        final int total = store.total;
        final int mastered = store.masteredCount;
        if (_en) return '$total question${total == 1 ? '' : 's'} · $mastered mastered';
        return '$total 道题 · $mastered 道已掌握';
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
