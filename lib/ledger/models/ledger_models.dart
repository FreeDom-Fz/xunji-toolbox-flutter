import 'dart:math' as math;

import '../../i18n/app_language.dart';

/// 记账模块的领域模型与格式化工具
///
/// 金额全部用「分」的 int 保存：浮点数累加会出现 0.1+0.2 这类误差，
/// 账本对不上时很难说是哪里错了，所以存储与求和一律走整数，只在展示时转成元。
enum EntryType { expense, income, transfer }

EntryType entryTypeOf(String name) {
  for (final EntryType t in EntryType.values) {
    if (t.name == name) return t;
  }
  return EntryType.expense;
}

String entryTypeLabel(EntryType type) {
  final bool en = LanguageStore.instance.isEnglish;
  switch (type) {
    case EntryType.expense:
      return en ? 'Expense' : '支出';
    case EntryType.income:
      return en ? 'Income' : '收入';
    case EntryType.transfer:
      return en ? 'Transfer' : '转账';
  }
}

const int kIncomeColor = 0xFF25A26B;
const int kExpenseColor = 0xFFE0574E;
const int kTransferColor = 0xFF5B7FD6;

int typeColor(EntryType type) {
  switch (type) {
    case EntryType.expense:
      return kExpenseColor;
    case EntryType.income:
      return kIncomeColor;
    case EntryType.transfer:
      return kTransferColor;
  }
}

/// 一个账本：流水、账户、预算、周期规则各自独立；分类是一套共享主数据
class LedgerBook {
  LedgerBook({
    required this.id,
    required this.name,
    this.iconKey = 'wallet',
    this.hidden = false,
    this.order = 0,
    this.createdAt = '',
  });

  final String id;
  final String name;
  final String iconKey;

  /// 隐藏后不在主页切换条里出现，数据保留
  final bool hidden;
  final int order;
  final String createdAt;

  LedgerBook copyWith({String? name, bool? hidden, int? order}) {
    return LedgerBook(
      id: id,
      name: name ?? this.name,
      iconKey: iconKey,
      hidden: hidden ?? this.hidden,
      order: order ?? this.order,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'n': name,
    'ic': iconKey,
    'h': hidden,
    'o': order,
    'at': createdAt,
  };

  static LedgerBook fromJson(Map<String, dynamic> j) => LedgerBook(
    id: (j['id'] ?? '') as String,
    name: (j['n'] ?? '未命名账本') as String,
    iconKey: (j['ic'] ?? 'wallet') as String,
    hidden: (j['h'] ?? false) as bool,
    order: _int(j['o']),
    createdAt: (j['at'] ?? '') as String,
  );
}

/// 一条流水
class LedgerEntry {
  LedgerEntry({
    required this.id,
    required this.type,
    required this.amountCents,
    required this.accountId,
    required this.time,
    this.bookId = '',
    this.categoryId = '',
    this.toAccountId = '',
    this.note = '',
    this.tags = const <String>[],
    this.recurringId = '',
    this.externalId = '',
    this.refunded = false,
  });

  final String id;

  /// 属于哪个账本
  final String bookId;
  final EntryType type;
  final int amountCents;

  /// 支出 / 收入是分类 id；转账为空
  final String categoryId;

  /// 支出：付款账户；收入：收款账户；转账：转出账户
  final String accountId;

  /// 仅转账：转入账户
  final String toAccountId;

  final DateTime time;
  final String note;
  final List<String> tags;

  /// 由周期规则自动生成时记下规则 id，便于排查与删除
  final String recurringId;

  /// 外部账单的交易单号：重复导入时靠它去重，手工记的账为空
  final String externalId;

  /// 这笔支出后来退款了（导入时由退款行配对得出），统计净额时按它剔除
  final bool refunded;

