import '../models/ledger_models.dart';
import 'bill_models.dart';
import '../../i18n/app_language.dart';
import 'ledger_breakdown.dart';
import 'ledger_store.dart';

/// 一条准备写入的流水（还没有解析成账户 id / 分类已定）
class BillDraft {
  BillDraft({
    required this.row,
    required this.type,
    required this.categoryId,
    required this.accountName,
    this.toAccountName = '',
    this.refunded = false,
    this.tags = const <String>[],
    this.byRule = false,
  });

  final BillRow row;
  final EntryType type;
  final String categoryId;

  /// 付款/收款账户名；落库前按名字换 id，找不到就新建
  final String accountName;

  /// 仅转账：转入账户名
  final String toAccountName;

  /// 这笔支出后来退款了（由退款行配对得出）
  final bool refunded;
  final List<String> tags;

  /// 分类来自「记住的规则」而不是关键词默认规则
  final bool byRule;

  String get note {
    final String peer = row.peer.trim();
    final String goods = row.goodsText;
    if (goods.isEmpty) return peer;
    if (peer.isEmpty) return goods;
    return '$peer · $goods';
  }

  int get amountCents => row.amountCents;
}

/// 对账的一行：账单自带汇总 vs 解析出来的数
class BillReconcile {
  const BillReconcile({required this.label, required this.expected, required this.actual, required this.isMoney});

  final String label;
  final int expected;
  final int actual;
  final bool isMoney;

  bool get ok => expected == actual;
}

/// 导入方案：解析结果 + 映射结果 + 对账结论，页面拿它做预览
class BillPlan {
  BillPlan({
    required this.doc,
    required this.drafts,
    required this.existing,
    required this.warnings,
    this.refundPairs = 0,
    this.unmatchedRefunds = 0,
  });

  final BillDoc doc;

  /// 本次要写进去的流水
  final List<BillDraft> drafts;

  /// 之前已经导入过、这次按交易单号跳过的原始行
  final List<BillRow> existing;

  final List<String> warnings;

  /// 配对成功的退款组数
  final int refundPairs;

  /// 有退款行但没找到对应支出的条数
  final int unmatchedRefunds;

  /// 分类是靠「记住的规则」定下来的笔数（预览页会单独提一句）
  int get ruledCount => drafts.where((BillDraft d) => d.byRule).length;

  int countOf(EntryType t) => drafts.where((BillDraft d) => d.type == t).length;

  int centsOf(EntryType t) =>
      drafts.where((BillDraft d) => d.type == t).fold(0, (int a, BillDraft d) => a + d.amountCents);

  int existingCountOf(EntryType t) => existing.where((BillRow r) => billTypeOf(r) == t).length;

  int existingCentsOf(EntryType t) =>
      existing.where((BillRow r) => billTypeOf(r) == t).fold(0, (int a, BillRow r) => a + r.amountCents);

  int get refundedCents => drafts.where((BillDraft d) => d.refunded).fold(0, (int a, BillDraft d) => a + d.amountCents);

  int get pendingCount => drafts.length;

  /// 账单自带汇总 vs（本次导入 + 已存在），逐项比对
  List<BillReconcile> get reconcile {
    final BillSummary declared = doc.declared ?? const BillSummary();
    if (!declared.valid) {
      return const <BillReconcile>[];
    }
    int sum(EntryType t) => centsOf(t) + existingCentsOf(t);
    int cnt(EntryType t) => countOf(t) + existingCountOf(t);
    return <BillReconcile>[
      BillReconcile(
        label: LanguageStore.instance.isEnglish ? 'Total rows' : '总笔数',
        expected: declared.count,
        actual: cnt(EntryType.expense) + cnt(EntryType.income) + cnt(EntryType.transfer),
        isMoney: false,
      ),
      BillReconcile(label: LanguageStore.instance.isEnglish ? 'Expense' : '支出', expected: declared.expenseCents, actual: sum(EntryType.expense), isMoney: true),
      BillReconcile(label: LanguageStore.instance.isEnglish ? 'Income' : '收入', expected: declared.incomeCents, actual: sum(EntryType.income), isMoney: true),
      BillReconcile(label: LanguageStore.instance.isEnglish ? 'Neutral' : '中性', expected: declared.neutralCents, actual: sum(EntryType.transfer), isMoney: true),
    ];
  }

  bool get reconciled => reconcile.every((BillReconcile r) => r.ok);
}

