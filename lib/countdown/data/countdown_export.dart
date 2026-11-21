import 'package:flutter/services.dart';

import '../../export/export_writer.dart';
import '../../i18n/app_language.dart';
import '../engine/countdown_engine.dart';
import '../models/countdown_models.dart';
import 'countdown_lunar.dart';
import 'countdown_store.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 倒计时的导出与分享：CSV / JSON 走既有 `transfer` 通道，
/// 分享卡片图走既有 `share` 通道（都不新增原生代码）
class CountdownExport {
  CountdownExport._();

  static const MethodChannel _share = MethodChannel('com.example.studyapp/share');

  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  static String _reminderText(CountdownEvent e) {
    if (!e.hasAnyReminder) return _en ? 'Off' : '关闭';
    final List<String> parts = <String>[];
    if (e.remindBeforeDays >= 0) {
      parts.add(_en ? '${e.remindBeforeDays} days before' : '提前 ${e.remindBeforeDays} 天');
    }
    if (e.remindOnDay) parts.add(_en ? 'On the day' : '当天');
    final String time =
        '${e.remindHour.toString().padLeft(2, '0')}:${e.remindMinute.toString().padLeft(2, '0')}';
    return _en ? '${parts.join(', ')} $time' : '${parts.join('、')} $time';
  }

  /// 列：标题 / 模式 / 目标日期 / 时间 / 农历 / 分类 / 重复 / 提醒 / 工作日 / 含当天 / 状态 / 备注
  static String buildCsv(CountdownStore store) {
    final StringBuffer buf = StringBuffer();
    final List<String> columns = _en
        ? <String>[
            'Title',
            'Mode',
            'Target date',
            'Time',
            'Lunar',
            'Category',
            'Repeat',
            'Reminder',
            'Workdays',
            'Include today',
            'Status',
            'Note',
          ]
        : <String>['标题', '模式', '目标日期', '时间', '农历', '分类', '重复', '提醒', '按工作日', '含当天', '状态', '备注'];
    buf.writeln(columns.map(_cell).join(','));
    for (final CountdownEvent e in store.allEvents) {
      buf.writeln(
        <String>[
          e.title,
          CountdownEngine.effectiveMode(e, DateTime.now()).label,
          CountdownEngine.dateTextOf(e.target),
          e.hasTime ? CountdownEngine.timeText(e.target) : '',
          LunarHelper.label(e.target),
          categoryNameLabel(store.categoryOf(e.categoryId).name),
          e.repeat.label,
          _reminderText(e),
          e.workdayMode ? (_en ? 'Yes' : '是') : (_en ? 'No' : '否'),
          e.inclusiveDay ? (_en ? 'Yes' : '是') : (_en ? 'No' : '否'),
          e.archived ? (_en ? 'Archived' : '已归档') : (_en ? 'Active' : '进行中'),
          e.note,
        ].map(_cell).join(','),
      );
    }
    // 带 BOM，Excel / WPS 双击打开不乱码
    return '\uFEFF$buf';
  }

  static Future<String?> shareCsv(CountdownStore store) {
    return ExportWriter.shareText(
      content: buildCsv(store),
      fileName: _en
          ? 'Xunji-Countdown-${ExportWriter.stamp()}.csv'
          : '寻烬-倒计时-${ExportWriter.stamp()}.csv',
      mime: 'text/csv',
    );
  }

  static Future<String?> shareBackup(CountdownStore store) {
    return ExportWriter.shareText(
      content: store.buildBackupJson(),
      fileName: _en
          ? 'Xunji-Countdown-backup-${ExportWriter.stamp()}.json'
          : '寻烬-倒计时备份-${ExportWriter.stamp()}.json',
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
}
