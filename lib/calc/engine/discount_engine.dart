/// 折扣 / 满减 / 第二件半价 / 多件折扣，以及单位价对比
///
/// 口径：所有优惠都按「单笔订单、同款商品」计算，不叠加优惠券、不跨店、
/// 不算平台补贴；结果保留到分由界面负责。
library;

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 优惠方式
enum PromoMode {
  /// 直接折扣：原价 × 折扣率
  discount,

  /// 满减：满门槛减固定金额
  thresholdReduce,

  /// 第二件半价：两件按 1.5 件计价，奇数件最后一件按原价
  secondHalf,

  /// 多件折扣：买多件统一按折扣率
  bulkDiscount,
}

/// 一次优惠计算的结果
class PromoResult {
  const PromoResult({
    required this.listTotal,
    required this.pay,
    required this.saved,
    required this.qty,
    required this.effectiveRate,
    this.warning,
  });

  /// 原价合计
  final double listTotal;

  /// 实付
  final double pay;

  /// 省下多少
  final double saved;

  /// 件数
  final int qty;

  /// 实付 / 原价合计（0.85 即 8.5 折）
  final double effectiveRate;

  /// 未达门槛等提示
  final String? warning;
}

/// 优惠计算
///
/// [percent] 传小数（0.85 表示 8.5 折），仅在「直接折扣」「多件折扣」使用；
/// [threshold] / [minus] 仅在「满减」使用。
PromoResult computePromo({
  required double price,
  required PromoMode mode,
  int qty = 1,
  double percent = 1,
  double threshold = 0,
  double minus = 0,
}) {
  final double unitPrice = price < 0 ? 0 : price;
  final int count = qty < 1 ? 1 : qty;

  switch (mode) {
    case PromoMode.discount:
      final double rate = percent.clamp(0, 1.5);
      final double list = unitPrice;
      final double pay = list * rate;
      return PromoResult(
        listTotal: list,
        pay: pay,
        saved: list - pay,
        qty: 1,
        effectiveRate: list <= 0 ? 0 : pay / list,
      );

    case PromoMode.thresholdReduce:
      final double list = unitPrice;
      final double gate = threshold < 0 ? 0 : threshold;
      final double cut = minus < 0 ? 0 : minus;
      if (list >= gate && gate > 0) {
        final double pay = (list - cut).clamp(0, list);
        return PromoResult(
          listTotal: list,
          pay: pay,
          saved: list - pay,
          qty: 1,
          effectiveRate: list <= 0 ? 0 : pay / list,
        );
      }
      return PromoResult(
        listTotal: list,
        pay: list,
        saved: 0,
        qty: 1,
        effectiveRate: list <= 0 ? 0 : 1,
        warning: gate <= 0
            ? (_en ? 'Enter the spend threshold first' : '先填满减门槛')
            : (_en
                ? 'Need ¥${(gate - list).toStringAsFixed(2)} more to reach ${gate.toStringAsFixed(2)}; nothing is deducted this time'
                : '还差 ¥${(gate - list).toStringAsFixed(2)} 才满 ${gate.toStringAsFixed(2)}，本次不减免'),
      );

    case PromoMode.secondHalf:
      final int halfCount = count ~/ 2;
      final double list = unitPrice * count;
      final double pay = unitPrice * (count - halfCount * 0.5);
      return PromoResult(
        listTotal: list,
        pay: pay,
        saved: list - pay,
        qty: count,
        effectiveRate: list <= 0 ? 0 : pay / list,
      );

    case PromoMode.bulkDiscount:
      final double rate = percent.clamp(0, 1.5);
      final double list = unitPrice * count;
      final double pay = list * rate;
      return PromoResult(
        listTotal: list,
        pay: pay,
        saved: list - pay,
        qty: count,
        effectiveRate: list <= 0 ? 0 : pay / list,
      );
  }
}

/// 单位价对比结果
class UnitCompareResult {
  const UnitCompareResult({
    required this.unitPriceA,
    required this.unitPriceB,
    required this.cheaper,
    required this.diffPercent,
    required this.unit,
    this.warning,
  });

  final double unitPriceA;
  final double unitPriceB;

  /// 'A' / 'B' / '相同' / '无法比较'
  final String cheaper;

  /// 贵的一方比便宜的一方贵多少（0.125 即贵 12.5%）
  final double diffPercent;
  final String unit;
  final String? warning;
}

/// 同款商品不同规格的单位价（每克 / 每毫升 / 每个…）
UnitCompareResult computeUnitCompare({
  required double priceA,
  required double sizeA,
  required double priceB,
  required double sizeB,
  required String unit,
}) {
  if (sizeA <= 0 || sizeB <= 0 || priceA <= 0 || priceB <= 0) {
    return UnitCompareResult(
      unitPriceA: 0,
      unitPriceB: 0,
      cheaper: _en ? 'Cannot compare' : '无法比较',
      diffPercent: 0,
      unit: unit,
      warning: _en ? 'Both sides need a price and a size greater than 0' : '两边的价格和规格都要填大于 0 的数',
    );
  }
  final double a = priceA / sizeA;
  final double b = priceB / sizeB;
  final double low = a < b ? a : b;
  final double high = a < b ? b : a;
  final String cheaper = (a - b).abs() < 1e-9 ? (_en ? 'Same' : '相同') : (a < b ? 'A' : 'B');
  return UnitCompareResult(
    unitPriceA: a,
    unitPriceB: b,
    cheaper: cheaper,
    diffPercent: low <= 0 ? 0 : (high - low) / low,
    unit: unit,
  );
}