/// 成交结果
class BillApplyResult {
  const BillApplyResult({required this.inserted, required this.skipped, required this.createdAccounts});

  final int inserted;
  final int skipped;
  final List<String> createdAccounts;
}

/// 把账单行映射成记账流水：收支口径、分类规则、账户、去重、退款配对、对账
class BillImporter {
  BillImporter._();

  /// 微信账单里的「支付方式 / 交易对方」→ 我们账户名
  static const String wechatAccount = '微信';

  static BillPlan plan(BillDoc doc, LedgerStore store) {
    final Set<String> knownTradeNos = <String>{};
    for (final LedgerEntry e in store.allEntries) {
      // 只在当前账本里去重：同一笔交易记在别的账本上，不代表这个账本已经有了
      if (e.bookId != store.activeBookId) continue;
      if (e.externalId.isNotEmpty) knownTradeNos.add(e.externalId);
    }

    final List<String> warnings = <String>[];
    final List<BillDraft> drafts = <BillDraft>[];
    final List<BillRow> existing = <BillRow>[];

    for (final BillRow r in doc.rows) {
      if (r.tradeNo.isNotEmpty && knownTradeNos.contains(r.tradeNo)) {
        existing.add(r);
        continue;
      }
      drafts.add(_draftOf(r, warnings, store));
    }

    final ({int pairs, int unmatched}) refund = _pairRefunds(drafts, warnings);
    if (refund.unmatched > 0) {
      warnings.add(LanguageStore.instance.isEnglish ? '${refund.unmatched} refund(s) had no matching expense; recorded as income' : '有 ${refund.unmatched} 条退款没找到对应支出，仍按收入记入');
    }

    final BillSummary actual = doc.actual;
    // 解析区自身的一致性：明细合计 vs 说明区合计（找错行、丢行的最后一道闸）
    final BillSummary? declared = doc.declared;
    if (declared != null && declared.valid) {
      if (declared.count != actual.count) {
        warnings.add(LanguageStore.instance.isEnglish ? 'Rows read: ${actual.count} vs statement ${declared.count}. Some rows may be missing.' : '明细 ${actual.count} 笔 ≠ 说明区 ${declared.count} 笔，可能有个别行没读出来');
      }
      if (declared.expenseCents != actual.expenseCents) {
        warnings.add(LanguageStore.instance.isEnglish ? 'Expense total ${L.money(actual.expenseCents)} differs from statement ${L.money(declared.expenseCents)}' : '明细支出 ${L.money(actual.expenseCents)} ≠ 说明区 ${L.money(declared.expenseCents)}');
      }
      if (declared.incomeCents != actual.incomeCents) {
        warnings.add(LanguageStore.instance.isEnglish ? 'Income total ${L.money(actual.incomeCents)} differs from statement ${L.money(declared.incomeCents)}' : '明细收入 ${L.money(actual.incomeCents)} ≠ 说明区 ${L.money(declared.incomeCents)}');
      }
      if (declared.neutralCents != actual.neutralCents) {
        warnings.add(LanguageStore.instance.isEnglish ? 'Transfer total ${L.money(actual.neutralCents)} differs from statement ${L.money(declared.neutralCents)}' : '明细中性 ${L.money(actual.neutralCents)} ≠ 说明区 ${L.money(declared.neutralCents)}');
      }
    }

    return BillPlan(
      doc: doc,
      drafts: drafts,
      existing: existing,
      warnings: <String>[...warnings, ...doc.warnings],
      refundPairs: refund.pairs,
      unmatchedRefunds: refund.unmatched,
    );
  }

