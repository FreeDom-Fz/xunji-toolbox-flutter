import '../../i18n/app_language.dart';
import '../models/ledger_models.dart';
import 'ledger_store.dart';

/// 某个商户（对手方）的支出合计
class MerchantTotal {
  const MerchantTotal({required this.name, required this.count, required this.cents});

  final String name;
  final int count;
  final int cents;
}

/// 统计页的四口径拆分：真实消费 / 人情往来 / 资金搬运 / 退款冲抵，
/// 外加「碎笔（单笔 < ¥5）」与支出 Top 商户。
///
/// 口径来源：微信账单导入后，转账与红包落进「人情」（`cat_social`），
/// 提现 / 充值落成 `EntryType.transfer`（资金搬运，不进收支），
/// 退款配对的原始支出带 `refunded` 标记，退款行带「退款」标签。
class LedgerBreakdown {
  const LedgerBreakdown({
    required this.from,
    required this.to,
    required this.incomeCents,
    required this.expenseCents,
    required this.socialExpenseCents,
    required this.socialExpenseCount,
    required this.socialIncomeCents,
    required this.socialIncomeCount,
    required this.consumptionCents,
    required this.consumptionCount,
    required this.transferCents,
    required this.transferCount,
    required this.refundedExpenseCents,
    required this.refundedExpenseCount,
    required this.refundIncomeCents,
    required this.refundIncomeCount,
    required this.microCents,
    required this.microCount,
    required this.topMerchants,
    required this.microMerchants,
  });

  final DateTime from;
  final DateTime to;

  final int incomeCents;
  final int expenseCents;

  /// 人情：支出里的转账与红包
  final int socialExpenseCents;
  final int socialExpenseCount;

  /// 人情：收入里的红包（含转账收款）
  final int socialIncomeCents;
  final int socialIncomeCount;

  /// 真实消费 = 支出 − 人情支出 − 已退款原支出
  final int consumptionCents;
  final int consumptionCount;

  /// 资金搬运：提现 / 充值这类中性交易，金额是流水绝对值合计
  final int transferCents;
  final int transferCount;

  /// 退款冲抵：被退款的原支出 + 退款回来的收入
  final int refundedExpenseCents;
  final int refundedExpenseCount;
  final int refundIncomeCents;
  final int refundIncomeCount;

  /// 碎笔：单笔小于 5 元（500 分）的支出
  final int microCents;
  final int microCount;

  /// 支出 Top 商户（按金额倒序，已剔除人情与资金搬运）
  final List<MerchantTotal> topMerchants;

  /// 碎笔里的 Top 商户（按金额倒序）
  final List<MerchantTotal> microMerchants;

  static const int microThresholdCents = 500;
  static const String socialCategoryId = 'cat_social';
  static const String redPacketCategoryId = 'cat_redpacket';
  static const String refundTag = '退款';

  /// 商户名取自备注的首段：导入流水是「交易对方 · 商品」，手记账单就是备注原文
  static String merchantOf(LedgerEntry e) {
    final String note = e.note.trim();
    if (note.isEmpty) return '';
    final int idx = note.indexOf(' · ');
    if (idx > 0) return note.substring(0, idx).trim();
    return note;
  }

  /// 商户名归一：同一家店在不同账单里常写成不同样子，先抹掉可有可无的前后缀
  ///
  /// 处理两类噪声：
  /// - 行政区前缀：`吉水县莲洁超市` → `莲洁超市`（前缀 2–5 个汉字 + 省/市/县/区/镇/乡，且后面还剩 ≥3 字）
  /// - 公司后缀：`XX有限责任公司` / `XX有限公司` / `XX分公司` 收尾的去掉
  ///
  /// 只做这两类机械规则，不改动词根（`A加游泳健身` 与 `A加游泳健身中心` 留给 [canonicalMap]
  /// 按包含关系合并），避免把两个不相干的店名凑到一起。
  static String normalizeMerchant(String raw) {
    String n = raw.trim();
    if (n.isEmpty) return '';
    n = n.replaceFirst(RegExp(r'^[\u4e00-\u9fa5]{2,5}(?:省|市|县|区|镇|乡)(?=[\u4e00-\u9fa5]{3,})'), '');
    // 只剥尾部主体后缀，不动名字本身（早年版把「某某科技有限公司」整串吃成空串）
    for (int i = 0; i < 2; i++) {
      final String next = n.replaceFirst(RegExp(r'(?:股份有限公司|有限责任公司|有限公司|分公司)$'), '');
      if (next == n) break;
      n = next;
    }
    return n.trim();
  }

