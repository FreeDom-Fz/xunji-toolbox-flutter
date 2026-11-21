import 'dart:io';

import 'package:flutter/services.dart';

import '../models/tax_models.dart';
import '../tax_i18n.dart';
import 'calc_defs.dart';
import 'tax_store.dart';

/// 税务模块的导出：CSV（进 Excel / WPS）与纯文本（发给别人看）。
/// 落盘复用 MainActivity 的 `.../transfer` 通道（cacheDir + shareFile），不改既有服务文件。
class TaxExport {
  static const MethodChannel _channel = MethodChannel('com.example.studyapp/transfer');

  static String _time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  static String _stamp() {
    final DateTime t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
  }

  static String _csvCell(String v) {
    final String s = v.replaceAll('"', '""');
    return '"$s"';
  }

  static String _calcName(String calcId) => taxTr(calculatorById(calcId).name);

  /// 长表：时间 / 计算器 / 账本 / 备注 / 类型 / 项目 / 数值
  static String buildCsv(List<TaxRecord> records) {
    final bool en = taxIsEn;
    final StringBuffer buf = StringBuffer();
    buf.writeln((en
            ? <String>['Time', 'Calculator', 'Ledger', 'Note', 'Type', 'Item', 'Value']
            : <String>['时间', '计算器', '账本', '备注', '类型', '项目', '数值'])
        .map(_csvCell)
        .join(','));
    for (final TaxRecord r in records) {
      final String time = _time(r.createdAt);
      final CalculatorDef def = calculatorById(r.calcId);
      // 参数
      for (final CalcField f in def.fields) {
        final double v = r.values[f.key] ?? 0;
        final String text = switch (f.kind) {
          CalcFieldKind.percent => Fmt.percent(v),
          CalcFieldKind.count => Fmt.count(v),
          CalcFieldKind.toggle => en ? (v != 0 ? 'Yes' : 'No') : (v != 0 ? '是' : '否'),
          CalcFieldKind.choice => _choiceText(f, v),
          CalcFieldKind.money => Fmt.number(v),
        };
        buf.writeln([time, _calcName(r.calcId), taxTr(r.ledger), r.note, en ? 'Parameters' : '参数', taxTr(f.label), text]
            .map(_csvCell)
            .join(','));
      }
      // 结果：重算一遍拿到完整明细
      CalcResult? result;
      try {
        result = def.compute(CalcInput(Map<String, double>.from(r.values)));
      } catch (_) {
        result = null;
      }
      if (result != null) {
        buf.writeln([
          time,
          _calcName(r.calcId),
          taxTr(r.ledger),
          r.note,
          en ? 'Result' : '结果',
          result.headline,
          result.headlineText,
        ].map(_csvCell).join(','));
        for (final CalcLine line in result.lines) {
          buf.writeln([
            time,
            _calcName(r.calcId),
            taxTr(r.ledger),
            r.note,
            en ? 'Result' : '结果',
            line.label,
            line.text,
          ].map(_csvCell).join(','));
        }
      }
    }
    // 带 BOM，Excel / WPS 双击打开不乱码
    return '\uFEFF$buf';
  }

  static String _choiceText(CalcField f, double v) {
    for (final CalcChoice c in f.choices ?? const <CalcChoice>[]) {
      if (c.value == v) return taxTr(c.label);
    }
    return v.toString();
  }

  /// 纯文本，按记录分块，带算式
  static String buildText(List<TaxRecord> records) {
    final bool en = taxIsEn;
    final StringBuffer buf = StringBuffer();
    buf.writeln(en ? 'Xunji Toolbox · Tax and profit detail' : '寻烬工具箱 · 税务与利润计算明细');
    buf.writeln('${en ? 'Exported' : '导出时间'}：${_time(DateTime.now())}');
    buf.writeln(en ? '${records.length} records' : '共 ${records.length} 条记录');
    buf.writeln(en
        ? '(Results are for reference only and are not professional tax advice; the tax authority has the final say.)'
        : '（结果仅供参考，不构成专业财税建议，实际以税务机关核定为准）');
    for (int i = 0; i < records.length; i++) {
      final TaxRecord r = records[i];
      final CalculatorDef def = calculatorById(r.calcId);
      buf.writeln('');
      buf.writeln('${i + 1}. ${_calcName(r.calcId)}　${_time(r.createdAt)}　[${taxTr(r.ledger)}]');
      if (r.note.isNotEmpty) buf.writeln('${en ? 'Note' : '备注'}：${r.note}');
      CalcResult? result;
      try {
        result = def.compute(CalcInput(Map<String, double>.from(r.values)));
      } catch (_) {
        result = null;
      }
      if (result == null) {
        buf.writeln('${r.headline}：${r.headlineText}');
        continue;
      }
      buf.writeln('${result.headline}：${result.headlineText}');
      for (final CalcLine line in result.lines) {
        if (line.label == result.headline) continue;
        buf.writeln('  ${line.label}：${line.text}${line.note == null ? '' : (en ? ' (${line.note})' : '（${line.note}）')}');
      }
      if (result.warning != null) buf.writeln('  ⚠ ${result.warning}');
      buf.writeln(en ? '  Working:' : '  算式：');
      for (final String s in result.steps) {
        buf.writeln('   · $s');
      }
    }
    return buf.toString();
  }

  /// 把 CSV 落到缓存目录并交给系统分享面板，返回文件路径（失败 null）
  static Future<String?> shareCsv(List<TaxRecord> records) async {
    final String name = taxIsEn ? 'Xunji-tax-calculation-${_stamp()}.csv' : '寻烬-税务计算-${_stamp()}.csv';
    return _shareFile(content: buildCsv(records), fileName: name, mime: 'text/csv');
  }

  static Future<String?> shareTxt(List<TaxRecord> records) async {
    final String name = taxIsEn ? 'Xunji-tax-calculation-${_stamp()}.txt' : '寻烬-税务计算-${_stamp()}.txt';
    return _shareFile(content: buildText(records), fileName: name, mime: 'text/plain');
  }

  static Future<String?> _shareFile({required String content, required String fileName, required String mime}) async {
    try {
      final String? base = await _channel.invokeMethod<String>('cacheDir');
      if (base == null || base.isEmpty) return null;
      final Directory dir = Directory('$base${Platform.pathSeparator}exports');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsString(content, flush: true);
      final bool? ok = await _channel.invokeMethod<bool>('shareFile', <String, String>{
        'path': file.path,
        'mime': mime,
        'title': fileName,
      });
      return ok == true ? file.path : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
