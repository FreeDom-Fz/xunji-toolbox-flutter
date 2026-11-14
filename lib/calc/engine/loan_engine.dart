import 'dart:math' as math;

/// 还款方式
enum RepayMethod {
  /// 等额本息：每月还款额固定，前期利息占比高
  equalPayment,

  /// 等额本金：每月本金固定，月供逐月递减
  equalPrincipal,
}

/// 提前还款后的处理方式
enum PrepayStrategy {
  /// 月供不变，缩短还款期限
  shortenTerm,

  /// 期限不变，降低月供
  reducePayment,
}

/// 一期还款明细
class LoanPeriod {
  const LoanPeriod({
    required this.index,
    required this.payment,
    required this.principalPart,
    required this.interest,
    required this.balance,
  });

  /// 第几期，从 1 开始
  final int index;
  final double payment;
  final double principalPart;
  final double interest;

  /// 本期还完后的剩余本金
  final double balance;
}

/// 一张完整还款计划表
class LoanSchedule {
  const LoanSchedule({
    required this.months,
    required this.rows,
    required this.monthlyPayment,
    required this.totalInterest,
    required this.totalPayment,
    required this.cleared,
  });

  final int months;
  final List<LoanPeriod> rows;

  /// 等额本息为固定月供；等额本金为首月月供
  final double monthlyPayment;
  final double totalInterest;
  final double totalPayment;

  /// 是否已经还清（提前还款金额不足时可能为 false）
  final bool cleared;

  double get firstPayment => rows.isEmpty ? 0 : rows.first.payment;

  double get lastPayment => rows.isEmpty ? 0 : rows.last.payment;

  double get interestRatio {
    final double principalSum = totalPayment - totalInterest;
    if (principalSum <= 0) return 0;
    return totalInterest / principalSum;
  }
}

/// 按「本金 / 年利率 / 期数 / 方式」生成还款表
///
/// 口径：年利率为名义年利率，按月计息，月利率 = 年利率 / 12；不涉及按日计息、
/// 手续费、保险费等其他费用。
LoanSchedule buildLoanSchedule({
  required double principal,
  required double annualRate,
  required int months,
  required RepayMethod method,
}) {
  final double p = math.max(0, principal);
  final int n = math.max(1, months);
  final double r = math.max(0, annualRate) / 12;

  if (p <= 0) {
    return const LoanSchedule(
      months: 0,
      rows: <LoanPeriod>[],
      monthlyPayment: 0,
      totalInterest: 0,
      totalPayment: 0,
      cleared: true,
    );
  }

  if (method == RepayMethod.equalPrincipal) {
    return _buildEqualPrincipal(principal: p, monthlyRate: r, months: n);
  }

  // 等额本息：月供 = P * r * (1+r)^n / ((1+r)^n - 1)，零利率时退化为本金均分
  final double payment = r == 0 ? p / n : p * r * math.pow(1 + r, n) / (math.pow(1 + r, n) - 1);

  final List<LoanPeriod> rows = <LoanPeriod>[];
  double balance = p;
  double totalInterest = 0;
  for (int i = 1; i <= n; i++) {
    final double interest = balance * r;
    double principalPart = payment - interest;
    // 最后一期（或浮点误差导致本金超额）直接结清，避免出现负余额
    if (i == n || principalPart > balance) {
      principalPart = balance;
    }
    if (principalPart < 0) {
      principalPart = 0;
    }
    final double actualPayment = principalPart + interest;
    balance -= principalPart;
    if (balance.abs() < 0.005) balance = 0;
    totalInterest += interest;
    rows.add(
      LoanPeriod(index: i, payment: actualPayment, principalPart: principalPart, interest: interest, balance: balance),
    );
  }

  return LoanSchedule(
    months: n,
    rows: rows,
    monthlyPayment: payment,
    totalInterest: totalInterest,
    totalPayment: p + totalInterest,
    cleared: true,
  );
}

LoanSchedule _buildEqualPrincipal({required double principal, required double monthlyRate, required int months}) {
  final List<LoanPeriod> rows = <LoanPeriod>[];
  final double perPeriod = principal / months;
  double balance = principal;
  double totalInterest = 0;
  for (int i = 1; i <= months; i++) {
    final double interest = balance * monthlyRate;
    double principalPart = i == months ? balance : perPeriod;
    if (principalPart > balance) principalPart = balance;
    final double payment = principalPart + interest;
    balance -= principalPart;
    if (balance.abs() < 0.005) balance = 0;
    totalInterest += interest;
    rows.add(
      LoanPeriod(index: i, payment: payment, principalPart: principalPart, interest: interest, balance: balance),
    );
  }
  return LoanSchedule(
    months: months,
    rows: rows,
    monthlyPayment: rows.isEmpty ? 0 : rows.first.payment,
    totalInterest: totalInterest,
    totalPayment: principal + totalInterest,
    cleared: true,
  );
}