  /// 把一批归一后的名字合并成「一组名字 → 规范名」
  ///
  /// 规则：短名字整段出现在长名字里、短名字至少 4 字、长度差 ≤ 3，
  /// 就并到长名字上（`A加游泳健身` 并入 `A加游泳健身中心`，`莲洁超市` 并入 `莲洁超市XX`）。
  /// 4 字下限是为了别把「超市」「食堂」这种通用词当成别名。
  static Map<String, String> canonicalMap(Iterable<String> names) {
    final List<String> uniq = names.where((String n) => n.isNotEmpty).toSet().toList();
    uniq.sort((String a, String b) {
      final int byLen = b.length.compareTo(a.length);
      return byLen != 0 ? byLen : a.compareTo(b);
    });
    final Map<String, String> out = <String, String>{};
    final List<String> canon = <String>[];
    for (final String n in uniq) {
      String? hit;
      for (final String c in canon) {
        if (n.length < 4) break;
        if (c.contains(n) && c.length - n.length <= 3) {
          hit = c;
          break;
        }
      }
      out[n] = hit ?? n;
      if (hit == null) canon.add(n);
    }
    return out;
  }

  /// 流水里的商户是否属于某个（归一后的）商户名：等号 + 包含关系，容差同上
  static bool merchantMatches(LedgerEntry e, String target) {
    final String raw = normalizeMerchant(merchantOf(e));
    final String t = normalizeMerchant(target);
    if (raw.isEmpty || t.isEmpty) return false;
    if (raw == t) return true;
    if (t.length >= 4 && raw.contains(t) && raw.length - t.length <= 3) return true;
    if (raw.length >= 4 && t.contains(raw) && t.length - raw.length <= 3) return true;
    return false;
  }

  /// 同环比文案：`+12.4%` / `−3.1%` / `持平` / `新增`（上一区间为 0）
  ///
  /// 百分比取绝对值小于 0.05% 时算持平，避免 0.0% 这种没意义的噪声。
  static String deltaText(int current, int previous) {
    if (current == 0 && previous == 0) return '—';
    if (previous == 0) return LanguageStore.instance.isEnglish ? 'New' : '新增';
    if (current == previous) return LanguageStore.instance.isEnglish ? 'Flat' : '持平';
    final double pct = (current - previous) / previous * 100;
    if (pct.abs() < 0.05) return LanguageStore.instance.isEnglish ? 'Flat' : '持平';
    final String num = pct.abs() >= 1000 ? pct.abs().toStringAsFixed(0) : pct.abs().toStringAsFixed(1);
    final String trimmed = num.endsWith('.0') ? num.substring(0, num.length - 2) : num;
    return '${pct > 0 ? '+' : '−'}$trimmed%';
  }

