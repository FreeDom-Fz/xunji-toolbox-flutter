/// 人民币金额 ↔ 中文大写金额
///
/// 正向：数字 → 「壹佰贰拾叁元肆角伍分」，支持到千万亿级（999999999999999.99）；
/// 反向：把大写金额读回数字，方便填单时互相核对。
library;

const List<String> _digits = <String>['零', '壹', '贰', '叁', '肆', '伍', '陆', '柒', '捌', '玖'];
const List<String> _smallUnits = <String>['', '拾', '佰', '仟'];
const List<String> _groupUnits = <String>['', '万', '亿', '万亿'];

const double _maxAmount = 999999999999999.0;

const List<String> _onesEn = <String>[
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen',
];

const List<String> _tensEn = <String>[
  '',
  '',
  'twenty',
  'thirty',
  'forty',
  'fifty',
  'sixty',
  'seventy',
  'eighty',
  'ninety',
];

const List<String> _scalesEn = <String>['', ' thousand', ' million', ' billion', ' trillion'];

String _digitOf(int d) => _digits[d];

/// 4 位一组的转换，组内零按中文习惯压缩（如 1005 → 壹仟零伍）
String _groupToUpper(int group) {
  final StringBuffer buf = StringBuffer();
  bool pendingZero = false;
  for (int pos = 3; pos >= 0; pos--) {
    final int base = <int>[1, 10, 100, 1000][pos];
    final int d = (group ~/ base) % 10;
    if (d == 0) {
      if (buf.isNotEmpty) pendingZero = true;
      continue;
    }
    if (pendingZero) {
      buf.write('零');
      pendingZero = false;
    }
    buf.write(_digitOf(d));
    buf.write(_smallUnits[pos]);
  }
  return buf.toString();
}

/// 整数部分 → 大写（不含「元」）
String intToRmbUpper(int value) {
  if (value < 0) return '负${intToRmbUpper(-value)}';
  if (value == 0) return '零';

  final List<int> groups = <int>[];
  int rest = value;
  while (rest > 0) {
    groups.add(rest % 10000);
    rest ~/= 10000;
  }
  if (groups.length > _groupUnits.length) {
    throw ArgumentError('金额超出可转换范围');
  }

  String result = '';
  bool lowerZero = false;
  for (int i = groups.length - 1; i >= 0; i--) {
    final int group = groups[i];
    if (group == 0) {
      if (result.isNotEmpty) lowerZero = true;
      continue;
    }
    final String piece = '${_groupToUpper(group)}${_groupUnits[i]}';
    final bool needZero = result.isNotEmpty && (lowerZero || group < 1000);
    result = '$result${needZero ? '零' : ''}$piece';
    lowerZero = false;
  }
  return result;
}

/// 数字 → 人民币大写金额（自动四舍五入到分）
String toRmbUpper(num amount) {
  final double raw = amount.toDouble();
  if (!raw.isFinite) {
    throw ArgumentError('金额不是有效数字');
  }
  final double abs = raw.abs();
  if (abs > _maxAmount) {
    throw ArgumentError('金额超出可转换范围');
  }
  final bool negative = raw < 0;
  final int cents = (abs * 100).round();
  final int yuan = cents ~/ 100;
  final int jiao = (cents ~/ 10) % 10;
  final int fen = cents % 10;

  final StringBuffer buf = StringBuffer();
  if (negative) buf.write('负');

  if (yuan > 0) {
    buf.write('${intToRmbUpper(yuan)}元');
  }

  if (jiao == 0 && fen == 0) {
    buf.write(yuan > 0 ? '整' : '零元整');
    return buf.toString();
  }

  if (jiao > 0) {
    buf.write('${_digitOf(jiao)}角');
    buf.write(fen == 0 ? '整' : '');
  } else if (yuan > 0) {
    buf.write('零');
  }

  if (fen > 0) {
    buf.write('${_digitOf(fen)}分');
  }
  return buf.toString();
}

/// 英文金额读法：1~999 转英文单词
String _belowThousandEn(int n) {
  final List<String> parts = <String>[];
  final int hundreds = n ~/ 100;
  final int rest = n % 100;
  if (hundreds > 0) {
    parts.add('${_onesEn[hundreds]} hundred');
  }
  if (rest > 0) {
    if (rest < 20) {
      parts.add(_onesEn[rest]);
    } else {
      final int tens = rest ~/ 10;
      final int unit = rest % 10;
      parts.add(unit == 0 ? _tensEn[tens] : '${_tensEn[tens]}-${_onesEn[unit]}');
    }
  }
  return parts.join(' ');
}

/// 整数部分 → 英文读法（不含 yuan）
String _intWordsEn(int value) {
  if (value == 0) return 'zero';
  final List<String> parts = <String>[];
  int rest = value;
  int scale = 0;
  while (rest > 0) {
    final int group = rest % 1000;
    if (group > 0) {
      parts.insert(0, '${_belowThousandEn(group)}${_scalesEn[scale]}');
    }
    rest ~/= 1000;
    scale++;
    if (scale >= _scalesEn.length) break;
  }
  return parts.join(' ');
}