/// 固定月供的剩余还款模拟：用于「月供不变、缩短期限」
LoanSchedule _simulateFixedPayment({required double principal, required double monthlyRate, required double payment}) {
  final List<LoanPeriod> rows = <LoanPeriod>[];
  double balance = principal;
  double totalInterest = 0;
  int i = 0;
  while (balance > 0.005 && i < 1200) {
    i++;
    final double interest = balance * monthlyRate;
    double principalPart = payment - interest;
    if (principalPart < 0) {
      // 月供不足以覆盖当期利息，永远还不清
      return LoanSchedule(
        months: rows.length,
        rows: rows,
        monthlyPayment: payment,
        totalInterest: totalInterest,
        totalPayment: principal + totalInterest,
        cleared: false,
      );
    }
    if (principalPart > balance) principalPart = balance;
    final double actualPayment = principalPart + interest;
    balance -= principalPart;
    if (balance.abs() < 0.005) balance = 0;
    totalInterest += interest;
    rows.add(
      LoanPeriod(index: i, payment: actualPayment, principalPart: principalPart, interest: interest, balance: balance),
    );
  }
  return LoanSchedule(
    months: rows.length,
    rows: rows,
    monthlyPayment: payment,
    totalInterest: totalInterest,
    totalPayment: principal + totalInterest,
    cleared: balance <= 0.005,
  );
}

/// 固定每期本金的剩余还款模拟：用于等额本金「本金不变、缩短期限」
LoanSchedule _simulateFixedPrincipal({
  required double principal,
  required double monthlyRate,
  required double perPeriodPrincipal,
}) {
  final List<LoanPeriod> rows = <LoanPeriod>[];
  double balance = principal;
  double totalInterest = 0;
  int i = 0;
  while (balance > 0.005 && i < 1200) {
    i++;
    final double interest = balance * monthlyRate;
    double principalPart = perPeriodPrincipal;
    if (principalPart > balance) principalPart = balance;
    final double payment = principalPart + interest;
    balance -= principalPart;
    if (balance.abs() < 0.005) balance = 0;
    totalInterest += interest;
    rows.add(
      LoanPeriod(index: i, payment: payment, principalPart: principalPart, interest: interest, balance: balance),
    );
  }
  return LoanSchedule(
    months: rows.length,
    rows: rows,
    monthlyPayment: rows.isEmpty ? 0 : rows.first.payment,
    totalInterest: totalInterest,
    totalPayment: principal + totalInterest,
    cleared: balance <= 0.005,
  );
}

/// 提前还款的对比结果
class PrepayOutcome {
  const PrepayOutcome({
    required this.base,
    required this.after,
    required this.paidPeriods,
    required this.paidInterest,
    required this.prepayAmount,
    required this.interestSaved,
    required this.newMonthlyPayment,
    required this.newRemainingMonths,
    required this.settled,
  });

  /// 不提前还款的原始计划
  final LoanSchedule base;

  /// 提前还款后剩余期数的计划
  final LoanSchedule after;

  /// 提前还款前已经还了几期
  final int paidPeriods;

  /// 已还期数里付出的利息
  final double paidInterest;

  /// 实际用于冲减本金的金额（可能被剩余本金截断）
  final double prepayAmount;

  /// 相比原计划少付的利息
  final double interestSaved;

  /// 提前还款后的新月供（等额本金为首期月供）
  final double newMonthlyPayment;

  /// 提前还款后还剩多少期
  final int newRemainingMonths;

  /// 一次性结清
  final bool settled;
}

