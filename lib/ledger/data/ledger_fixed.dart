import '../../i18n/app_language.dart';
import '../models/ledger_models.dart';
import 'ledger_breakdown.dart';
import 'ledger_store.dart';

/// 一笔「固定支出」：某商户按月稳定出现的开销（话费、健身、房租这类）
class FixedExpense {
  const FixedExpense({
    required this.name,
    required this.monthlyCents,
    required this.months,
    required this.count,
    required this.lastAt,
    required this.manual,
  });

  /// 归一后的商户名（与统计页 Top 商户、下钻用的是同一个名字）
  final String name;

  /// 每月大约多少（历史月份金额的平均）
  final int monthlyCents;

  /// 连续出现了几个月
  final int months;

  /// 这个窗口里一共几笔
  final int count;

  /// 最近一次出现在哪个月
  final DateTime lastAt;

  /// 是否是用户手动标的（自动识别的为 false）
  final bool manual;
}

/// 识别条件（可由用户在设置面板里调，存在 [LedgerStore] 里）
///
/// 默认值偏保守：认错的代价比漏认大——一旦被当成固定支出，就会被列出来并计入
/// 「每月固定开销」，用户会照着这个数做预算。
class FixedRules {
  const FixedRules({
    this.minMonths = 3,
    this.maxDeviation = 0.10,
    this.maxPerMonth = 2.5,
    this.maxStaleMonths = 2,
    this.lookbackMonths = 8,
  });

  /// 至少连续出现几个月
  final int minMonths;

  /// 允许的金额波动：(最高 − 最低) / 平均
  final double maxDeviation;

  /// 平均每月笔数上限
  final double maxPerMonth;

  /// 最近一次出现距今最多几个月
  final int maxStaleMonths;

  /// 只回看最近多少个月
  final int lookbackMonths;

  static const FixedRules defaults = FixedRules();

  static const int minMonthsFloor = 2;
  static const int minMonthsCeil = 6;
  static const int deviationFloorPct = 5;

  /// 上限给到 200%：话费这类「基础套餐 + 偶尔叠加包」的固定支出，月份间能翻倍，
  /// 卡在 100% 就永远认不出来
  static const int deviationCeilPct = 200;
  static const int perMonthFloorTenth = 5;
  static const int perMonthCeilTenth = 50;
  static const int lookbackFloor = 3;
  static const int lookbackCeil = 24;
  static const int staleFloor = 0;
  static const int staleCeil = 6;

  /// 从 store 里读用户设置，没设置过的项用默认值
  factory FixedRules.fromStore(LedgerStore store) => FixedRules(
    minMonths: store.fixedMinMonths,
    maxDeviation: store.fixedDeviationPct / 100,
    maxPerMonth: store.fixedPerMonthTenth / 10,
    maxStaleMonths: store.fixedMaxStaleMonths,
    lookbackMonths: store.fixedLookbackMonths,
  );

  FixedRules copyWith({
    int? minMonths,
    double? maxDeviation,
    double? maxPerMonth,
    int? maxStaleMonths,
    int? lookbackMonths,
  }) => FixedRules(
    minMonths: minMonths ?? this.minMonths,
    maxDeviation: maxDeviation ?? this.maxDeviation,
    maxPerMonth: maxPerMonth ?? this.maxPerMonth,
    maxStaleMonths: maxStaleMonths ?? this.maxStaleMonths,
    lookbackMonths: lookbackMonths ?? this.lookbackMonths,
  );

  /// 面板上一行摘要
  String get summary => LanguageStore.instance.isEnglish
      ? '$minMonths months in a row · within ${(maxDeviation * 100).round()}% · up to ${_tenth(maxPerMonth)}/month'
      : '连续 $minMonths 月 · 波动 ≤${(maxDeviation * 100).round()}% · 每月 ≤${_tenth(maxPerMonth)} 笔';

  static String _tenth(double v) {
    final int t = (v * 10).round();
    return t % 10 == 0 ? '${t ~/ 10}' : (t / 10).toStringAsFixed(1);
  }

  bool get isDefault =>
      minMonths == defaults.minMonths &&
      (maxDeviation - defaults.maxDeviation).abs() < 0.0001 &&
      (maxPerMonth - defaults.maxPerMonth).abs() < 0.0001 &&
      maxStaleMonths == defaults.maxStaleMonths &&
      lookbackMonths == defaults.lookbackMonths;
}