/// 数字 → 英文金额读法（大写首词，四舍五入到分）
String toRmbWords(num amount) {
  final double raw = amount.toDouble();
  if (!raw.isFinite) {
    throw ArgumentError('金额不是有效数字');
  }
  final double abs = raw.abs();
  if (abs > _maxAmount) {
    throw ArgumentError('金额超出可转换范围');
  }
  final int cents = (abs * 100).round();
  final int yuan = cents ~/ 100;
  final int cent = cents % 100;
  final String yuanWords = _intWordsEn(yuan);
  final String tail;
  if (cent == 0) {
    tail = '$yuanWords yuan only';
  } else if (yuan == 0) {
    tail = '${_belowThousandEn(cent)} ${cent == 1 ? 'cent' : 'cents'}';
  } else {
    tail = '$yuanWords yuan and ${_belowThousandEn(cent)} ${cent == 1 ? 'cent' : 'cents'}';
  }
  final String sentence = raw < 0 ? 'minus $tail' : tail;
  return '${sentence[0].toUpperCase()}${sentence.substring(1)}';
}

/// 单词串 → 整数；逐词累加的算法能处理 one hundred twenty-three 与 fifty-six
int? _wordsToInt(List<String> tokens) {
  int total = 0;
  int current = 0;
  bool saw = false;
  for (final String token in tokens) {
    if (token.isEmpty) continue;
    final int ones = _onesEn.indexOf(token);
    if (ones >= 0) {
      current += ones;
      saw = true;
      continue;
    }
    final int tens = _tensEn.indexOf(token);
    if (tens >= 2) {
      current += tens * 10;
      saw = true;
      continue;
    }
    if (token == 'hundred') {
      if (current == 0) return null;
      current *= 100;
      saw = true;
      continue;
    }
    final int scaleIndex = _scalesEn.indexOf(' $token');
    if (scaleIndex > 0) {
      total += (current == 0 ? 1 : current) * _pow1000(scaleIndex);
      current = 0;
      saw = true;
      continue;
    }
    return null;
  }
  return saw ? total + current : null;
}

/// 英文金额读法反向解析：识别 one thousand two hundred thirty-four yuan and … cents，失败返回 null
double? parseRmbWordsEn(String input) {
  String text = input.toLowerCase().trim();
  if (text.isEmpty) return null;
  text = text.replaceAll(',', '').replaceAll('rmb', '').replaceAll('¥', '').replaceAll('￥', '');
  final bool negative = text.startsWith('minus ') || text.startsWith('-');
  if (negative) text = text.replaceFirst(RegExp(r'^(minus\s+|-)'), '');
  // 纯数字也认
  final double? plain = double.tryParse(text.trim());
  if (plain != null) return negative ? -plain : plain;

  final List<String> tokens = text
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .split(' ');
  if (tokens.isEmpty) return null;

  final int yuanAt = tokens.indexOf('yuan');
  final int centAt = tokens.contains('cent') ? tokens.indexOf('cent') : tokens.indexOf('cents');

  int yuan = 0;
  int cents = 0;
  if (yuanAt >= 0) {
    final int? parsedYuan = _wordsToInt(tokens.sublist(0, yuanAt));
    if (parsedYuan == null) return null;
    yuan = parsedYuan;
    final List<String> rest = tokens.sublist(yuanAt + 1).where((String t) => t != 'and' && t != 'only').toList();
    if (rest.isNotEmpty) {
      final int cut = rest.contains('cent') ? rest.indexOf('cent') : rest.indexOf('cents');
      final List<String> centTokens = cut > 0 ? rest.sublist(0, cut) : rest;
      final int? parsedCent = _wordsToInt(centTokens);
      if (parsedCent == null || parsedCent > 99) return null;
      cents = parsedCent;
    }
  } else if (centAt >= 0) {
    final int? parsedCent = _wordsToInt(tokens.sublist(0, centAt));
    if (parsedCent == null || parsedCent > 99) return null;
    cents = parsedCent;
  } else {
    final int? parsedYuan = _wordsToInt(tokens);
    if (parsedYuan == null) return null;
    yuan = parsedYuan;
  }
  return _amountOrNull(yuan, cents, negative);
}

double? _amountOrNull(int yuan, int cents, bool negative) {
  final double value = yuan + cents / 100;
  return negative ? -value : value;
}

int _pow1000(int times) {
  int v = 1;
  for (int i = 0; i < times; i++) {
    v *= 1000;
  }
  return v;
}

/// 大写 → 数字的解析结果：要么有值，要么带一句错在哪
class RmbParseResult {
  const RmbParseResult.ok(this.value) : error = null;
  const RmbParseResult.fail(this.error) : value = null;

