import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/calc/engine/unit_engine.dart';

UnitCategory categoryNamed(String name) => kUnitCategories.firstWhere((UnitCategory c) => c.name == name);

void main() {
  group('单位换算', () {
    test('长度：1 米 = 100 厘米，1 英寸 = 25.4 毫米', () {
      final UnitCategory c = categoryNamed('长度');
      expect(convertUnit(category: c, value: 1, from: '米', to: '厘米'), closeTo(100, 1e-9));
      expect(convertUnit(category: c, value: 1, from: '英寸', to: '毫米'), closeTo(25.4, 1e-9));
      expect(convertUnit(category: c, value: 1, from: '英里', to: '千米'), closeTo(1.609344, 1e-9));
    });

    test('重量：1 斤 = 500 克，1 磅 = 453.59237 克', () {
      final UnitCategory c = categoryNamed('重量');
      expect(convertUnit(category: c, value: 1, from: '斤', to: '克'), closeTo(500, 1e-9));
      expect(convertUnit(category: c, value: 1, from: '磅', to: '克'), closeTo(453.59237, 1e-6));
    });

    test('面积：1 亩 = 666.67 平方米，1 公顷 = 15 亩', () {
      final UnitCategory c = categoryNamed('面积');
      expect(convertUnit(category: c, value: 1, from: '亩', to: '平方米'), closeTo(666.6666667, 1e-6));
      expect(convertUnit(category: c, value: 1, from: '公顷', to: '亩'), closeTo(15, 1e-4));
    });

    test('温度走公式换算：0 摄氏 = 32 华氏，100 摄氏 = 373.15 开尔文', () {
      final UnitCategory c = categoryNamed('温度');
      expect(convertUnit(category: c, value: 0, from: '摄氏度', to: '华氏度'), closeTo(32, 1e-9));
      expect(convertUnit(category: c, value: 100, from: '摄氏度', to: '开尔文'), closeTo(373.15, 1e-9));
      expect(convertUnit(category: c, value: -40, from: '华氏度', to: '摄氏度'), closeTo(-40, 1e-9));
    });

    test('速度与存储：1 米/秒 = 3.6 千米/小时，1 GB = 1024 MB', () {
      expect(convertUnit(category: categoryNamed('速度'), value: 1, from: '米/秒', to: '千米/小时'), closeTo(3.6, 1e-9));
      expect(convertUnit(category: categoryNamed('存储'), value: 1, from: 'GB', to: 'MB'), closeTo(1024, 1e-9));
    });

    test('convertAll 给出全部单位，回换算能还原原值', () {
      final UnitCategory c = categoryNamed('长度');
      final List<MapEntry<String, double>> all = convertAll(category: c, value: 2.5, from: '米');
      expect(all.length, c.units.length);
      expect(all.first.key, '毫米');
      expect(all.first.value, closeTo(2500, 1e-9));
      final double back = convertUnit(
        category: c,
        value: convertUnit(category: c, value: 2.5, from: '米', to: '英里')!,
        from: '英里',
        to: '米',
      )!;
      expect(back, closeTo(2.5, 1e-9));
    });

    test('不认识的单位名退回第一个单位，不会抛异常', () {
      final UnitCategory c = categoryNamed('体积');
      expect(c.unitNamed('不存在的单位').label, '毫升');
    });
  });
}
