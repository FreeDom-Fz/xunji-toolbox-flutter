/// 存款 / 理财利息：一次性存入，按单利或复利算到期本息。
/// 不包含定投、税费、申赎费用，也不接具体银行产品。
library;

import 'dart:math' as math;

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

enum InterestMode { simple, yearly, monthly, daily }

extension InterestModeLabel on InterestMode {
  String get label => switch (this) {
    InterestMode.simple => _en ? 'Simple interest' : '单利',
    InterestMode.yearly => _en ? 'Yearly compound' : '按年复利',
    InterestMode.monthly => _en ? 'Monthly compound' : '按月复利',
    InterestMode.daily => _en ? 'Daily compound' : '按日复利',
  };
}

class InterestResult {
  const InterestResult({
    required this.principal,
    required this.rate,
    required this.years,
    required this.mode,
    required this.maturity,
  });

  final double principal;

  /// 年利率（小数，如 0.025）
  final double rate;
  final double years;
  final InterestMode mode;

  /// 到期本息合计
  final double maturity;

  double get interest => maturity - principal;

  /// 等效年化：把实际收益折成每年复利一次的收益率
  double get effectiveRate {
    if (principal <= 0 || years <= 0) return 0;
    final double ratio = maturity / principal;
    if (ratio <= 0) return 0;
    return math.pow(ratio, 1 / years) - 1;
  }

  /// 平均每年利息
  double get interestPerYear => years > 0 ? interest / years : 0;
}

InterestResult computeInterest({
  required double principal,
  required double annualRate,
  required double years,
  InterestMode mode = InterestMode.simple,
}) {
  final double p = math.max(0, principal);
  final double r = annualRate;
  final double y = math.max(0, years);

  double maturity;
  switch (mode) {
    case InterestMode.simple:
      maturity = p * (1 + r * y);
      break;
    case InterestMode.yearly:
      maturity = p * math.pow(1 + r, y);
      break;
    case InterestMode.monthly:
      maturity = p * math.pow(1 + r / 12, y * 12);
      break;
    case InterestMode.daily:
      maturity = p * math.pow(1 + r / 365, y * 365);
      break;
  }
  if (maturity.isNaN || maturity.isInfinite) maturity = p;

  return InterestResult(principal: p, rate: r, years: y, mode: mode, maturity: maturity);
}