/// 模拟提前还款：先按原计划还到第 afterPeriod 期，再用 prepayAmount 冲本金，
/// 之后按 strategy 重算剩余还款。
PrepayOutcome simulatePrepayment({
  required double principal,
  required double annualRate,
  required int months,
  required RepayMethod method,
  required double prepayAmount,
  required int afterPeriod,
  required PrepayStrategy strategy,
}) {
  final LoanSchedule base = buildLoanSchedule(
    principal: principal,
    annualRate: annualRate,
    months: months,
    method: method,
  );
  final int totalMonths = base.rows.length;
  final int paidPeriods = afterPeriod.clamp(0, totalMonths);
  double paidInterest = 0;
  for (int i = 0; i < paidPeriods; i++) {
    paidInterest += base.rows[i].interest;
  }
  final double balance = paidPeriods == 0 ? math.max(0, principal) : base.rows[paidPeriods - 1].balance;

  if (totalMonths == 0 || balance <= 0) {
    return PrepayOutcome(
      base: base,
      after: const LoanSchedule(
        months: 0,
        rows: <LoanPeriod>[],
        monthlyPayment: 0,
        totalInterest: 0,
        totalPayment: 0,
        cleared: true,
      ),
      paidPeriods: paidPeriods,
      paidInterest: paidInterest,
      prepayAmount: 0,
      interestSaved: 0,
      newMonthlyPayment: 0,
      newRemainingMonths: 0,
      settled: true,
    );
  }

  final double prepay = math.min(math.max(0, prepayAmount), balance);
  if (prepay <= 0.005) {
    final LoanSchedule rest = _sliceSchedule(base, paidPeriods);
    return PrepayOutcome(
      base: base,
      after: rest,
      paidPeriods: paidPeriods,
      paidInterest: paidInterest,
      prepayAmount: 0,
      interestSaved: 0,
      newMonthlyPayment: rest.monthlyPayment,
      newRemainingMonths: rest.months,
      settled: false,
    );
  }

  final double newPrincipal = balance - prepay;
  if (newPrincipal <= 0.005) {
    return PrepayOutcome(
      base: base,
      after: const LoanSchedule(
        months: 0,
        rows: <LoanPeriod>[],
        monthlyPayment: 0,
        totalInterest: 0,
        totalPayment: 0,
        cleared: true,
      ),
      paidPeriods: paidPeriods,
      paidInterest: paidInterest,
      prepayAmount: prepay,
      interestSaved: math.max(0, base.totalInterest - paidInterest),
      newMonthlyPayment: 0,
      newRemainingMonths: 0,
      settled: true,
    );
  }

  final double r = math.max(0, annualRate) / 12;
  final int remaining = math.max(1, totalMonths - paidPeriods);
  LoanSchedule after;
  if (method == RepayMethod.equalPayment) {
    if (strategy == PrepayStrategy.shortenTerm) {
      after = _simulateFixedPayment(principal: newPrincipal, monthlyRate: r, payment: base.monthlyPayment);
    } else {
      final double newPayment = r == 0
          ? newPrincipal / remaining
          : newPrincipal * r * math.pow(1 + r, remaining) / (math.pow(1 + r, remaining) - 1);
      after = _simulateFixedPayment(principal: newPrincipal, monthlyRate: r, payment: newPayment);
    }
  } else {
    final double originalPerPeriod = math.max(0, principal) / totalMonths;
    if (strategy == PrepayStrategy.shortenTerm) {
      after = _simulateFixedPrincipal(principal: newPrincipal, monthlyRate: r, perPeriodPrincipal: originalPerPeriod);
    } else {
      after = _simulateFixedPrincipal(
        principal: newPrincipal,
        monthlyRate: r,
        perPeriodPrincipal: newPrincipal / remaining,
      );
    }
  }

  return PrepayOutcome(
    base: base,
    after: after,
    paidPeriods: paidPeriods,
    paidInterest: paidInterest,
    prepayAmount: prepay,
    interestSaved: math.max(0, base.totalInterest - paidInterest - after.totalInterest),
    newMonthlyPayment: after.monthlyPayment,
    newRemainingMonths: after.months,
    settled: false,
  );
}

/// 把「已还掉前 n 期」的原计划裁成剩余部分，保持期号连续
LoanSchedule _sliceSchedule(LoanSchedule base, int done) {
  if (done >= base.rows.length) {
    return LoanSchedule(
      months: 0,
      rows: const <LoanPeriod>[],
      monthlyPayment: 0,
      totalInterest: 0,
      totalPayment: 0,
      cleared: true,
    );
  }
  double interest = 0;
  for (int i = done; i < base.rows.length; i++) {
    interest += base.rows[i].interest;
  }
  return LoanSchedule(
    months: base.rows.length - done,
    rows: base.rows.sublist(done),
    monthlyPayment: base.monthlyPayment,
    totalInterest: interest,
    totalPayment: base.rows.last.balance + interest,
    cleared: base.cleared,
  );
}

/// 车贷「低息/免息但收手续费」的近似年化：手续费总额 ÷ 本金 ÷ 年限
///
/// 这是单利近似（APR），不是银行挂牌利率，也不等于 IRR；只用于横向比较报价。
double feeToAnnualRate({required double principal, required double fee, required int months}) {
  if (principal <= 0 || months <= 0 || fee <= 0) return 0;
  final double years = months / 12;
  return fee / principal / years;
}