  LedgerEntry copyWith({
    EntryType? type,
    int? amountCents,
    String? categoryId,
    String? accountId,
    String? toAccountId,
    DateTime? time,
    String? note,
    List<String>? tags,
    String? bookId,
  }) {
    return LedgerEntry(
      id: id,
      bookId: bookId ?? this.bookId,
      type: type ?? this.type,
      amountCents: amountCents ?? this.amountCents,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      toAccountId: toAccountId ?? this.toAccountId,
      time: time ?? this.time,
      note: note ?? this.note,
      tags: tags ?? this.tags,
      recurringId: recurringId,
      externalId: externalId,
      refunded: refunded,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'bk': bookId,
    'type': type.name,
    'amount': amountCents,
    'cat': categoryId,
    'acc': accountId,
    'to': toAccountId,
    't': time.toIso8601String(),
    'note': note,
    'tags': tags,
    if (recurringId.isNotEmpty) 'rid': recurringId,
    if (externalId.isNotEmpty) 'ext': externalId,
    if (refunded) 'rf': true,
  };

  static LedgerEntry fromJson(Map<String, dynamic> j) {
    return LedgerEntry(
      id: (j['id'] ?? '') as String,
      bookId: (j['bk'] ?? '') as String,
      type: entryTypeOf((j['type'] ?? 'expense') as String),
      amountCents: _int(j['amount']),
      categoryId: (j['cat'] ?? '') as String,
      accountId: (j['acc'] ?? '') as String,
      toAccountId: (j['to'] ?? '') as String,
      time: DateTime.tryParse((j['t'] ?? '') as String) ?? DateTime.now(),
      note: (j['note'] ?? '') as String,
      tags: ((j['tags'] as List<dynamic>?) ?? const <dynamic>[]).map((dynamic e) => '$e').toList(),
      recurringId: (j['rid'] ?? '') as String,
      externalId: (j['ext'] ?? '') as String,
      refunded: (j['rf'] ?? false) as bool,
    );
  }
}

/// 分类（一级；不做二级，靠命名里带「外卖」这类后缀也能用）
class LedgerCategory {
  LedgerCategory({
    required this.id,
    required this.name,
    required this.type,
    required this.iconKey,
    required this.color,
    this.hidden = false,
    this.order = 0,
    this.hideIn = const <String>[],
  });

  final String id;
  final String name;
  final EntryType type;
  final String iconKey;
  final int color;

  /// 全局隐藏（在全部账本都不出现）
  final bool hidden;
  final int order;

  /// 只在某些账本里不出现（分类是一套共享的，账本只标记「我不用这个」）
  final List<String> hideIn;

  LedgerCategory copyWith({
    String? name,
    String? iconKey,
    int? color,
    bool? hidden,
    int? order,
    EntryType? type,
    List<String>? hideIn,
  }) {
    return LedgerCategory(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconKey: iconKey ?? this.iconKey,
      color: color ?? this.color,
      hidden: hidden ?? this.hidden,
      order: order ?? this.order,
      hideIn: hideIn ?? this.hideIn,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'n': name,
    'ty': type.name,
    'ic': iconKey,
    'c': color,
    'h': hidden,
    'o': order,
    if (hideIn.isNotEmpty) 'hi': hideIn,
  };

  static LedgerCategory fromJson(Map<String, dynamic> j) => LedgerCategory(
    id: (j['id'] ?? '') as String,
    name: (j['n'] ?? '') as String,
    type: entryTypeOf((j['ty'] ?? 'expense') as String),
    iconKey: (j['ic'] ?? 'more') as String,
    color: _int(j['c'], kExpenseColor),
    hidden: (j['h'] ?? false) as bool,
    order: _int(j['o']),
    hideIn: ((j['hi'] as List<dynamic>?) ?? const <dynamic>[]).map((dynamic e) => e as String).toList(),
  );
}

/// 账户（现金 / 微信 / 支付宝 / 银行卡……）
class LedgerAccount {
  LedgerAccount({
    required this.id,
    required this.name,
    required this.iconKey,
    this.initialCents = 0,
    this.order = 0,
    this.bookId = '',
  });

  final String id;
  final String name;
  final String iconKey;

  /// 账户按账本私有：每个账本各有一份自己的现金 / 微信 / 支付宝 / 银行卡
  final String bookId;

  /// 期初余额，用户自己填；余额 = 期初 + 收入 - 支出 + 转入 - 转出
  final int initialCents;
  final int order;

