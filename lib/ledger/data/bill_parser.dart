import 'package:excel/excel.dart';

import 'bill_models.dart';
import '../../i18n/app_language.dart';

/// 解析失败时抛这个，页面直接把 message 展示给用户
class BillParseException implements Exception {
  const BillParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 微信支付账单（xlsx）解析
///
/// 微信导出的文件前面是十几行说明（昵称、起止时间、共几笔、四项汇总、四条注释），
/// 中间一条分隔线，后面才是表头 + 明细。不同版本的行数会变，所以不写死行号：
/// 全表扫描找「交易时间 + 收/支」同时出现的行当表头，说明区再按关键字提取汇总。
class BillParser {
  BillParser._();

  static const int _headerScanLimit = 80;

  /// 解析 xlsx 字节
  static BillDoc parseXlsx(List<int> bytes, {String fileName = ''}) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (error) {
      throw BillParseException(LanguageStore.instance.isEnglish ? 'Cannot read this file; it may not be an xlsx ($error)' : '这个文件读不出来，可能不是 xlsx（$error）');
    }
    if (book.tables.isEmpty) {
      throw BillParseException(LanguageStore.instance.isEnglish ? 'No worksheet in this file' : '文件里没有工作表');
    }
    // 微信账单只有一张 Sheet1；多表时取第一张有内容的
    Sheet? sheet;
    for (final Sheet s in book.tables.values) {
      if (s.rows.isNotEmpty) {
        sheet = s;
        break;
      }
    }
    if (sheet == null) {
      throw BillParseException(LanguageStore.instance.isEnglish ? 'The worksheet is empty' : '工作表是空的');
    }
    return parseSheet(sheet.rows, fileName: fileName);
  }

  /// 把 Sheet 的行数据解析成账单；测试可直接喂二维单元格，不必造 xlsx 文件
  static BillDoc parseSheet(List<List<Data?>> rows, {String fileName = ''}) {
    final int headerRow = _findHeaderRow(rows);
    if (headerRow < 0) {
      throw BillParseException(LanguageStore.instance.isEnglish ? 'No header row: this does not look like a WeChat Pay statement' : '找不到表头：这份文件不像微信支付账单');
    }
    final Map<String, int> cols = _mapColumns(_textsOf(rows[headerRow]));

    final List<String> warnings = <String>[];
    for (final String need in <String>['time', 'direction', 'amount']) {
      if (!cols.containsKey(need)) {
        throw BillParseException(LanguageStore.instance.isEnglish ? 'Missing column: ${_columnLabel(need)}' : '表头缺列：${_columnLabel(need)}');
      }
    }

    final List<BillRow> out = <BillRow>[];
    for (int i = headerRow + 1; i < rows.length; i++) {
      final List<String> cells = _textsOf(rows[i]);
      if (_isBlankRow(cells)) continue;
      final String rawTime = _cell(cells, cols['time']);
      final String rawAmount = _cell(cells, cols['amount']);
      final DateTime? time = _parseTime(rows[i], cols['time'], rawTime);
      final int cents = parseBillCents(rawAmount);
      if (time == null) {
        if (rawTime.isNotEmpty || rawAmount.isNotEmpty) {
          warnings.add(LanguageStore.instance.isEnglish ? 'Row ${i + 1}: cannot read time "$rawTime", skipped' : '第 ${i + 1} 行时间读不出来：$rawTime（已跳过）');
        }
        continue;
      }
      if (rawAmount.isEmpty) {
        warnings.add(LanguageStore.instance.isEnglish ? 'Row ${i + 1} has no amount (skipped)' : '第 ${i + 1} 行没有金额（已跳过）');
        continue;
      }
      out.add(
        BillRow(
          time: time,
          tradeType: _cell(cells, cols['tradeType']),
          peer: _cell(cells, cols['peer']),
          goods: _cell(cells, cols['goods']),
          direction: _directionOf(_cell(cells, cols['direction'])),
          amountCents: cents,
          payMethod: _cell(cells, cols['payMethod']),
          status: _cell(cells, cols['status']),
          tradeNo: _cell(cells, cols['tradeNo']),
          merchantNo: _cell(cells, cols['merchantNo']),
          remark: _cell(cells, cols['remark']),
          rowIndex: i + 1,
        ),
      );
    }
    if (out.isEmpty) {
      throw BillParseException(LanguageStore.instance.isEnglish ? 'No importable rows in this sheet' : '表里没有可导入的明细');
    }

    final List<String> head = <String>[];
    for (int i = 0; i < headerRow; i++) {
      head.add(_textsOf(rows[i]).join(' '));
    }
    final _HeadInfo info = _parseHead(head);

    return BillDoc(
      rows: out,
      fileName: fileName,
      nickname: info.nickname,
      beginAt: info.beginAt,
      endAt: info.endAt,
      exportedAt: info.exportedAt,
      declared: info.summary,
      warnings: <String>[...warnings, ...info.warnings],
    );
  }

