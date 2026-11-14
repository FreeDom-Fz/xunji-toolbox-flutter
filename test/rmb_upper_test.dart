import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/engine/rmb_upper.dart';

void main() {
  group('数字 → 大写', () {
    test('整元与零', () {
      expect(toRmbUpper(0), '零元整');
      expect(toRmbUpper(10), '壹拾元整');
      expect(toRmbUpper(1005), '壹仟零伍元整');
      expect(toRmbUpper(10000), '壹万元整');
      expect(toRmbUpper(1000000), '壹佰万元整');
      expect(toRmbUpper(100000000), '壹亿元整');
    });

    test('跨组补零', () {
      expect(toRmbUpper(100000001), '壹亿零壹元整');
      expect(toRmbUpper(100010000), '壹亿零壹万元整');
      expect(toRmbUpper(100010001), '壹亿零壹万零壹元整');
      expect(toRmbUpper(123456789.12), '壹亿贰仟叁佰肆拾伍万陆仟柒佰捌拾玖元壹角贰分');
    });

    test('角分与整', () {
      expect(toRmbUpper(0.05), '伍分');
      expect(toRmbUpper(0.5), '伍角整');
      expect(toRmbUpper(0.99), '玖角玖分');
      expect(toRmbUpper(1.05), '壹元零伍分');
      expect(toRmbUpper(1.5), '壹元伍角整');
      expect(toRmbUpper(12.34), '壹拾贰元叁角肆分');
    });

    test('负数与上限', () {
      expect(toRmbUpper(-1.5), '负壹元伍角整');
      expect(() => toRmbUpper(1000000000000000), throwsArgumentError);
    });
  });

  group('大写 → 数字', () {
    test('常见写法', () {
      expect(parseRmbUpper('壹佰贰拾叁元肆角伍分').value, closeTo(123.45, 1e-9));
      expect(parseRmbUpper('壹万零伍元整').value, closeTo(10005, 1e-9));
      expect(parseRmbUpper('伍角').value, closeTo(0.5, 1e-9));
      expect(parseRmbUpper('玖分').value, closeTo(0.09, 1e-9));
      expect(parseRmbUpper('零元整').value, closeTo(0, 1e-9));
      expect(parseRmbUpper('人民币壹佰元整').value, closeTo(100, 1e-9));
      expect(parseRmbUpper('负壹元伍角').value, closeTo(-1.5, 1e-9));
      expect(parseRmbUpper('123.45').value, closeTo(123.45, 1e-9));
    });

    test('双向一致', () {
      const List<double> samples = <double>[0, 0.05, 0.5, 1.05, 10, 1005, 10000, 100000001, 123456789.12];
      for (final double v in samples) {
        final RmbParseResult back = parseRmbUpper(toRmbUpper(v));
        expect(back.ok, isTrue, reason: '解析失败：${toRmbUpper(v)}');
        expect(back.value, closeTo(v, 0.005), reason: '对不上：${toRmbUpper(v)}');
      }
    });

    test('非法写法给出原因', () {
      expect(parseRmbUpper('').ok, isFalse);
      expect(parseRmbUpper('壹贰元').ok, isFalse);
      expect(parseRmbUpper('壹元伍').ok, isFalse);
      expect(parseRmbUpper('abc').ok, isFalse);
      expect(parseRmbUpper('元整').ok, isFalse);
      expect(parseRmbUpper('壹元伍分叁角').ok, isFalse);
    });
  });
}
