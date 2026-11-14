import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/calc/engine/interest_engine.dart';

void main() {
  group('存款利息', () {
    test('单利：10 万 2.5% 三年 → 利息 7500', () {
      final InterestResult r = computeInterest(
        principal: 100000,
        annualRate: 0.025,
        years: 3,
        mode: InterestMode.simple,
      );
      expect(r.maturity, closeTo(107500, 0.01));
      expect(r.interest, closeTo(7500, 0.01));
      expect(r.interestPerYear, closeTo(2500, 0.01));
      // 单利的等效年化略低于 2.5%：3 年拿 7.5%，折成每年复利约 2.44%
      expect(r.effectiveRate, closeTo(0.02443, 1e-3));
    });

    test('按年复利：10 万 2.5% 三年 → 107689.06', () {
      final InterestResult r = computeInterest(
        principal: 100000,
        annualRate: 0.025,
        years: 3,
        mode: InterestMode.yearly,
      );
      expect(r.maturity, closeTo(107689.0625, 0.01));
      expect(r.interest, closeTo(7689.0625, 0.01));
    });

    test('按月复利：10 万 2.5% 三年 → 107780.01', () {
      final InterestResult r = computeInterest(
        principal: 100000,
        annualRate: 0.025,
        years: 3,
        mode: InterestMode.monthly,
      );
      expect(r.maturity, closeTo(107780.006124, 0.01));
    });

    test('按日复利：10 万 2.5% 三年 → 107788.14', () {
      final InterestResult r = computeInterest(
        principal: 100000,
        annualRate: 0.025,
        years: 3,
        mode: InterestMode.daily,
      );
      expect(r.maturity, closeTo(107788.138248, 0.01));
    });

    test('复利比单利多，等效年化高于名义利率', () {
      final InterestResult simple = computeInterest(principal: 50000, annualRate: 0.03, years: 5);
      final InterestResult compound = computeInterest(
        principal: 50000,
        annualRate: 0.03,
        years: 5,
        mode: InterestMode.yearly,
      );
      expect(compound.maturity, greaterThan(simple.maturity));
      expect(compound.effectiveRate, greaterThan(0.03));
    });

    test('零本金、零利率、零期限都回到本金', () {
      expect(computeInterest(principal: 0, annualRate: 0.05, years: 3).maturity, 0);
      expect(computeInterest(principal: 20000, annualRate: 0, years: 3).interest, 0);
      expect(computeInterest(principal: 20000, annualRate: 0.05, years: 0).maturity, 20000);
    });
  });
}
