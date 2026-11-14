import 'dart:io';

import 'package:flutter/services.dart';

import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import 'countdown_lunar.dart';
import 'countdown_store.dart';

/// 倒计时的导出与分享：CSV / JSON 走既有 `transfer` 通道，
/// 分享卡片图走既有 `share` 通道（都不新增原生代码）
class CountdownExport {
  CountdownExport._();

  static const MethodChannel _transfer = MethodChannel('com.example.studyapp/transfer');
  static const MethodChannel _share = MethodChannel('com.example.studyapp/share');

  static String _stamp() {
    final DateTime t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
  }

  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  static String _reminderText(CountdownEvent e) {
    if (!e.hasAnyReminder) return '关闭';
    final List<String> parts = <String>[];
    if (e.remindBeforeDays >= 0) parts.add('提前 ${e.remindBeforeDays} 天');
    if (e.remindOnDay) parts.add('当天');
    return '${parts.join('、')} ${e.remindHour.toString().padLeft(2, '0')}:${e.remindMinute.toString().padLeft(2, '0')}';
  }

  /// 列：标题 / 模式 / 目标日期 / 时间 / 农历 / 分类 / 重复 / 提醒 / 工作日 / 含当天 / 状态 / 备注
  static String buildCsv(CountdownStore store) {
    final StringBuffer buf = StringBuffer();
    buf.writeln(
      <String>['标题', '模式', '目标日期', '时间', '农历', '分类', '重复', '提醒', '按工作日', '含当天', '状态', '备注'].map(_cell).join(','),
    );
    for (final CountdownEvent e in store.allEvents) {
      buf.writeln(
        <String>[
          e.title,
          CountdownEngine.effectiveMode(e, DateTime.now()).label,
          CountdownEngine.dateTextOf(e.target),
          e.hasTime ? CountdownEngine.timeText(e.target) : '',
          LunarHelper.label(e.target),
          store.categoryOf(e.categoryId).name,
          e.repeat.label,
          _reminderText(e),
          e.workdayMode ? '是' : '否',
          e.inclusiveDay ? '是' : '否',
          e.archived ? '已归档' : '进行中',
          e.note,
        ].map(_cell).join(','),
      );
    }
    // 带 BOM，Excel / WPS 双击打开不乱码
    return '\uFEFF$buf';
  }

  static Future<String?> shareCsv(CountdownStore store) {
    return _shareFile(content: buildCsv(store), fileName: '寻烬-倒计时-${_stamp()}.csv', mime: 'text/csv');
  }

  static Future<String?> shareBackup(CountdownStore store) {
    return _shareFile(
      content: store.buildBackupJson(),
      fileName: '寻烬-倒计时备份-${_stamp()}.json',
      mime: 'application/json',
    );
  }

  /// 分享卡片图（PNG 字节）；返回是否成功发起分享
  static Future<bool> shareCard(Uint8List bytes, {required String title}) async {
    try {
      final bool? ok = await _share.invokeMethod<bool>('shareImage', <String, Object?>{'title': title, 'bytes': bytes});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _shareFile({required String content, required String fileName, required String mime}) async {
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