  /// 真写进去：先补齐缺的账户，再一次插入所有流水
  static Future<BillApplyResult> apply(BillPlan plan, LedgerStore store) async {
    final List<String> created = <String>[];
    final Map<String, String> accountIds = <String, String>{};

    String resolve(String name) {
      final String key = name.trim().isEmpty ? wechatAccount : name.trim();
      if (accountIds.containsKey(key)) return accountIds[key]!;
      for (final LedgerAccount a in store.allAccounts) {
        if (a.bookId != store.activeBookId) continue;
        if (a.name == key) {
          accountIds[key] = a.id;
          return a.id;
        }
      }
      return '';
    }

    final Set<String> needed = <String>{};
    for (final BillDraft d in plan.drafts) {
      needed.add(d.accountName.trim().isEmpty ? wechatAccount : d.accountName.trim());
      if (d.toAccountName.trim().isNotEmpty) needed.add(d.toAccountName.trim());
    }

    for (final String name in needed) {
      if (resolve(name).isNotEmpty) continue;
      final LedgerAccount a = await store.addAccount(name: name, iconKey: name.contains('银行') ? 'bank' : 'wallet');
      accountIds[name] = a.id;
      created.add(name);
    }

    final int ts = DateTime.now().microsecondsSinceEpoch;
    final List<LedgerEntry> entries = <LedgerEntry>[];
    for (int i = 0; i < plan.drafts.length; i++) {
      final BillDraft d = plan.drafts[i];
      final String fromName = d.accountName.trim().isEmpty ? wechatAccount : d.accountName.trim();
      final String fromId = accountIds[fromName] ?? '';
      final String toId = d.toAccountName.trim().isEmpty ? '' : (accountIds[d.toAccountName.trim()] ?? '');
      if (fromId.isEmpty) continue;
      if (d.type == EntryType.transfer && toId.isEmpty) continue;
      entries.add(
        LedgerEntry(
          id: 'imp_${ts}_$i',
          bookId: store.activeBookId,
          type: d.type,
          amountCents: d.amountCents,
          categoryId: d.type == EntryType.transfer ? '' : d.categoryId,
          accountId: fromId,
          toAccountId: toId,
          time: d.row.time,
          note: d.note,
          tags: d.tags,
          externalId: d.row.tradeNo,
          refunded: d.refunded,
        ),
      );
    }

    await store.addEntries(entries);
    return BillApplyResult(inserted: entries.length, skipped: plan.existing.length, createdAccounts: created);
  }

  // ---------- 单行映射 ----------

  static BillDraft _draftOf(BillRow r, List<String> warnings, LedgerStore store) {
    final String pay = r.payMethod.trim();
    final String accountName = pay.isEmpty || pay == '/' || pay == '零钱' ? wechatAccount : pay;

    if (r.direction == BillDirection.neutral) {
      return _neutralDraft(r, accountName, warnings);
    }

    if (r.direction == BillDirection.expense) {
      // 用户改过分类的商户优先：同一个人以前把这家店从「其他」改成了「餐饮」，
      // 下次导入就不该再按关键词重新猜回去
      final String? rule = store.ruleCategoryFor(LedgerBreakdown.normalizeMerchant(r.peer));
      return BillDraft(
        row: r,
        type: EntryType.expense,
        categoryId: rule ?? expenseCategoryOf(r),
        byRule: rule != null,
        accountName: accountName,
        tags: _tagsOf(r),
      );
    }

    return BillDraft(
      row: r,
      type: EntryType.income,
      categoryId: incomeCategoryOf(r),
      accountName: accountName,
      tags: _tagsOf(r),
    );
  }

  /// 中性交易：提现 / 充值这类钱只是换个口袋，记成转账，不进收支统计
  static BillDraft _neutralDraft(BillRow r, String accountName, List<String> warnings) {
    final String type = r.tradeType;
    if (type.contains('提现')) {
      return BillDraft(
        row: r,
        type: EntryType.transfer,
        categoryId: '',
        accountName: wechatAccount,
        toAccountName: _bankNameOf(r),
        tags: const <String>['微信账单', '提现'],
      );
    }
    if (type.contains('充值')) {
      return BillDraft(
        row: r,
        type: EntryType.transfer,
        categoryId: '',
        accountName: _bankNameOf(r),
        toAccountName: wechatAccount,
        tags: const <String>['微信账单', '充值'],
      );
    }
    warnings.add(LanguageStore.instance.isEnglish
        ? 'Row ${r.rowIndex} is neutral (${type.isEmpty ? 'no type' : type}), recorded as a transfer; check the account'
        : '第 ${r.rowIndex} 行是中性交易（${type.isEmpty ? '无类型' : type}），按转账记入，账户请自行确认');
    return BillDraft(
      row: r,
      type: EntryType.transfer,
      categoryId: '',
      accountName: wechatAccount,
      toAccountName: accountName == wechatAccount ? '银行卡' : accountName,
      tags: const <String>['微信账单', '中性'],
    );
  }

  static String _bankNameOf(BillRow r) {
    final String pay = r.payMethod.trim();
    if (pay.isNotEmpty && pay != '/') return pay;
    final String peer = r.peer.trim();
    if (peer.contains('银行')) return peer;
    return '银行卡';
  }