  final double? value;
  final String? error;

  bool get ok => value != null;
}

int? _digitValue(String ch) {
  final int index = _digits.indexOf(ch);
  return index < 0 ? null : index;
}

int? _smallUnitValue(String ch) {
  switch (ch) {
    case '拾':
      return 10;
    case '佰':
      return 100;
    case '仟':
      return 1000;
    default:
      return null;
  }
}

/// 大写整数段（可含 万 / 亿）→ int，失败返回 null
int? _parseChineseInteger(String text) {
  if (text.isEmpty) return 0;
  int total = 0;
  int section = 0;
  int number = 0;
  bool sawAny = false;

  for (final String ch in text.split('')) {
    if (ch == '零') {
      number = 0;
      continue;
    }
    final int? digit = _digitValue(ch);
    if (digit != null) {
      // 两个数字连着写（如「壹贰」）不是合法金额
      if (number != 0) return null;
      number = digit;
      sawAny = true;
      continue;
    }
    final int? unit = _smallUnitValue(ch);
    if (unit != null) {
      // 单位前必须有数字，且不能重复叠加
      if (number == 0) return null;
      section += number * unit;
      number = 0;
      sawAny = true;
      continue;
    }
    if (ch == '万') {
      section = (section + number) * 10000;
      total += section;
      section = 0;
      number = 0;
      sawAny = true;
      continue;
    }
    if (ch == '亿') {
      total = (total + section + number) * 100000000;
      section = 0;
      number = 0;
      sawAny = true;
      continue;
    }
    return null;
  }
  return sawAny ? total + section + number : 0;
}

/// 把大写金额读回数字；无法识别时给出原因
RmbParseResult parseRmbUpper(String input) {
  String text = input.trim();
  if (text.isEmpty) {
    return const RmbParseResult.fail('还没输入大写金额');
  }
  text = text
      .replaceAll('人民币', '')
      .replaceAll('RMB', '')
      .replaceAll(' ', '')
      .replaceAll(',', '')
      .replaceAll('圆', '元')
      .replaceAll('正', '整');

  final bool negative = text.startsWith('负') || text.startsWith('-');
  if (negative) text = text.substring(1);

  // 直接贴了阿拉伯数字也认
  final String plain = text.replaceAll('元', '').replaceAll('整', '');
  if (plain.isNotEmpty && RegExp(r'^(\d+)(\.\d+)?$').hasMatch(plain)) {
    final double? v = double.tryParse(plain);
    if (v == null) return const RmbParseResult.fail('这串数字读不出来');
    return RmbParseResult.ok(negative ? -v : v);
  }

  int? yuanPart;
  String decimalText = '';
  if (text.contains('元')) {
    final int index = text.indexOf('元');
    final String head = text.substring(0, index);
    decimalText = text.substring(index + 1);
    if (head.isEmpty) return const RmbParseResult.fail('「元」前面缺少数字');
    yuanPart = _parseChineseInteger(head);
    if (yuanPart == null) return const RmbParseResult.fail('整数部分有大写字符不认识');
  } else {
    // 没有「元」：可能只写了角分，也可能只写整数
    if (text.contains('角') || text.contains('分')) {
      yuanPart = 0;
      decimalText = text;
    } else {
      yuanPart = _parseChineseInteger(text.replaceAll('整', ''));
      if (yuanPart == null) return const RmbParseResult.fail('这串大写认不出来');
      return RmbParseResult.ok(negative ? -yuanPart.toDouble() : yuanPart.toDouble());
    }
  }

  int jiao = 0;
  int fen = 0;
  if (decimalText.isNotEmpty) {
    String rest = decimalText;
    bool seenJiao = false;
    bool seenFen = false;
    while (rest.isNotEmpty) {
      if (rest == '整') {
        rest = '';
        break;
      }
      final String ch = rest[0];
      if (ch == '零') {
        rest = rest.substring(1);
        continue;
      }
      final int? digit = _digitValue(ch);
      if (digit == null) {
        return RmbParseResult.fail('「$ch」不是合法的角分写法');
      }
      if (rest.length < 2) {
        return const RmbParseResult.fail('角或分前面有数字但缺单位');
      }
      final String unit = rest[1];
      if (unit == '角') {
        if (seenJiao || seenFen) return const RmbParseResult.fail('角分顺序不对');
        jiao = digit;
        seenJiao = true;
      } else if (unit == '分') {
        if (seenFen) return const RmbParseResult.fail('分重复写了');
        fen = digit;
        seenFen = true;
      } else {
        return RmbParseResult.fail('「$unit」不是角或分');
      }
      rest = rest.substring(2);
    }
    if (rest.isNotEmpty && rest != '整') {
      return const RmbParseResult.fail('结尾有多余字符');
    }
  }

  final double value = yuanPart + jiao / 10 + fen / 100;
  return RmbParseResult.ok(negative ? -value : value);
}
