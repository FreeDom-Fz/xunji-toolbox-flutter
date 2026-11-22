import '../countdown/data/countdown_export.dart';
import '../i18n/app_language.dart';
import '../countdown/data/countdown_store.dart';
import '../ledger/data/ledger_export.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_export.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_export.dart';
import '../mistake/data/mistake_store.dart';
import '../tax/data/tax_export.dart';
import '../tax/data/tax_store.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 可导出的五类数据。计算器、专注、工时、体重训练暂不在这里：
/// 前者只有临时算式，后三者还没有稳定的明细导出字段。
enum DataExportKind { ledger, memo, countdown, mistake, tax }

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
      case DataExportKind.tax:
        return _s('税务与利润', 'Tax and profit');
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
        return _s('题干、答案、错因与复习排期；整包还会带上图片',
            'Question, answer, cause and review schedule; the zip also carries the images');
      case DataExportKind.tax:
        return _s('计算器历史记录；长表格式带算式与政策提示',
            'Calculator history; the long form keeps the working and policy notes');
    }
  }
}

enum DataExportFormat { csv, json, txt, zip }

extension DataExportFormatX on DataExportFormat {
  String get label {
    switch (this) {
      case DataExportFormat.csv:
        return 'CSV';
      case DataExportFormat.json:
        return 'JSON';
      case DataExportFormat.txt:
        return _s('纯文本', 'Text');
      case DataExportFormat.zip:
        return _s('整包', 'Zip');
    }
  }

  String get hint {
    switch (this) {
      case DataExportFormat.csv:
        return _s('表格', 'Table');
      case DataExportFormat.json:
        return _s('完整字段', 'All fields');
      case DataExportFormat.txt:
        return _s('可读明细', 'Readable');
      case DataExportFormat.zip:
        return _s('含图片', 'With images');
    }
  }
}

/// 五类导出的统一入口：只负责加载、计数与转发，编码仍在各模块自己的 exporter
class DataExportService {
  DataExportService._();

  static const List<DataExportKind> kinds = <DataExportKind>[
    DataExportKind.ledger,
    DataExportKind.memo,
    DataExportKind.countdown,
    DataExportKind.mistake,
    DataExportKind.tax,
  ];

  /// 每类数据能出的格式不一样：税务没有 JSON，错题本多一个含图片的整包
  static List<DataExportFormat> formatsOf(DataExportKind kind) {
    switch (kind) {
      case DataExportKind.ledger:
      case DataExportKind.memo:
      case DataExportKind.countdown:
        return const <DataExportFormat>[DataExportFormat.csv, DataExportFormat.json];
      case DataExportKind.mistake:
        return const <DataExportFormat>[
          DataExportFormat.csv,
          DataExportFormat.json,
          DataExportFormat.zip,
        ];
      case DataExportKind.tax:
        return const <DataExportFormat>[DataExportFormat.csv, DataExportFormat.txt];
    }
  }

  static Future<void> ensureLoaded() async {
    if (!LedgerStore.instance.loaded) await LedgerStore.instance.load();
    if (!MemoStore.instance.loaded) await MemoStore.instance.load();
    if (!CountdownStore.instance.loaded) await CountdownStore.instance.load();
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
    await TaxStore.instance.load();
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
      case DataExportKind.tax:
        return TaxStore.instance.records.value.length;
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
      case DataExportKind.tax:
        final int n = countOf(kind);
        if (_en) return '$n calculation record${n == 1 ? '' : 's'}';
        return '$n 条计算记录';
    }
  }

  static Future<String?> share(DataExportKind kind, DataExportFormat format) async {
    await ensureLoaded();
    switch (kind) {
      case DataExportKind.ledger:
        return format == DataExportFormat.csv
            ? LedgerExport.shareCsv(LedgerStore.instance.allEntries, LedgerStore.instance)
            : LedgerExport.shareBackup(LedgerStore.instance.backupJson());
      case DataExportKind.memo:
        return format == DataExportFormat.csv
            ? MemoExport.shareCsv(MemoStore.instance)
            : MemoExport.shareBackup(MemoStore.instance);
      case DataExportKind.countdown:
        return format == DataExportFormat.csv
            ? CountdownExport.shareCsv(CountdownStore.instance)
            : CountdownExport.shareBackup(CountdownStore.instance);
      case DataExportKind.mistake:
        switch (format) {
          case DataExportFormat.csv:
            return MistakeExport.shareCsv(MistakeStore.instance);
          case DataExportFormat.json:
            return MistakeExport.shareJson(MistakeStore.instance);
          case DataExportFormat.zip:
            return MistakeExport.shareZip(MistakeStore.instance);
          case DataExportFormat.txt:
            return null;
        }
      case DataExportKind.tax:
        final List<TaxRecord> records = TaxStore.instance.records.value;
        return format == DataExportFormat.csv
            ? TaxExport.shareCsv(records)
            : TaxExport.shareTxt(records);
    }
  }
}