  static LedgerBreakdown of(LedgerStore store, {required DateTime from, required DateTime to, bool allBooks = false}) {
    int income = 0;
    int expense = 0;
    int socialExpense = 0;
    int socialExpenseCount = 0;
    int socialIncome = 0;
    int socialIncomeCount = 0;
    int transfer = 0;
    int transferCount = 0;
    int refundedExpense = 0;
    int refundedExpenseCount = 0;
    int refundIncome = 0;
    int refundIncomeCount = 0;
    int micro = 0;
    int microCount = 0;

    final Map<String, int> merchantCents = <String, int>{};
    final Map<String, int> merchantCount = <String, int>{};
    final Map<String, int> microMerchantCents = <String, int>{};
    final Map<String, int> microMerchantCount = <String, int>{};

    // 先把窗口里出现过的商户名归一化并算好「别名 → 规范名」，聚合一律按规范名落键
    final Set<String> names = <String>{};
    for (final LedgerEntry e in store.allEntries) {
      if (!allBooks && e.bookId != store.activeBookId) continue;
      if (e.time.isBefore(from) || !e.time.isBefore(to)) continue;
      if (e.type != EntryType.expense) continue;
      final String m = normalizeMerchant(merchantOf(e));
      if (m.isNotEmpty) names.add(m);
    }
    final Map<String, String> canon = canonicalMap(names);

    for (final LedgerEntry e in store.allEntries) {
      if (!allBooks && e.bookId != store.activeBookId) continue;
      if (e.time.isBefore(from) || !e.time.isBefore(to)) continue;

      final int cents = e.amountCents;
      final String rawMerchant = e.type == EntryType.expense ? normalizeMerchant(merchantOf(e)) : '';
      final String m = canon[rawMerchant] ?? rawMerchant;
      final bool isSocial =
          e.categoryId == socialCategoryId ||
          e.categoryId == redPacketCategoryId ||
          e.tags.contains('红包') ||
          e.tags.contains('转账');

      switch (e.type) {
        case EntryType.income:
          income += cents;
          if (isSocial) {
            socialIncome += cents;
            socialIncomeCount++;
          }
          if (e.tags.contains(refundTag)) {
            refundIncome += cents;
            refundIncomeCount++;
          }
          break;
        case EntryType.expense:
          expense += cents;
          if (isSocial) {
            socialExpense += cents;
            socialExpenseCount++;
            break;
          }
          if (e.refunded) {
            refundedExpense += cents;
            refundedExpenseCount++;
          }
          if (cents > 0 && cents < microThresholdCents) {
            micro += cents;
            microCount++;
            if (m.isNotEmpty) {
              microMerchantCents[m] = (microMerchantCents[m] ?? 0) + cents;
              microMerchantCount[m] = (microMerchantCount[m] ?? 0) + 1;
            }
          }
          if (m.isNotEmpty) {
            merchantCents[m] = (merchantCents[m] ?? 0) + cents;
            merchantCount[m] = (merchantCount[m] ?? 0) + 1;
          }
          break;
        case EntryType.transfer:
          transfer += cents;
          transferCount++;
          break;
      }
    }

    final int consumption = expense - socialExpense - refundedExpense;
    final int consumptionCount = _countConsumption(store, from: from, to: to, allBooks: allBooks);

    List<MerchantTotal> rank(Map<String, int> centsMap, Map<String, int> countMap) {
      final List<MerchantTotal> out = <MerchantTotal>[
        for (final MapEntry<String, int> e in centsMap.entries)
          MerchantTotal(name: e.key, count: countMap[e.key] ?? 0, cents: e.value),
      ];
      out.sort((MerchantTotal a, MerchantTotal b) {
        final int byCents = b.cents.compareTo(a.cents);
        return byCents != 0 ? byCents : b.count.compareTo(a.count);
      });
      return out;
    }

    return LedgerBreakdown(
      from: from,
      to: to,
      incomeCents: income,
      expenseCents: expense,
      socialExpenseCents: socialExpense,
      socialExpenseCount: socialExpenseCount,
      socialIncomeCents: socialIncome,
      socialIncomeCount: socialIncomeCount,
      consumptionCents: consumption < 0 ? 0 : consumption,
      consumptionCount: consumptionCount,
      transferCents: transfer,
      transferCount: transferCount,
      refundedExpenseCents: refundedExpense,
      refundedExpenseCount: refundedExpenseCount,
      refundIncomeCents: refundIncome,
      refundIncomeCount: refundIncomeCount,
      microCents: micro,
      microCount: microCount,
      topMerchants: rank(merchantCents, merchantCount),
      microMerchants: rank(microMerchantCents, microMerchantCount),
    );
  }

  static int _countConsumption(
    LedgerStore store, {
    required DateTime from,
    required DateTime to,
    required bool allBooks,
  }) {
    int count = 0;
    for (final LedgerEntry e in store.allEntries) {
      if (!allBooks && e.bookId != store.activeBookId) continue;
      if (e.time.isBefore(from) || !e.time.isBefore(to)) continue;
      if (e.type != EntryType.expense) continue;
      if (e.categoryId == socialCategoryId ||
          e.categoryId == redPacketCategoryId ||
          e.tags.contains('红包') ||
          e.tags.contains('转账')) {
        continue;
      }
      if (e.refunded) continue;
      count++;
    }
    return count;
  }
}