  // ---------- 表头 ----------

  static int _findHeaderRow(List<List<Data?>> rows) {
    final int limit = rows.length < _headerScanLimit ? rows.length : _headerScanLimit;
    for (int i = 0; i < limit; i++) {
      final String joined = _textsOf(rows[i]).join('|');
      if (joined.contains('交易时间') && (joined.contains('收/支') || joined.contains('收支'))) {
        return i;
      }
    }
    return -1;
  }

  static Map<String, int> _mapColumns(List<String> header) {
    final Map<String, int> cols = <String, int>{};
    for (int j = 0; j < header.length; j++) {
      final String h = header[j].replaceAll(' ', '').trim();
      if (h.isEmpty) continue;
      if (h.contains('交易时间')) {
        cols['time'] ??= j;
      } else if (h.contains('交易类型')) {
        cols['tradeType'] ??= j;
      } else if (h.contains('交易对方')) {
        cols['peer'] ??= j;
      } else if (h == '商品' || h.contains('商品')) {
        cols['goods'] ??= j;
      } else if (h.contains('收') && h.contains('支')) {
        cols['direction'] ??= j;
      } else if (h.contains('金额')) {
        cols['amount'] ??= j;
      } else if (h.contains('支付方式')) {
        cols['payMethod'] ??= j;
      } else if (h.contains('状态')) {
        cols['status'] ??= j;
      } else if (h.contains('商户单号')) {
        cols['merchantNo'] ??= j;
      } else if (h.contains('交易单号')) {
        cols['tradeNo'] ??= j;
      } else if (h.contains('备注')) {
        cols['remark'] ??= j;
      }
    }
    return cols;
  }

  static String _columnLabel(String key) {
    switch (key) {
      case 'time':
        return '交易时间';
      case 'direction':
        return '收/支';
      case 'amount':
        return '金额(元)';
      case 'peer':
        return '交易对方';
      default:
        return key;
    }
  }

  // ---------- 说明区 ----------

  static _HeadInfo _parseHead(List<String> lines) {
    String nickname = '';
    DateTime? beginAt;
    DateTime? endAt;
    DateTime? exportedAt;
    BillSummary? summary;
    final List<String> warnings = <String>[];

    int? count;
    int? incomeCount;
    int incomeCents = 0;
    int expenseCount = 0;
    int expenseCents = 0;
    int neutralCents = 0;

    for (final String line in lines) {
      final String s = line.replaceAll('\u3000', ' ').trim();
      if (s.isEmpty) continue;
      final Match? nick = RegExp(r'微信昵称[:：]\s*\[(.*?)\]').firstMatch(s);
      if (nick != null) nickname = nick.group(1)!.trim();

      final Match? span = RegExp(r'起始时间[:：]\s*\[(.*?)\].*?终止时间[:：]\s*\[(.*?)\]').firstMatch(s);
      if (span != null) {
        beginAt = DateTime.tryParse(span.group(1)!.trim());
        endAt = DateTime.tryParse(span.group(2)!.trim());
      }
      final Match? exported = RegExp(r'导出时间[:：]\s*\[(.*?)\]').firstMatch(s);
      if (exported != null) exportedAt = DateTime.tryParse(exported.group(1)!.trim());

      final Match? total = RegExp(r'共\s*(\d+)\s*笔').firstMatch(s);
      if (total != null) count = int.parse(total.group(1)!);

      final Match? income = RegExp(r'收入[:：]\s*(\d+)\s*笔\s*([0-9.]+)\s*元').firstMatch(s);
      if (income != null) {
        incomeCount = int.parse(income.group(1)!);
        incomeCents = parseBillCents(income.group(2)!);
      }
      final Match? expense = RegExp(r'支出[:：]\s*(\d+)\s*笔\s*([0-9.]+)\s*元').firstMatch(s);
      if (expense != null) {
        expenseCount = int.parse(expense.group(1)!);
        expenseCents = parseBillCents(expense.group(2)!);
      }
      final Match? neutral = RegExp(r'中性交易[:：]\s*(\d+)\s*笔\s*([0-9.]+)\s*元').firstMatch(s);
      if (neutral != null) {
        neutralCents = parseBillCents(neutral.group(2)!);
      }
    }

    if (count != null) {
      summary = BillSummary(
        count: count,
        incomeCents: incomeCents,
        expenseCents: expenseCents,
        neutralCents: neutralCents,
      );
      if (incomeCount == null) warnings.add(LanguageStore.instance.isEnglish ? 'The summary states a total but no income count' : '说明区有总笔数，但没读到收入笔数');
      if (expenseCount == 0 && expenseCents == 0) warnings.add(LanguageStore.instance.isEnglish ? 'No expense total found in the summary' : '说明区没读到支出汇总');
    }

    return _HeadInfo(
      nickname: nickname,
      beginAt: beginAt,
      endAt: endAt,
      exportedAt: exportedAt,
      summary: summary,
      warnings: warnings,
    );
  }

