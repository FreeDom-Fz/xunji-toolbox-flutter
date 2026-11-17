import '../../export/export_writer.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';

/// 便签导出：走既有的 `transfer` 通道（cacheDir + shareFile），不新增原生代码
///
/// - JSON 备份：明文结构，与加密落盘前的结构一致，便于以后回灌；
/// - CSV：给表格工具看，列固定。
class MemoExport {
  MemoExport._();

  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  static String buildCsv(MemoStore store) {
    final StringBuffer buf = StringBuffer();
    buf.writeln(
      <String>[
        '类型',
        '标题',
        '内容',
        '创建时间',
        '最后修改',
        '完成状态',
        '完成时间',
        '截止时间',
        '是否在回收站',
      ].map(_cell).join(','),
    );
    for (final MemoItem e in store.allItems) {
      buf.writeln(
        <String>[
          e.kind.label,
          e.displayTitle,
          e.body.replaceAll('\n', ' / '),
          MemoEngine.stampText(e.createdAt),
          MemoEngine.stampText(e.updatedAt),
          e.kind == MemoKind.todo ? (e.done ? '已完成' : '未完成') : '',
          e.doneAt == null ? '' : MemoEngine.stampText(e.doneAt!),
          e.dueAt == null ? '' : MemoEngine.stampText(e.dueAt!),
          e.deleted ? '是' : '否',
        ].map(_cell).join(','),
      );
    }
    // 带 BOM，Excel / WPS 双击打开不乱码
    return '\uFEFF$buf';
  }

  static Future<String?> shareBackup(MemoStore store) {
    return ExportWriter.shareText(
      content: store.buildBackupJson(),
      fileName: '寻烬-便签备份-${ExportWriter.stamp()}.json',
      mime: 'application/json',
    );
  }

  static Future<String?> shareCsv(MemoStore store) {
    return ExportWriter.shareText(
      content: buildCsv(store),
      fileName: '寻烬-便签-${ExportWriter.stamp()}.csv',
      mime: 'text/csv',
    );
  }
}