/// 固定支出识别：同商户连续出现 N 个月、每月金额波动小于阈值、平均每月笔数不超过上限
///
/// 默认阈值见 [FixedRules.defaults]；用户可在统计页的固定支出设置面板里调。
/// 用户手动标的（[LedgerStore.fixedMarks]）不受这些阈值限制，手动排除的（[LedgerStore.fixedHides]）永远不认。
class LedgerFixed {
  static List<FixedExpense> detect(
    LedgerStore store, {
    DateTime? now,
    bool allBooks = false,
    Set<String> marks = const <String>{},
    Set<String> hides = const <String>{},
    FixedRules? rules,
  }) {
    final FixedRules r = rules ?? FixedRules.fromStore(store);
    final DateTime today = now ?? DateTime.now();
    final int nowIndex = today.year * 12 + today.month;
    final DateTime lookFrom = DateTime(today.year, today.month - (r.lookbackMonths - 1), 1);

    final Map<String, Map<int, int>> centsByMonth = <String, Map<int, int>>{};
    final Map<String, Map<int, int>> countByMonth = <String, Map<int, int>>{};
    final Map<String, DateTime> lastAt = <String, DateTime>{};
    for (final LedgerEntry e in store.allEntries) {
      if (!allBooks && e.bookId != store.activeBookId) continue;
      if (e.time.isBefore(lookFrom)) continue;
      if (e.type != EntryType.expense) continue;
      // 人情往来（转账/红包）与已退款原单不是真实开销，不参与
      if (e.categoryId == LedgerBreakdown.socialCategoryId ||
          e.categoryId == LedgerBreakdown.redPacketCategoryId ||
          e.tags.contains('红包') ||
          e.tags.contains('转账') ||
          e.refunded) {
        continue;
      }
      final String name = LedgerBreakdown.normalizeMerchant(LedgerBreakdown.merchantOf(e));
      if (name.isEmpty) continue;
      final int idx = e.time.year * 12 + e.time.month;
      centsByMonth.putIfAbsent(name, () => <int, int>{})[idx] = (centsByMonth[name]![idx] ?? 0) + e.amountCents;
      countByMonth.putIfAbsent(name, () => <int, int>{})[idx] = (countByMonth[name]![idx] ?? 0) + 1;
      final DateTime m = DateTime(e.time.year, e.time.month, 1);
      final DateTime? prev = lastAt[name];
      if (prev == null || m.isAfter(prev)) lastAt[name] = m;
    }

    // 名字先归一，再把「A加游泳健身」并进「A加游泳健身中心」这类别名
    final Map<String, String> canon = LedgerBreakdown.canonicalMap(centsByMonth.keys);
    final Map<String, Map<int, int>> cents = <String, Map<int, int>>{};
    final Map<String, Map<int, int>> counts = <String, Map<int, int>>{};
    final Map<String, DateTime> last = <String, DateTime>{};
    for (final String raw in centsByMonth.keys) {
      final String key = canon[raw] ?? raw;
      final Map<int, int> src = centsByMonth[raw]!;
      final Map<int, int> dst = cents.putIfAbsent(key, () => <int, int>{});
      final Map<int, int> cnt = counts.putIfAbsent(key, () => <int, int>{});
      final Map<int, int> srcCount = countByMonth[raw]!;
      for (final MapEntry<int, int> m in src.entries) {
        dst[m.key] = (dst[m.key] ?? 0) + m.value;
        cnt[m.key] = (cnt[m.key] ?? 0) + (srcCount[m.key] ?? 0);
      }
      final DateTime? l = lastAt[raw];
      if (l != null && (last[key] == null || l.isAfter(last[key]!))) last[key] = l;
    }

    final List<FixedExpense> out = <FixedExpense>[];
    for (final String name in cents.keys) {
      if (hides.contains(name)) continue;
      final Map<int, int> byMonth = cents[name]!;
      final DateTime? l = last[name];
      final bool manual = marks.contains(name);
      if (l == null) continue;

      final int months = byMonth.length;
      final int totalCents = byMonth.values.fold<int>(0, (int a, int b) => a + b);
      final int avgCents = totalCents ~/ months;
      final int totalCount = counts[name]!.values.fold<int>(0, (int a, int b) => a + b);

      if (manual) {
        out.add(
          FixedExpense(name: name, monthlyCents: avgCents, months: months, count: totalCount, lastAt: l, manual: true),
        );
        continue;
      }
      // 自动识别：连续月份、量级稳定、每月笔数不多、最近还在花
      if (months < r.minMonths) continue;
      if (nowIndex - (l.year * 12 + l.month) > r.maxStaleMonths) continue;
      if (!_consecutive(byMonth.keys.toList())) continue;
      final int minCents = byMonth.values.reduce((int a, int b) => a < b ? a : b);
      final int maxCents = byMonth.values.reduce((int a, int b) => a > b ? a : b);
      if (avgCents <= 0) continue;
      if ((maxCents - minCents) / avgCents > r.maxDeviation) continue;
      if (totalCount / months > r.maxPerMonth) continue;
      out.add(
        FixedExpense(name: name, monthlyCents: avgCents, months: months, count: totalCount, lastAt: l, manual: false),
      );
    }
    out.sort((FixedExpense a, FixedExpense b) => b.monthlyCents.compareTo(a.monthlyCents));
    return out;
  }

  /// 月份编号（year*12+month）是否连续
  static bool _consecutive(List<int> indexes) {
    if (indexes.isEmpty) return false;
    final List<int> sorted = indexes.toList()..sort();
    for (int i = 1; i < sorted.length; i++) {
      if (sorted[i] - sorted[i - 1] != 1) return false;
    }
    return true;
  }

  /// 每月提醒的下 N 个触发时间（当月已过就排到下月），供原生闹钟排期
  static List<DateTime> nextReminderDates({required int day, required int count, DateTime? now}) {
    final DateTime today = now ?? DateTime.now();
    final int clampedDay = day.clamp(1, 28);
    final List<DateTime> out = <DateTime>[];
    int offset = 0;
    while (out.length < count && offset < count + 12) {
      final DateTime candidate = DateTime(today.year, today.month + offset, clampedDay, 9);
      if (candidate.isAfter(today)) out.add(candidate);
      offset++;
    }
    return out;
  }
}