  LedgerAccount copyWith({String? name, String? iconKey, int? initialCents, int? order, String? bookId}) {
    return LedgerAccount(
      id: id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      bookId: bookId ?? this.bookId,
      initialCents: initialCents ?? this.initialCents,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'n': name,
    'ic': iconKey,
    'bk': bookId,
    'init': initialCents,
    'o': order,
  };

  static LedgerAccount fromJson(Map<String, dynamic> j) => LedgerAccount(
    id: (j['id'] ?? '') as String,
    name: (j['n'] ?? '') as String,
    iconKey: (j['ic'] ?? 'wallet') as String,
    bookId: (j['bk'] ?? '') as String,
    initialCents: _int(j['init']),
    order: _int(j['o']),
  );
}

/// 预算：月度总额 + 按分类的月度上限
class LedgerBudget {
  LedgerBudget({this.totalCents = 0, Map<String, int>? byCategory}) : byCategory = byCategory ?? <String, int>{};

  final int totalCents;
  final Map<String, int> byCategory;

  bool get hasTotal => totalCents > 0;

  LedgerBudget copyWith({int? totalCents, Map<String, int>? byCategory}) =>
      LedgerBudget(totalCents: totalCents ?? this.totalCents, byCategory: byCategory ?? this.byCategory);

  Map<String, dynamic> toJson() => <String, dynamic>{'total': totalCents, 'cats': byCategory};

  static LedgerBudget fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> cats =
        (j['cats'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    return LedgerBudget(
      totalCents: _int(j['total']),
      byCategory: cats.map((String k, dynamic v) => MapEntry<String, int>(k, _int(v))),
    );
  }
}

enum RecurringFreq { daily, weekly, monthly }

RecurringFreq recurringFreqOf(String n) {
  for (final RecurringFreq f in RecurringFreq.values) {
    if (f.name == n) return f;
  }
  return RecurringFreq.monthly;
}

String recurringFreqLabel(RecurringFreq f) {
  final bool en = LanguageStore.instance.isEnglish;
  switch (f) {
    case RecurringFreq.daily:
      return en ? 'Daily' : '每天';
    case RecurringFreq.weekly:
      return en ? 'Weekly' : '每周';
    case RecurringFreq.monthly:
      return en ? 'Monthly' : '每月';
  }
}

/// 周期记账规则：打开 App 时把到期的账单补齐（不依赖后台服务与 WorkManager）
class RecurringRule {
  RecurringRule({
    required this.id,
    required this.type,
    required this.amountCents,
    required this.categoryId,
    required this.accountId,
    required this.freq,
    required this.startDate,
    this.bookId = '',
    this.toAccountId = '',
    this.note = '',
    this.hour = 12,
    this.minute = 0,
    this.lastDate = '',
    this.enabled = true,
  });

  final String id;

  /// 规则归属的账本，补齐时生成的流水也记在这个账本
  final String bookId;
  final EntryType type;
  final int amountCents;
  final String categoryId;
  final String accountId;
  final String toAccountId;
  final String note;
  final RecurringFreq freq;

  /// 规则从哪天开始生效（含当天）
  final DateTime startDate;
  final int hour;
  final int minute;

  /// 最后一次生成账单的日期（yyyy-mm-dd），空表示从未生成
  final String lastDate;
  final bool enabled;