  static List<String> _tagsOf(BillRow r) {
    final List<String> tags = <String>['微信账单'];
    if (r.isRefund && r.direction == BillDirection.income) tags.add('退款');
    if (r.status.contains('已全额退款')) tags.add('已退款');
    if (r.tradeType.contains('红包')) tags.add('红包');
    if (r.tradeType.contains('转账')) tags.add('转账');
    if (r.peer.contains('奖励') || r.peer.contains('短剧')) tags.add('任务奖励');
    return tags;
  }

  /// 支出分类：先看交易类型（转账/红包是人情），再看对方与商品关键词
  static String expenseCategoryOf(BillRow r) {
    final String type = r.tradeType;
    if (type.contains('红包') || type.contains('转账')) return 'cat_social';
    final String text = '${r.peer} ${r.goodsText}';
    if (_hit(text, <String>['食堂', '餐', '饭', '粉', '面', '奶茶', '咖啡', '烧烤', '早点', '小吃', '饮食', '外卖'])) {
      return 'cat_food';
    }
    if (_hit(text, <String>['超市', '便利', '百货', '商场', '生活', '日杂', '杂货'])) return 'cat_daily';
    if (_hit(text, <String>['电信', '移动', '联通', '话费', '宽带', '流量'])) return 'cat_phone';
    if (_hit(text, <String>['淘宝', '拼多多', '京东', '天猫', '抖音电商', '电商', '商城', '优选'])) return 'cat_shop';
    if (_hit(text, <String>['文具', '书店', '学校', '教育', '培训', '课程', '书店'])) return 'cat_study';
    if (_hit(text, <String>['药', '医院', '诊所', '体检'])) return 'cat_health';
    if (_hit(text, <String>['健身', '游泳', '游戏', '短剧', '会员', '娱乐', '网吧', '电影', '网咖'])) return 'cat_fun';
    if (_hit(text, <String>['公交', '地铁', '打车', '出租', '加油', '停车', '火车', '高铁'])) return 'cat_transport';
    return 'cat_other_ex';
  }

  /// 收入分类：红包单独，退款与转账/奖励归其他
  static String incomeCategoryOf(BillRow r) {
    if (r.tradeType.contains('红包')) return 'cat_redpacket';
    if (r.peer.contains('工资') || r.peer.contains('薪')) return 'cat_salary';
    return 'cat_other_in';
  }

  static bool _hit(String text, List<String> words) {
    for (final String w in words) {
      if (text.contains(w)) return true;
    }
    return false;
  }

  // ---------- 退款配对 ----------

  /// 退款行与支出行配对：同金额、时间在后 60 天内优先，其次同名商户且支出金额不小于退款额（部分退款）
  static ({int pairs, int unmatched}) _pairRefunds(List<BillDraft> drafts, List<String> warnings) {
    final List<BillDraft> refunds = drafts
        .where((BillDraft d) => d.type == EntryType.income && d.row.isRefund)
        .toList();
    int unmatched = 0;
    for (final BillDraft refund in refunds) {
      BillDraft? best;
      int bestScore = -1;
      for (final BillDraft d in drafts) {
        if (d.type != EntryType.expense) continue;
        if (d.refunded) continue;
        final Duration gap = refund.row.time.difference(d.row.time);
        if (gap.isNegative || gap.inDays > 60) continue;
        final bool samePeer = d.row.peer.trim() == refund.row.peer.trim();
        final bool exact = d.amountCents == refund.amountCents;
        final bool partial = samePeer && d.amountCents > refund.amountCents;
        if (!exact && !partial) continue;
        // 分数：同金额 > 同商户；越接近越好
        final int score = (exact ? 1000 : 500) + (samePeer ? 200 : 0) - gap.inHours;
        if (score > bestScore) {
          bestScore = score;
          best = d;
        }
      }
      if (best == null) {
        unmatched++;
        continue;
      }
      final int idx = drafts.indexOf(best);
      drafts[idx] = BillDraft(
        row: best.row,
        type: best.type,
        categoryId: best.categoryId,
        byRule: best.byRule,
        accountName: best.accountName,
        refunded: true,
        tags: best.tags,
      );
    }
    return (pairs: refunds.length - unmatched, unmatched: unmatched);
  }
}

/// 账单行落到记账类型：支出 / 收入 / 中性走转账
EntryType billTypeOf(BillRow r) {
  if (r.direction == BillDirection.neutral) return EntryType.transfer;
  return r.direction == BillDirection.expense ? EntryType.expense : EntryType.income;
}
