import '../../export/export_writer.dart';
import '../../i18n/app_language.dart';
import '../../i18n/tr.dart';
import '../models/ledger_models.dart';
import 'ledger_store.dart';

/// 记账的导出：CSV（Excel/WPS 直接打开）与全量 JSON 备份
///
/// 落盘复用既有的 `.../transfer` 通道（cacheDir + shareFile），不新增原生代码。
class LedgerExport {
  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _date(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';

  static String _time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  /// 金额写成 12.30 这种纯数字（不加 ¥ 与千分位），Excel 里能直接求和
  static String amountText(int cents) => (cents / 100).toStringAsFixed(2);

  /// 长表：账本 / 日期 / 时间 / 类型 / 分类 / 账户 / 金额 / 备注 / 标签
  ///
  /// 多账本后导出**全部账本**，用「账本」列区分；只想看一本时按该列筛选即可。
  static String buildCsv(List<LedgerEntry> entries, LedgerStore store) {
    final StringBuffer buf = StringBuffer();
    final bool en = LanguageStore.instance.isEnglish;
    buf.writeln(<String>['账本', '日期', '时间', '类型', '分类', '账户', '金额', '备注', '标签'].map((String h) => _cell(trText(h))).join(','));
    for (final LedgerEntry e in entries) {
      final String catName = trText(e.type == EntryType.transfer ? '转账' : (store.categoryById(e.categoryId)?.name ?? '未分类'));
      // 文件内容跟着界面语言，方便英文用户直接用 Excel 打开
      final String accName = trText(store.accountById(e.accountId)?.name ?? '未知账户');
      final String accText = e.type == EntryType.transfer
          ? '$accName → ${trText(store.accountById(e.toAccountId)?.name ?? '未知账户')}'
          : accName;
      buf.writeln(
        <String>[
          store.bookNameOf(e.bookId),
          _date(e.time),
          _time(e.time),
          entryTypeLabel(e.type),
          catName,
          accText,
          amountText(e.amountCents),
          e.note,
          e.tags.map(trText).join(en ? ', ' : '、'),
        ].map(_cell).join(','),
      );
    }
    // 带 BOM，Excel / WPS 双击打开不乱码
    return '\uFEFF$buf';
  }

  static Future<String?> shareCsv(List<LedgerEntry> entries, LedgerStore store) {
    final String name = LanguageStore.instance.isEnglish ? 'Xunji-Ledger-${ExportWriter.stamp()}.csv' : '寻烬-记账-${ExportWriter.stamp()}.csv';
    return ExportWriter.shareText(content: buildCsv(entries, store), fileName: name, mime: 'text/csv');
  }

  static Future<String?> shareBackup(String json) {
    final String name = LanguageStore.instance.isEnglish ? 'Xunji-Ledger-backup-${ExportWriter.stamp()}.json' : '寻烬-记账备份-${ExportWriter.stamp()}.json';
    return ExportWriter.shareText(content: json, fileName: name, mime: 'application/json');
  }
}
