import 'dart:io';

import 'package:flutter/services.dart';

/// 各模块导出共用的一小层：CSV 转义、时间戳命名、落盘后交给系统分享面板
///
/// 这里只处理「怎么写一个能被 Excel/WPS 打开的文件」，不关心字段怎么取。
/// 落盘仍走既有的 `com.example.studyapp/transfer` 通道，不新增原生代码。
class ExportWriter {
  ExportWriter._();

  static const MethodChannel _transfer = MethodChannel('com.example.studyapp/transfer');

  static String two(int v) => v.toString().padLeft(2, '0');

  /// 文件名里的时间戳：YYYYMMDD-HHmm
  static String stamp([DateTime? now]) {
    final DateTime t = now ?? DateTime.now();
    return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
  }

  static String date(DateTime t) => '${t.year}-${two(t.month)}-${two(t.day)}';

  static String time(DateTime t) => '${two(t.hour)}:${two(t.minute)}';

  static String dateTime(DateTime? t) => t == null ? '' : '${date(t)} ${time(t)}';

  /// CSV 单元格：永远加双引号，内部引号转成两个
  static String cell(String value) => '"${value.replaceAll('"', '""')}"';

  static String row(Iterable<String> values) => values.map(cell).join(',');

  /// 多行 CSV，带 UTF-8 BOM，Excel / WPS 双击打开不乱码
  static String csv(Iterable<Iterable<String>> rows) {
    final StringBuffer buf = StringBuffer();
    for (final Iterable<String> values in rows) {
      buf.writeln(row(values));
    }
    return '\uFEFF$buf';
  }

  /// 写到 cacheDir/exports 再拉起分享；用户没选分享目标或失败时返回 null
  static Future<String?> shareText({required String content, required String fileName, required String mime}) async {
    try {
      final String? base = await _transfer.invokeMethod<String>('cacheDir');
      if (base == null || base.isEmpty) return null;
      final Directory dir = Directory('$base${Platform.pathSeparator}exports');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsString(content, flush: true);
      final bool? ok = await _transfer.invokeMethod<bool>('shareFile', <String, String>{
        'path': file.path,
        'mime': mime,
        'title': fileName,
      });
      return (ok ?? false) ? file.path : null;
    } catch (_) {
      return null;
    }
  }
}