  // ---------- 单元格 ----------

  static List<String> _textsOf(List<Data?> row) {
    final List<String> out = <String>[];
    for (final Data? d in row) {
      out.add(_cellText(d));
    }
    return out;
  }

  static String _cell(List<String> cells, int? index) {
    if (index == null || index < 0 || index >= cells.length) return '';
    return cells[index].trim();
  }

  static bool _isBlankRow(List<String> cells) {
    for (final String c in cells) {
      if (c.trim().isNotEmpty) return false;
    }
    return true;
  }

  static String _cellText(Data? data) {
    final CellValue? v = data?.value;
    if (v == null) return '';
    if (v is TextCellValue) return v.value.toString();
    if (v is IntCellValue) return v.value.toString();
    if (v is DoubleCellValue) {
      final double d = v.value;
      if (d == d.roundToDouble()) return d.round().toString();
      return d.toString();
    }
    if (v is BoolCellValue) return v.value ? 'TRUE' : 'FALSE';
    if (v is DateTimeCellValue) {
      return _fmt(v.year, v.month, v.day, v.hour, v.minute, v.second);
    }
    if (v is DateCellValue) {
      return _fmt(v.year, v.month, v.day, 0, 0, 0, dateOnly: true);
    }
    if (v is TimeCellValue) {
      String two(int x) => x.toString().padLeft(2, '0');
      return '${two(v.hour)}:${two(v.minute)}:${two(v.second)}';
    }
    if (v is FormulaCellValue) return v.formula;
    return v.toString();
  }

  static String _fmt(int y, int mo, int d, int h, int mi, int s, {bool dateOnly = false}) {
    String two(int x) => x.toString().padLeft(2, '0');
    final String date = '$y-${two(mo)}-${two(d)}';
    return dateOnly ? date : '$date ${two(h)}:${two(mi)}:${two(s)}';
  }

  static DateTime? _parseTime(List<Data?> row, int? index, String text) {
    if (index == null || index < 0 || index >= row.length) {
      return DateTime.tryParse(text.replaceAll('/', '-'));
    }
    final CellValue? v = row[index]?.value;
    if (v is DateTimeCellValue) {
      return DateTime(v.year, v.month, v.day, v.hour, v.minute, v.second);
    }
    if (v is DateCellValue) {
      return DateTime(v.year, v.month, v.day);
    }
    if (v is IntCellValue || v is DoubleCellValue) {
      final double serial = v is IntCellValue ? v.value.toDouble() : (v as DoubleCellValue).value;
      // Excel 1900 日期系统：1 = 1900-01-01，1899-12-30 作基准（含闰年 bug 补偿）
      if (serial > 20000 && serial < 80000) {
        final DateTime base = DateTime(1899, 12, 30);
        final int micros = (serial * 86400 * 1000000).round();
        return base.add(Duration(microseconds: micros));
      }
    }
    return DateTime.tryParse(text.replaceAll('/', '-'));
  }

  static BillDirection _directionOf(String raw) {
    final String s = raw.replaceAll(' ', '');
    if (s.contains('支出')) return BillDirection.expense;
    if (s.contains('收入')) return BillDirection.income;
    return BillDirection.neutral;
  }
}

class _HeadInfo {
  const _HeadInfo({
    this.nickname = '',
    this.beginAt,
    this.endAt,
    this.exportedAt,
    this.summary,
    this.warnings = const <String>[],
  });

  final String nickname;
  final DateTime? beginAt;
  final DateTime? endAt;
  final DateTime? exportedAt;
  final BillSummary? summary;
  final List<String> warnings;
}
