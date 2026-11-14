import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/engine/discount_engine.dart';

void main() {
  group('优惠计算', () {
    test('直接折扣 8.5 折', () {
      final PromoResult r = computePromo(price: 99, mode: PromoMode.discount, percent: 0.85);
      expect(r.pay, closeTo(84.15, 0.001));
      expect(r.saved, closeTo(14.85, 0.001));
      expect(r.effectiveRate, closeTo(0.85, 1e-9));
    });

    test('满减：达到门槛才减', () {
      final PromoResult hit = computePromo(price: 220, mode: PromoMode.thresholdReduce, threshold: 200, minus: 30);
      expect(hit.pay, closeTo(190, 0.001));
      expect(hit.saved, closeTo(30, 0.001));
      expect(hit.warning, isNull);

      final PromoResult miss = computePromo(price: 150, mode: PromoMode.thresholdReduce, threshold: 200, minus: 30);
      expect(miss.pay, closeTo(150, 0.001));
      expect(miss.warning, contains('还差'));
    });

    test('第二件半价：2/3/4 件的算法', () {
      final PromoResult two = computePromo(price: 99, mode: PromoMode.secondHalf, qty: 2);
      expect(two.pay, closeTo(148.5, 0.001));
      expect(two.saved, closeTo(49.5, 0.001));

      final PromoResult three = computePromo(price: 99, mode: PromoMode.secondHalf, qty: 3);
      expect(three.pay, closeTo(247.5, 0.001));

      final PromoResult four = computePromo(price: 99, mode: PromoMode.secondHalf, qty: 4);
      expect(four.pay, closeTo(297, 0.001));
    });

    test('多件折扣按总价打折', () {
      final PromoResult r = computePromo(price: 99, mode: PromoMode.bulkDiscount, qty: 3, percent: 0.8);
      expect(r.listTotal, closeTo(297, 0.001));
      expect(r.pay, closeTo(237.6, 0.001));
      expect(r.saved, closeTo(59.4, 0.001));
      expect(r.effectiveRate, closeTo(0.8, 1e-9));
    });
  });

  group('单位价对比', () {
    test('A 29.9/500 与 B 45.9/750：A 更便宜', () {
      final UnitCompareResult r = computeUnitCompare(priceA: 29.9, sizeA: 500, priceB: 45.9, sizeB: 750, unit: '克');
      expect(r.cheaper, 'A');
      expect(r.unitPriceA, closeTo(0.0598, 1e-9));
      expect(r.unitPriceB, closeTo(0.0612, 1e-9));
      expect(r.diffPercent, closeTo(0.02341, 1e-4));
    });

    test('同价同规格判为相同', () {
      final UnitCompareResult r = computeUnitCompare(priceA: 30, sizeA: 500, priceB: 30, sizeB: 500, unit: '克');
      expect(r.cheaper, '相同');
      expect(r.diffPercent, 0);
      expect(r.warning, isNull);
    });

    test('规格为 0 时提示无法比较', () {
      final UnitCompareResult r = computeUnitCompare(priceA: 30, sizeA: 0, priceB: 20, sizeB: 500, unit: '克');
      expect(r.cheaper, '无法比较');
      expect(r.warning, isNotNull);
    });
  });
}
