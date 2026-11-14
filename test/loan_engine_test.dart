import 'package:flutter_test/flutter_test.dart';

import 'package:studyapp/calc/engine/loan_engine.dart';

void main() {
  group('等额本息', () {
    test('100 万 / 4.9% / 30 年：月供与总利息', () {
      final LoanSchedule s = buildLoanSchedule(
        principal: 1000000,
        annualRate: 0.049,
        months: 360,
        method: RepayMethod.equalPayment,
      );

      expect(s.rows.length, 360);
      expect(s.monthlyPayment, closeTo(5307.27, 0.05));
      expect(s.totalInterest, closeTo(910615, 300));
      expect(s.totalPayment, closeTo(1910615, 300));
      expect(s.rows.last.balance, 0);
    });

    test('每期本金之和等于本金', () {
      final LoanSchedule s = buildLoanSchedule(
        principal: 1000000,
        annualRate: 0.049,
        months: 360,
        method: RepayMethod.equalPayment,
      );
      double sum = 0;
      for (final LoanPeriod row in s.rows) {
        sum += row.principalPart;
        expect(row.interest, greaterThanOrEqualTo(0));
      }
      expect(sum, closeTo(1000000, 1));
    });

    test('零利率退化为本金均分', () {
      final LoanSchedule s = buildLoanSchedule(
        principal: 120000,
        annualRate: 0,
        months: 60,
        method: RepayMethod.equalPayment,
      );
      expect(s.monthlyPayment, closeTo(2000, 0.01));
      expect(s.totalInterest, 0);
      expect(s.rows.length, 60);
    });
  });

  group('等额本金', () {
    test('首月、末月与总利息', () {
      final LoanSchedule s = buildLoanSchedule(
        principal: 1000000,
        annualRate: 0.049,
        months: 360,
        method: RepayMethod.equalPrincipal,
      );
      expect(s.firstPayment, closeTo(6861.11, 0.05));
      expect(s.lastPayment, closeTo(2789.12, 0.05));
      expect(s.totalInterest, closeTo(737041.67, 100));
      expect(s.rows.last.balance, 0);
    });

    test('月供逐月递减', () {
      final LoanSchedule s = buildLoanSchedule(
        principal: 300000,
        annualRate: 0.043,
        months: 120,
        method: RepayMethod.equalPrincipal,
      );
      for (int i = 1; i < s.rows.length; i++) {
        expect(s.rows[i].payment, lessThan(s.rows[i - 1].payment));
      }
    });
  });

  group('提前还款', () {
    test('月供不变缩期限：省利息且期限变短', () {
      final PrepayOutcome o = simulatePrepayment(
        principal: 1000000,
        annualRate: 0.049,
        months: 360,
        method: RepayMethod.equalPayment,
        prepayAmount: 200000,
        afterPeriod: 12,
        strategy: PrepayStrategy.shortenTerm,
      );
      expect(o.paidPeriods, 12);
      expect(o.settled, isFalse);
      expect(o.newRemainingMonths, lessThan(348));
      expect(o.newMonthlyPayment, closeTo(o.base.monthlyPayment, 0.01));
      expect(o.interestSaved, greaterThan(100000));
      expect(o.after.cleared, isTrue);
    });

    test('期限不变降月供：月供下降、期数不变', () {
      final PrepayOutcome o = simulatePrepayment(
        principal: 1000000,
        annualRate: 0.049,
        months: 360,
        method: RepayMethod.equalPayment,
        prepayAmount: 200000,
        afterPeriod: 12,
        strategy: PrepayStrategy.reducePayment,
      );
      expect(o.newRemainingMonths, 348);
      expect(o.newMonthlyPayment, lessThan(o.base.monthlyPayment));
      expect(o.interestSaved, greaterThan(0));
      expect(o.after.cleared, isTrue);
    });

    test('提前还款额覆盖剩余本金时直接结清', () {
      final LoanSchedule base = buildLoanSchedule(
        principal: 200000,
        annualRate: 0.043,
        months: 60,
        method: RepayMethod.equalPayment,
      );
      final double rest = base.rows[23].balance;
      final PrepayOutcome o = simulatePrepayment(
        principal: 200000,
        annualRate: 0.043,
        months: 60,
        method: RepayMethod.equalPayment,
        prepayAmount: rest + 1000,
        afterPeriod: 24,
        strategy: PrepayStrategy.reducePayment,
      );
      expect(o.settled, isTrue);
      expect(o.newRemainingMonths, 0);
      expect(o.prepayAmount, closeTo(rest, 0.01));
      expect(o.interestSaved, greaterThan(0));
    });

    test('等额本金提前还款也能重算', () {
      final PrepayOutcome o = simulatePrepayment(
        principal: 600000,
        annualRate: 0.039,
        months: 240,
        method: RepayMethod.equalPrincipal,
        prepayAmount: 100000,
        afterPeriod: 36,
        strategy: PrepayStrategy.reducePayment,
      );
      expect(o.newRemainingMonths, 204);
      expect(o.newMonthlyPayment, lessThan(o.base.firstPayment));
      expect(o.interestSaved, greaterThan(0));
    });
  });

  test('手续费折算年化', () {
    // 15 万本金、9000 手续费、36 期 → 9000 / 150000 / 3 年 = 2%
    expect(feeToAnnualRate(principal: 150000, fee: 9000, months: 36), closeTo(0.02, 1e-9));
    expect(feeToAnnualRate(principal: 0, fee: 9000, months: 36), 0);
  });
}