  RecurringRule copyWith({bool? enabled, String? lastDate, int? amountCents, String? note, String? bookId}) {
    return RecurringRule(
      id: id,
      bookId: bookId ?? this.bookId,
      type: type,
      amountCents: amountCents ?? this.amountCents,
      categoryId: categoryId,
      accountId: accountId,
      toAccountId: toAccountId,
      note: note ?? this.note,
      freq: freq,
      startDate: startDate,
      hour: hour,
      minute: minute,
      lastDate: lastDate ?? this.lastDate,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'bk': bookId,
    'type': type.name,
    'amount': amountCents,
    'cat': categoryId,
    'acc': accountId,
    'to': toAccountId,
    'note': note,
    'freq': freq.name,
    'start': startDate.toIso8601String(),
    'h': hour,
    'mi': minute,
    'last': lastDate,
    'on': enabled,
  };

  static RecurringRule fromJson(Map<String, dynamic> j) => RecurringRule(
    id: (j['id'] ?? '') as String,
    bookId: (j['bk'] ?? '') as String,
    type: entryTypeOf((j['type'] ?? 'expense') as String),
    amountCents: _int(j['amount']),
    categoryId: (j['cat'] ?? '') as String,
    accountId: (j['acc'] ?? '') as String,
    toAccountId: (j['to'] ?? '') as String,
    note: (j['note'] ?? '') as String,
    freq: recurringFreqOf((j['freq'] ?? 'monthly') as String),
    startDate: DateTime.tryParse((j['start'] ?? '') as String) ?? DateTime.now(),
    hour: _int(j['h'], 12),
    minute: _int(j['mi']),
    lastDate: (j['last'] ?? '') as String,
    enabled: (j['on'] ?? true) as bool,
  );
}

/// 一个月的收支合计（趋势图用）
class LedgerMonthTotal {
  const LedgerMonthTotal({
    required this.year,
    required this.month,
    required this.incomeCents,
    required this.expenseCents,
  });

  final int year;
  final int month;
  final int incomeCents;
  final int expenseCents;

  int get netCents => incomeCents - expenseCents;
}

/// 日期与金额的格式化（自写，不引 intl）
class L {
  static const List<String> _weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  static const List<String> _weekdaysEn = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const List<String> _monthsEn = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String money(int cents) {
    final bool neg = cents < 0;
    final int abs = cents.abs();
    final String yuan = (abs ~/ 100).toString();
    final String fen = (abs % 100).toString().padLeft(2, '0');
    return '${neg ? '-' : ''}¥${thousands(yuan)}.$fen';
  }

  /// 不带符号的金额，用于图表刻度
  static String plain(int cents) {
    final int abs = cents.abs();
    final String yuan = (abs ~/ 100).toString();
    final String fen = (abs % 100).toString().padLeft(2, '0');
    if (fen == '00') return thousands(yuan);
    return '${thousands(yuan)}.$fen';
  }

  static String thousands(String digits) {
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
      b.write(digits[i]);
    }
    return b.toString();
  }

  /// 解析用户输入（容忍 ¥、逗号、空格、全角），失败返回 null
  static int? parseAmount(String raw) {
    String s = raw.replaceAll('¥', '').replaceAll('，', '').replaceAll(',', '').replaceAll(' ', '').trim();
    if (s.isEmpty) return null;
    final double? v = double.tryParse(s);
    if (v == null) return null;
    return (v * 100).round();
  }

  static String dateKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

  static String monthLabel(DateTime d) =>
      LanguageStore.instance.isEnglish
      ? '${_monthsEn[d.month - 1]} ${d.year}'
      : '${d.year} 年 ${d.month} 月';

  /// 只取月份简称，用于跨月区间（「Mar – Sep」）
  static String monthShort(DateTime d) => _monthsEn[d.month - 1];

  static String dayLabel(DateTime d) {
    final int w = math.max(0, math.min(6, d.weekday - 1));
    if (LanguageStore.instance.isEnglish) {
      return '${_monthsEn[d.month - 1]} ${d.day} · ${_weekdaysEn[w]}';
    }
    return '${d.month} 月 ${d.day} 日 ${_weekdays[w]}';
  }

  static String dayShort(DateTime d) => '${d.month}/${d.day}';

  /// 本月第一天与最后一天（按自然月）
  static DateTime monthStart(DateTime d) => DateTime(d.year, d.month, 1);

  static DateTime monthEnd(DateTime d) => DateTime(d.year, d.month + 1, 1).subtract(const Duration(milliseconds: 1));

  static DateTime addMonths(DateTime d, int delta) => DateTime(d.year, d.month + delta, 1);

  /// 两个日期相隔的自然月数（同一个月为 0，不看日）
  static int monthDiff(DateTime from, DateTime to) => (to.year - from.year) * 12 + (to.month - from.month);

  static bool sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;
}

int _int(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}
