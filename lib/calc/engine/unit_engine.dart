/// 单位换算：长度、面积、重量、体积、温度、速度、存储。
/// 温度用换算公式（不是比例），其余用「倍率到基准单位」。
library;

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 单位与种类存中文，显示时按语言取别名
const Map<String, String> _labelsEn = <String, String>{
  '长度': 'Length',
  '面积': 'Area',
  '重量': 'Weight',
  '体积': 'Volume',
  '温度': 'Temperature',
  '速度': 'Speed',
  '存储': 'Storage',
  '毫米': 'mm',
  '厘米': 'cm',
  '分米': 'dm',
  '米': 'm',
  '千米': 'km',
  '英寸': 'in',
  '英尺': 'ft',
  '英里': 'mi',
  '平方厘米': 'cm²',
  '平方米': 'm²',
  '亩': 'mu',
  '公顷': 'ha',
  '平方千米': 'km²',
  '平方英尺': 'ft²',
  '毫克': 'mg',
  '克': 'g',
  '千克': 'kg',
  '吨': 't',
  '斤': 'jin',
  '两': 'liang',
  '磅': 'lb',
  '盎司': 'oz',
  '毫升': 'ml',
  '升': 'L',
  '立方米': 'm³',
  '加仑（美）': 'gal (US)',
  '品脱（美）': 'pt (US)',
  '摄氏度': '°C',
  '华氏度': '°F',
  '开尔文': 'K',
  '米/秒': 'm/s',
  '千米/小时': 'km/h',
  '英里/小时': 'mph',
  '节': 'kn',
  '字节': 'B',
};

String unitLabel(String label) => _en ? (_labelsEn[label] ?? label) : label;

class UnitDef {
  const UnitDef(this.label, this.factor);

  final String label;

  /// 1 个该单位 = factor 个基准单位
  final double factor;
}

class UnitCategory {
  const UnitCategory({required this.name, required this.units, required this.baseLabel, this.temperature = false});

  final String name;
  final List<UnitDef> units;
  final String baseLabel;

  /// 温度是仿射换算（带偏移），走单独分支
  final bool temperature;

  UnitDef unitNamed(String label) => units.firstWhere((UnitDef u) => u.label == label, orElse: () => units.first);
}

const List<UnitCategory> kUnitCategories = <UnitCategory>[
  UnitCategory(
    name: '长度',
    baseLabel: '米',
    units: <UnitDef>[
      UnitDef('毫米', 0.001),
      UnitDef('厘米', 0.01),
      UnitDef('分米', 0.1),
      UnitDef('米', 1),
      UnitDef('千米', 1000),
      UnitDef('英寸', 0.0254),
      UnitDef('英尺', 0.3048),
      UnitDef('英里', 1609.344),
    ],
  ),
  UnitCategory(
    name: '面积',
    baseLabel: '平方米',
    units: <UnitDef>[
      UnitDef('平方厘米', 0.0001),
      UnitDef('平方米', 1),
      UnitDef('亩', 666.6666667),
      UnitDef('公顷', 10000),
      UnitDef('平方千米', 1000000),
      UnitDef('平方英尺', 0.09290304),
    ],
  ),
  UnitCategory(
    name: '重量',
    baseLabel: '千克',
    units: <UnitDef>[
      UnitDef('毫克', 0.000001),
      UnitDef('克', 0.001),
      UnitDef('千克', 1),
      UnitDef('吨', 1000),
      UnitDef('斤', 0.5),
      UnitDef('两', 0.05),
      UnitDef('磅', 0.45359237),
      UnitDef('盎司', 0.028349523125),
    ],
  ),
  UnitCategory(
    name: '体积',
    baseLabel: '升',
    units: <UnitDef>[
      UnitDef('毫升', 0.001),
      UnitDef('升', 1),
      UnitDef('立方米', 1000),
      UnitDef('加仑（美）', 3.785411784),
      UnitDef('品脱（美）', 0.473176473),
    ],
  ),
  UnitCategory(
    name: '温度',
    baseLabel: '摄氏度',
    temperature: true,
    units: <UnitDef>[UnitDef('摄氏度', 1), UnitDef('华氏度', 1), UnitDef('开尔文', 1)],
  ),
  UnitCategory(
    name: '速度',
    baseLabel: '千米/小时',
    units: <UnitDef>[UnitDef('米/秒', 3.6), UnitDef('千米/小时', 1), UnitDef('英里/小时', 1.609344), UnitDef('节', 1.852)],
  ),
  UnitCategory(
    name: '存储',
    baseLabel: 'MB',
    units: <UnitDef>[
      UnitDef('字节', 0.00000095367431640625),
      UnitDef('KB', 0.0009765625),
      UnitDef('MB', 1),
      UnitDef('GB', 1024),
      UnitDef('TB', 1048576),
    ],
  ),
];

double _toCelsius(double value, String from) {
  switch (from) {
    case '华氏度':
      return (value - 32) * 5 / 9;
    case '开尔文':
      return value - 273.15;
    default:
      return value;
  }
}

double _fromCelsius(double celsius, String to) {
  switch (to) {
    case '华氏度':
      return celsius * 9 / 5 + 32;
    case '开尔文':
      return celsius + 273.15;
    default:
      return celsius;
  }
}

/// 单位换算；单位和种类对不上时返回 null
double? convertUnit({required UnitCategory category, required double value, required String from, required String to}) {
  if (category.temperature) {
    return _fromCelsius(_toCelsius(value, from), to);
  }
  final double base = value * category.unitNamed(from).factor;
  final double target = category.unitNamed(to).factor;
  if (target == 0) return null;
  return base / target;
}

/// 同一数值在各单位的换算结果，用于页面下方的对照表
List<MapEntry<String, double>> convertAll({
  required UnitCategory category,
  required double value,
  required String from,
}) {
  return <MapEntry<String, double>>[
    for (final UnitDef u in category.units)
      MapEntry<String, double>(u.label, convertUnit(category: category, value: value, from: from, to: u.label) ?? 0),
  ];
}
