import '../../i18n/app_language.dart';

/// 外部账单（微信支付「账单流水文件」）的中间模型
///
/// 只表达原始账单里的一行，不做任何业务映射；映射与对账在 bill_import.dart。
/// 金额一律用「分」的 int，与记账模块内部的金额口径保持一致。
enum BillDirection { expense, income, neutral }

String billDirectionLabel(BillDirection d) {
  switch (d) {
    case BillDirection.expense:
      return LanguageStore.instance.isEnglish ? 'Expense' : '支出';
    case BillDirection.income:
      return LanguageStore.instance.isEnglish ? 'Income' : '收入';
    case BillDirection.neutral:
      return LanguageStore.instance.isEnglish ? 'Neutral' : '中性';
  }
}

/// 账单里的一行
class BillRow {
  const BillRow({
    required this.time,
    required this.tradeType,
    required this.peer,
    required this.goods,
    required this.direction,
    required this.amountCents,
    required this.payMethod,
    required this.status,
    required this.tradeNo,
    required this.merchantNo,
    required this.remark,
    required this.rowIndex,
  });

  /// 交易时间（账单里是 UTC+08:00 的本地时间）
  final DateTime time;

  /// 交易类型：商户消费 / 转账 / 扫二维码付款 / 微信红包 / 零钱提现 / ……
  final String tradeType;

  /// 交易对方（商户名或人名）
  final String peer;

  /// 商品：商户消费里常是 `PCD主扫-…` 这种流水号，对分类无用
  final String goods;
  final BillDirection direction;
  final int amountCents;

  /// 支付方式：零钱 / 招商银行储蓄卡(4617) / `/`（无）
  final String payMethod;

  /// 当前状态：支付成功 / 已全额退款 / 已退款¥1.88 / ……
  final String status;
  final String tradeNo;
  final String merchantNo;
  final String remark;

  /// 原始表里的行号（从 1 开始），报错时能指回去
  final int rowIndex;

  /// 退款行：类型或状态里带「退款」
  bool get isRefund => tradeType.contains('退款') || status.contains('退款');

  /// 状态里写了具体退回金额时取出来（微信有「已退款¥1.88」「已退款(¥1.88)」两种写法）
  int? get refundedCents {
    final RegExp re = RegExp(r'退款[（(]?¥?([0-9]+(?:\.[0-9]+)?)');
    final Match? m = re.firstMatch(status);
    if (m == null) return null;
    return _centsOf(m.group(1)!);
  }

  /// 商品字段能否当备注用：`PCD主扫-…` 这类是商户流水号，不展示
  String get goodsText {
    final String g = goods.trim();
    if (g.isEmpty || g == '/') return '';
    if (g.startsWith('PCD') || g.startsWith('QR') || g.startsWith('SWA')) return '';
    return g;
  }
}

/// 账单自带的汇总（文件开头的「共 531 笔」「收入：121 笔 5233.99 元」那几行）
class BillSummary {
  const BillSummary({this.count = 0, this.incomeCents = 0, this.expenseCents = 0, this.neutralCents = 0});

  final int count;
  final int incomeCents;
  final int expenseCents;
  final int neutralCents;

  bool get valid => count > 0;
}

/// 一份解析完的账单
class BillDoc {
  const BillDoc({
    required this.rows,
    this.fileName = '',
    this.nickname = '',
    this.beginAt,
    this.endAt,
    this.exportedAt,
    this.declared,
    this.warnings = const <String>[],
  });

  final List<BillRow> rows;
  final String fileName;
  final String nickname;
  final DateTime? beginAt;
  final DateTime? endAt;
  final DateTime? exportedAt;
  final BillSummary? declared;

  /// 解析阶段发现的可疑点（缺列、金额读不出、行号跳号……），导入前展示给用户
  final List<String> warnings;

  int get expenseCount => rows.where((BillRow r) => r.direction == BillDirection.expense).length;
  int get incomeCount => rows.where((BillRow r) => r.direction == BillDirection.income).length;
  int get neutralCount => rows.where((BillRow r) => r.direction == BillDirection.neutral).length;

  int sumOf(BillDirection d) =>
      rows.where((BillRow r) => r.direction == d).fold(0, (int a, BillRow r) => a + r.amountCents);

  BillSummary get actual => BillSummary(
    count: rows.length,
    incomeCents: sumOf(BillDirection.income),
    expenseCents: sumOf(BillDirection.expense),
    neutralCents: sumOf(BillDirection.neutral),
  );
}

int _centsOf(String raw) {
  final String cleaned = raw.replaceAll(RegExp(r'[¥￥,\s]'), '');
  final double? v = double.tryParse(cleaned);
  if (v == null) return 0;
  return (v * 100).round();
}

/// 供解析器使用的金额解析（`¥1,234.56` 这类也能吃）
int parseBillCents(String raw) => _centsOf(raw);
