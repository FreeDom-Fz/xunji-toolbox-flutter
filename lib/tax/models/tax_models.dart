import 'dart:math' as math;

/// 数字格式化与解析：不引 intl，自己按中国大陆习惯输出「¥1,234.56 / 12.5%」
class Fmt {
  /// 金额：千分位 + 两位小数（负数保留符号）
  static String money(double v, {int decimals = 2}) {
    final bool neg = v < 0;
    final String raw = v.abs().toStringAsFixed(decimals);
    final List<String> parts = raw.split('.');
    final String intPart = parts.first;
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final String tail = parts.length > 1 ? '.${parts[1]}' : '';
    return '${neg ? '-' : ''}¥$buf$tail';
  }

  /// 金额不带符号（用在表格里）
  static String number(double v, {int decimals = 2}) {
    final String s = money(v, decimals: decimals);
    return s.replaceFirst('¥', '');
  }

  /// 百分比：默认一位小数，0 不显示小数
  static String percent(double v, {int decimals = 1}) {
    final String s = (v * 100).toStringAsFixed(decimals);
    final String trimmed = s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    return '$trimmed%';
  }

  /// 件数：整数
  static String count(double v) {
    if (v.abs() >= 1000) return number(v, decimals: 0);
    return v.toStringAsFixed(0);
  }

  /// 输入框文本 → 数字，容忍空格、千分位逗号、¥ 符号、百分号
  static double parse(String text) {
    final String cleaned = text.replaceAll(RegExp(r'[,\s¥￥]'), '').replaceAll('%', '');
    if (cleaned.isEmpty || cleaned == '-') return 0;
    return double.tryParse(cleaned) ?? 0;
  }
}

/// 输入字段的类型
enum CalcFieldKind {
  /// 金额，键盘输数字
  money,

  /// 百分比，界面按 % 显示（内部存 0.13 这种小数）
  percent,

  /// 数量（件 / 人 / 月），整数
  count,

  /// 单选，存 choices 里的 value
  choice,

  /// 开关，存 0 / 1
  toggle,
}

/// 单选项
class CalcChoice {
  const CalcChoice(this.label, this.value);

  final String label;
  final double value;
}

/// 一个输入字段的声明
class CalcField {
  const CalcField({
    required this.key,
    required this.label,
    required this.kind,
    this.initial = 0,
    this.hint,
    this.unit,
    this.choices,
    this.visibleWhen,
    this.group = '参数',
  });

  final String key;
  final String label;
  final CalcFieldKind kind;
  final double initial;
  final String? hint;

  /// 输入框右侧的单位文字，如「元 / 月」
  final String? unit;
  final List<CalcChoice>? choices;

  /// 只在满足条件时显示（例如「一般纳税人」才出现进项字段）
  final bool Function(Map<String, double> values)? visibleWhen;

  /// 表单分组标题
  final String group;
}

/// 计算结果里的一行明细
class CalcLine {
  const CalcLine(
    this.label,
    this.value, {
    this.kind = CalcFieldKind.money,
    this.emphasis = false,
    this.note,
    this.textOverride,
  });

  final String label;
  final double value;
  final CalcFieldKind kind;
  final bool emphasis;
  final String? note;

  /// 需要更高精度（如每克单价四位小数）时直接用这段文本，不再格式化 [value]
  final String? textOverride;

  String get text {
    if (textOverride != null && textOverride!.isNotEmpty) return textOverride!;
    switch (kind) {
      case CalcFieldKind.percent:
        return Fmt.percent(value);
      case CalcFieldKind.count:
        return Fmt.count(value);
      default:
        return Fmt.money(value);
    }
  }
}

/// 一个计算器的输出
class CalcResult {
  const CalcResult({
    required this.headline,
    required this.headlineValue,
    this.headlineKind = CalcFieldKind.money,
    this.lines = const [],
    this.steps = const [],
    this.notes = const [],
    this.summary = '',
    this.warning,
    this.headlineTextOverride,
  });

  /// 大号结果标题，如「应纳增值税」
  final String headline;

  /// 大号结果数值
  final double headlineValue;
  final CalcFieldKind headlineKind;

  /// 明细行
  final List<CalcLine> lines;

  /// 计算过程（逐条算式，可展开核对）
  final List<String> steps;

  /// 政策提示 / 易错点
  final List<String> notes;

  /// 一行摘要，用于历史列表
  final String summary;

  /// 显著警示（例如超出小微上限、留抵、方案不可行）
  final String? warning;

  /// 需要更高精度或带单位时，直接显示这段文本，不再格式化 [headlineValue]
  final String? headlineTextOverride;

  String get headlineText {
    if (headlineTextOverride != null && headlineTextOverride!.isNotEmpty) {
      return headlineTextOverride!;
    }
    switch (headlineKind) {
      case CalcFieldKind.percent:
        return Fmt.percent(headlineValue);
      case CalcFieldKind.count:
        return Fmt.count(headlineValue);
      default:
        return Fmt.money(headlineValue);
    }
  }
}

/// 计算器分类
enum CalcCategory { flagship, tax, profit, reverse }

/// 一个计算器的完整声明
class CalculatorDef {
  const CalculatorDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.fields,
    required this.compute,
    this.tips = const [],
    this.iconKey = 'calc',
  });

  final String id;
  final String name;
  final String subtitle;
  final CalcCategory category;
  final List<CalcField> fields;
  final CalcResult Function(CalcInput input) compute;

  /// 易错点提醒（固定显示在结果卡下方）
  final List<String> tips;

  /// 图标键，界面上再映射成 const IconData（保住 MaterialIcons 的图标树摇）
  final String iconKey;

  Map<String, double> get initialValues {
    final Map<String, double> v = {};
    for (final CalcField f in fields) {
      if (f.kind == CalcFieldKind.choice && f.choices != null && f.choices!.isNotEmpty) {
        v[f.key] = f.initial == 0 ? f.choices!.first.value : f.initial;
      } else {
        v[f.key] = f.initial;
      }
    }
    return v;
  }
}

/// 计算输入：包一层，便于引擎里安全取值与按字段条件判断
class CalcInput {
  CalcInput(this.values);

  final Map<String, double> values;

  double operator [](String key) => values[key] ?? 0;

  double money(String key) => values[key] ?? 0;

  /// 百分比：界面存的是 0.13
  double percent(String key) => values[key] ?? 0;

  int count(String key) => (values[key] ?? 0).round();

  /// 开关，缺省 false
  bool flag(String key) => (values[key] ?? 0) != 0;

  /// 单选的文本（用于算式描述）
  String choiceLabel(CalculatorDef def, String key) {
    CalcField? field;
    for (final CalcField f in def.fields) {
      if (f.key == key) {
        field = f;
        break;
      }
    }
    final List<CalcChoice>? choices = field?.choices;
    if (choices == null) return '';
    final double v = values[key] ?? 0;
    for (final CalcChoice c in choices) {
      if (c.value == v) return c.label;
    }
    return '';
  }
}

/// 超额累进税额：按「上限、税率、速算扣除数」表直接套用速算法
double progressiveTax(double taxable, List<List<double>> brackets) {
  if (taxable <= 0) return 0;
  for (final List<double> b in brackets) {
    if (taxable <= b[0]) {
      return math.max(0, taxable * b[1] - b[2]);
    }
  }
  return 0;
}

/// 反推哪个档位命中，用于算式留痕
List<double> progressiveBracket(double taxable, List<List<double>> brackets) {
  for (final List<double> b in brackets) {
    if (taxable <= b[0]) return b;
  }
  return brackets.last;
}
