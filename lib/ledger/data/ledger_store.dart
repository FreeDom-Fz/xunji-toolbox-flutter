import '../../i18n/app_language.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ledger_models.dart';
import 'ledger_breakdown.dart';
import 'ledger_defaults.dart';

/// 账本数据仓：所有数据只落本机 shared_preferences（单键 JSON），不联网
///
/// 为什么不是 sqflite：这一版只要「几千条流水 + 组合筛选」，JSON 全量读进内存足够，
/// 而多引一个带原生实现的插件会抬高构建与升级风险。上限 5,000 条/账本，超出按时间淘汰。
///
/// 多账本口径：
/// - 流水 / 账户 / 预算 / 周期规则都带 bookId，各账本独立；
/// - 分类是一套全局主数据，账本只在自己的 [LedgerCategory.hideIn] 里标记「我不用」；
/// - 除 [allEntries] 这类显式「全部」接口外，公开的 entries/accounts/budget/recurring
///   一律只返回**当前账本**，页面因此不用逐个改查询范围。
class LedgerStore extends ChangeNotifier {
  LedgerStore._();

  static final LedgerStore instance = LedgerStore._();

  static const String storageKey = 'ledger_data_v1';

  /// 迁移前把原始串另存一份，万一新版解析异常还能人工救回
  static const String rawBackupKey = 'ledger_data_v1_raw';

  /// 每个账本各自保留的流水条数上限
  ///
  /// 531 笔/年是正常量级，原来 5000 太紧（4 年就顶），现在放到 2 万（约 20 年）。
  /// 超限时 [_trim] 按时间保留最近的，不做归档 UI；真到这一步该先导出备份再分账本。
  static const int maxEntries = 20000;

  /// 默认账本（旧数据全部迁到这里）
  static const String defaultBookId = 'bk_daily';
  static const String defaultBookName = '日常';

  bool _loaded = false;
  bool get loaded => _loaded;

  List<LedgerBook> _books = <LedgerBook>[];
  String _activeBookId = defaultBookId;
  List<LedgerEntry> _entries = <LedgerEntry>[];
  List<LedgerCategory> _categories = <LedgerCategory>[];
  List<LedgerAccount> _accounts = <LedgerAccount>[];
  Map<String, LedgerBudget> _budgets = <String, LedgerBudget>{};
  List<RecurringRule> _recurring = <RecurringRule>[];
  bool _lockEnabled = false;
  String _lastAccountId = '';

  /// 统计页上次看的口径：month / year，以及月视图下的区间跨度（1–24）
  String _statsMode = 'month';
  int _statsSpan = 1;

  /// 固定支出：手动标记 / 手动排除的商户名（都是归一后的名字），以及每月提醒设置
  Set<String> _fixedMarks = <String>{};
  Set<String> _fixedHides = <String>{};
  bool _fixedReminder = false;
  int _fixedReminderDay = 1;

  /// 固定支出的识别条件（用户在设置面板里可调；默认值见 FixedRules.defaults）
  int _fixedMinMonths = 3;
  int _fixedDeviationPct = 10;
  int _fixedPerMonthTenth = 25;
  int _fixedMaxStaleMonths = 2;
  int _fixedLookbackMonths = 8;

  /// 上次导出备份的时间（只用于「该备份了」的提示，不影响数据）
  DateTime? _lastBackupAt;

  /// 分类规则记忆：归一后的商户名 → 分类 id（只记支出）
  ///
  /// 用户在流水里把某家店的分类改掉，下一次导入同一家店就自动落到这个分类，
  /// 省掉每次导入后逐笔重分一遍。键是 [LedgerBreakdown.normalizeMerchant] 之后的名字，
  /// 所以「吉水县莲洁超市」记下的规则，下次来「莲洁超市」也能命中。
  Map<String, String> _categoryRules = <String, String>{};

  /// 当前记住的规则（归一后商户名 → 分类 id）
  Map<String, String> get categoryRules => Map<String, String>.unmodifiable(_categoryRules);

  /// 按商户名找记住的分类：先精确命中，再按「包含且长度差 ≤3」容差命中
  ///
  /// 传进来的商户名应当已经过 `LedgerBreakdown.normalizeMerchant`；
  /// 若这条规则指向的分类已被删除，就当没记过（返回 null）。
  String? ruleCategoryFor(String merchant) {
    final String key = merchant.trim();
    if (key.isEmpty) return null;
    String? hit = _categoryRules[key];
    if (hit == null) {
      for (final MapEntry<String, String> e in _categoryRules.entries) {
        final String k = e.key;
        if (k.length >= 4 && key.length >= 4 && k != key) {
          if (k.contains(key) && k.length - key.length <= 3) {
            hit = e.value;
            break;
          }
          if (key.contains(k) && key.length - k.length <= 3) {
            hit = e.value;
            break;
          }
        }
      }
    }
    if (hit == null || hit.isEmpty) return null;
    if (categoryById(hit) == null) return null;
    return hit;
  }

  /// 记一条规则；分类为空或不存在的直接忽略
  Future<void> setCategoryRule(String merchant, String categoryId) async {
    final String key = merchant.trim();
    if (key.isEmpty) return;
    if (categoryById(categoryId) == null) return;
    if (_categoryRules[key] == categoryId) return;
    _categoryRules[key] = categoryId;
    await _save();
  }

  Future<void> removeCategoryRule(String merchant) async {
    if (_categoryRules.remove(merchant.trim()) == null) return;
    await _save();
  }

  Future<void> clearCategoryRules() async {
    if (_categoryRules.isEmpty) return;
    _categoryRules.clear();
    await _save();
  }

  /// 从刚改过分类的流水里学规则：只学支出、只学有商户名（备注首段）的
  ///
  /// 返回真正记住的商户名（同一个商户多次出现只算一次），供页面提示「已记住 N 家」。
  Future<List<String>> learnCategoryRules(Iterable<LedgerEntry> entries, String categoryId) async {
    if (categoryById(categoryId) == null) return const <String>[];
    final List<String> learned = <String>[];
    for (final LedgerEntry e in entries) {
      if (e.type != EntryType.expense) continue;
      final String name = merchantNameOf(e);
      if (name.length < 2) continue;
      if (_categoryRules[name] == categoryId) continue;
      _categoryRules[name] = categoryId;
      learned.add(name);
    }
    if (learned.isEmpty) return learned;
    await _save();
    return learned;
  }

  /// 有多少条历史支出会因规则而改分类（设置页「按规则重分」前给用户看个数字）
  ///
  /// 只数当前账本，和 [applyCategoryRulesToEntries] 的口径一致。
  int countRuleableEntries() {
    int n = 0;
    for (final LedgerEntry e in _entries) {
      if (e.bookId != _activeBookId) continue;
      if (e.type != EntryType.expense) continue;
      final String? rule = ruleCategoryFor(merchantNameOf(e));
      if (rule == null || rule == e.categoryId) continue;
      n++;
    }
    return n;
  }

  /// 把已记住的规则套到历史流水上（只改当前账本的支出），返回改动的笔数
  Future<int> applyCategoryRulesToEntries() async {
    int n = 0;
    for (int i = 0; i < _entries.length; i++) {
      final LedgerEntry e = _entries[i];
      if (e.bookId != _activeBookId) continue;
      if (e.type != EntryType.expense) continue;
      final String? rule = ruleCategoryFor(merchantNameOf(e));
      if (rule == null || rule == e.categoryId) continue;
      _entries[i] = e.copyWith(categoryId: rule);
      n++;
    }
    if (n == 0) return 0;
    _invalidateCache();
    await _save();
    return n;
  }

  /// 流水里的商户名（归一后）：备注首段；空备注返回空串
  static String merchantNameOf(LedgerEntry e) {
    final String note = e.note.trim();
    if (note.isEmpty) return '';
    final int idx = note.indexOf(' · ');
    final String name = (idx > 0 ? note.substring(0, idx) : note).trim();
    return LedgerBreakdown.normalizeMerchant(name);
  }

  List<LedgerEntry>? _activeEntriesCache;

  // ---------- 账本 ----------

  /// 全部账本（含已隐藏），按 order 升序
  List<LedgerBook> get books {
    final List<LedgerBook> list = List<LedgerBook>.from(_books);
    list.sort((LedgerBook a, LedgerBook b) => a.order.compareTo(b.order));
    return list;
  }

  /// 主页切换条里显示的账本（不含隐藏）
  List<LedgerBook> get visibleBooks => books.where((LedgerBook b) => !b.hidden).toList();

  LedgerBook? bookById(String id) {
    for (final LedgerBook b in _books) {
      if (b.id == id) return b;
    }
    return null;
  }

  String get activeBookId => _activeBookId;

  LedgerBook? get activeBook => bookById(_activeBookId);

  String bookNameOf(String id) => bookById(id)?.name ?? defaultBookName;

  /// 切到另一个账本：只改当前指针，不动任何数据
  Future<void> setActiveBook(String id) async {
    if (id == _activeBookId) return;
    if (bookById(id) == null) return;
    _activeBookId = id;
    _invalidateCache();
    await _save();
  }

  /// 新建账本：自带一份独立账户（现金 / 微信 / 支付宝 / 银行卡），预算与规则为空
  Future<LedgerBook> addBook(String name) async {
    final String trimmed = name.trim();
    final String bookName =
        trimmed.isEmpty ? (LanguageStore.instance.isEnglish ? 'Book ${_books.length + 1}' : '账本 ${_books.length + 1}') : trimmed;
    final String id = 'bk_${DateTime.now().microsecondsSinceEpoch}';
    final LedgerBook book = LedgerBook(
      id: id,
      name: bookName,
      order: _books.length,
      createdAt: DateTime.now().toIso8601String(),
    );
    _books.add(book);
    for (final LedgerAccount a in defaultAccounts()) {
      _accounts.add(LedgerAccount(id: '${a.id}_$id', name: a.name, iconKey: a.iconKey, bookId: id, order: a.order));
    }
    _activeBookId = id;
    _invalidateCache();
    await _save();
    return book;
  }

  Future<void> renameBook(String id, String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return;
    for (int i = 0; i < _books.length; i++) {
      if (_books[i].id == id) {
        _books[i] = _books[i].copyWith(name: trimmed);
        break;
      }
    }
    await _save();
  }

  /// 隐藏/显示账本；当前账本不能被隐藏（先把当前切走）
  Future<void> setBookHidden(String id, bool hidden) async {
    if (hidden && id == _activeBookId) return;
    for (int i = 0; i < _books.length; i++) {
      if (_books[i].id == id) {
        _books[i] = _books[i].copyWith(hidden: hidden);
        break;
      }
    }
    await _save();
  }

  /// 一个账本里到底有什么，删除前用来说清楚
  ({int entries, int accounts, int rules}) bookStats(String id) => (
    entries: _entries.where((LedgerEntry e) => e.bookId == id).length,
    accounts: _accounts.where((LedgerAccount a) => a.bookId == id).length,
    rules: _recurring.where((RecurringRule r) => r.bookId == id).length,
  );

  /// 彻底删除账本：流水 / 账户 / 预算 / 周期规则一起删，同时清掉分类里对它的引用。
  /// 当前账本不能删（先切走），也不能删到一本不剩。
  Future<bool> deleteBook(String id) async {
    if (id == _activeBookId) return false;
    if (_books.length <= 1) return false;
    if (bookById(id) == null) return false;
    _books.removeWhere((LedgerBook b) => b.id == id);
    _entries.removeWhere((LedgerEntry e) => e.bookId == id);
    _accounts.removeWhere((LedgerAccount a) => a.bookId == id);
    _recurring.removeWhere((RecurringRule r) => r.bookId == id);
    _budgets.remove(id);
    for (int i = 0; i < _categories.length; i++) {
      if (_categories[i].hideIn.contains(id)) {
        _categories[i] = _categories[i].copyWith(hideIn: _categories[i].hideIn.where((String s) => s != id).toList());
      }
    }
    _invalidateCache();
    await _save();
    return true;
  }

  // ---------- 数据 ----------

  /// 当前账本的流水，按时间倒序
  List<LedgerEntry> get entries {
    final List<LedgerEntry>? cached = _activeEntriesCache;
    if (cached != null) return cached;
    final List<LedgerEntry> list = _entries.where((LedgerEntry e) => e.bookId == _activeBookId).toList();
    _activeEntriesCache = list;
    return list;
  }

  /// 全部账本的流水（导出 CSV / 全部账本汇总用）
  List<LedgerEntry> get allEntries => _entries;

  int get totalEntryCount => _entries.length;

  /// 当前账本的账户
  List<LedgerAccount> get accounts {
    final List<LedgerAccount> list = _accounts.where((LedgerAccount a) => a.bookId == _activeBookId).toList();
    list.sort((LedgerAccount a, LedgerAccount b) => a.order.compareTo(b.order));
    return list;
  }

  /// 全部账本的账户
  List<LedgerAccount> get allAccounts => _accounts;

  /// 分类（全局共享一套）
  List<LedgerCategory> get categories => _categories;

  LedgerBudget get budget => budgetOf(_activeBookId);

  LedgerBudget budgetOf(String bookId) => _budgets[bookId] ?? LedgerBudget();

  /// 当前账本的周期规则
  List<RecurringRule> get recurring => _recurring.where((RecurringRule r) => r.bookId == _activeBookId).toList();

  /// 全部周期规则（补齐时要逐本处理）
  List<RecurringRule> get allRecurring => _recurring;

  bool get lockEnabled => _lockEnabled;

  String get lastAccountId => _lastAccountId;

  /// 统计页口径：'month' / 'year'
  String get statsMode => _statsMode;

  /// 统计页月视图区间跨度：1–24
  int get statsSpan => _statsSpan;

  /// 记住统计页的口径，下次进来沿用（不动账目数据）
  Future<void> setStatsView({String? mode, int? span}) async {
    bool changed = false;
    if (mode != null && mode != _statsMode && (mode == 'month' || mode == 'year')) {
      _statsMode = mode;
      changed = true;
    }
    if (span != null && span != _statsSpan) {
      _statsSpan = span.clamp(1, 24);
      changed = true;
    }
    if (changed) await _save();
  }

  // ---------- 固定支出 ----------

  /// 手动标成固定支出的商户（归一后的名字）
  Set<String> get fixedMarks => Set<String>.unmodifiable(_fixedMarks);

  /// 手动排除、不再当成固定支出的商户
  Set<String> get fixedHides => Set<String>.unmodifiable(_fixedHides);

  bool get fixedReminder => _fixedReminder;

  /// 每月提醒的日期（1–28，避免 29–31 在小月不存在）
  int get fixedReminderDay => _fixedReminderDay;

  /// 标 / 取消标某个商户为固定支出
  ///
  /// 取消时写进 `fixedHides`：自动识别出来的那个也别再冒出来，否则用户取消完它又自己回来。
  Future<void> setFixedMark(String name, bool fixed) async {
    final String key = name.trim();
    if (key.isEmpty) return;
    if (fixed) {
      _fixedMarks.add(key);
      _fixedHides.remove(key);
    } else {
      _fixedMarks.remove(key);
      _fixedHides.add(key);
    }
    await _save();
  }

  /// 把被手动排除的商户恢复成「按自动识别判断」
  Future<void> clearFixedHide(String name) async {
    _fixedHides.remove(name.trim());
    await _save();
  }

  Future<void> setFixedReminder({bool? enabled, int? day}) async {
    if (enabled != null) _fixedReminder = enabled;
    if (day != null) _fixedReminderDay = day.clamp(1, 28);
    await _save();
  }

  /// 至少连续几个月（2–6）
  int get fixedMinMonths => _fixedMinMonths;

  /// 金额波动上限，单位 %
  int get fixedDeviationPct => _fixedDeviationPct;

  /// 平均每月笔数上限，单位「十分之一笔」（25 = 2.5 笔）
  int get fixedPerMonthTenth => _fixedPerMonthTenth;

  /// 最近一次出现距今最多几个月
  int get fixedMaxStaleMonths => _fixedMaxStaleMonths;

  /// 回看最近多少个月
  int get fixedLookbackMonths => _fixedLookbackMonths;

  /// 改识别条件；传 null 的项保持不动
  Future<void> setFixedRules({
    int? minMonths,
    int? deviationPct,
    int? perMonthTenth,
    int? maxStaleMonths,
    int? lookbackMonths,
  }) async {
    if (minMonths != null) _fixedMinMonths = minMonths.clamp(2, 6);
    if (deviationPct != null) _fixedDeviationPct = deviationPct.clamp(5, 200);
    if (perMonthTenth != null) _fixedPerMonthTenth = perMonthTenth.clamp(5, 50);
    if (maxStaleMonths != null) _fixedMaxStaleMonths = maxStaleMonths.clamp(0, 6);
    if (lookbackMonths != null) _fixedLookbackMonths = lookbackMonths.clamp(3, 24);
    await _save();
  }

  /// 恢复默认识别条件
  Future<void> resetFixedRules() =>
      setFixedRules(minMonths: 3, deviationPct: 10, perMonthTenth: 25, maxStaleMonths: 2, lookbackMonths: 8);

  // ---------- 备份提醒 ----------

  DateTime? get lastBackupAt => _lastBackupAt;

  /// 距上次备份过了几天；从没备份过返回 null
  int? get daysSinceBackup {
    final DateTime? at = _lastBackupAt;
    if (at == null) return null;
    return DateTime.now().difference(at).inDays;
  }

  /// 该不该提示备份：有流水，且从没备份过 / 距上次 ≥ [backupDueDays] 天
  bool get backupDue {
    if (entries.isEmpty) return false;
    final int? days = daysSinceBackup;
    return days == null || days >= backupDueDays;
  }

  /// 备份提醒的间隔（天）
  static const int backupDueDays = 30;

  /// 记下「刚刚导出过备份」
  Future<void> markBackedUp({DateTime? at}) async {
    _lastBackupAt = at ?? DateTime.now();
    await _save();
  }

  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      _applyEmpty();
    } else {
      try {
        final Map<String, dynamic> j = jsonDecode(raw) as Map<String, dynamic>;
        if (raw != prefs.getString(rawBackupKey)) {
          // 留一份原始串，方便出问题时排查（失败不影响主流程）
          await prefs.setString(rawBackupKey, raw);
        }
        _applyJson(j);
      } catch (e) {
        // 坏数据不清空：保留原始串以便用户导出排查，内存里退回默认分类
        debugPrint('ledger load failed: $e');
        _applyEmpty();
      }
    }
    _normalize();
    _sortEntries();
    _invalidateCache();
    _loaded = true;
    notifyListeners();
  }

  void _applyEmpty() {
    _books = <LedgerBook>[
      LedgerBook(id: defaultBookId, name: defaultBookName, order: 0, createdAt: DateTime.now().toIso8601String()),
    ];
    _activeBookId = defaultBookId;
    _entries = <LedgerEntry>[];
    _categories = defaultCategories();
    _accounts = defaultAccounts();
    _budgets = <String, LedgerBudget>{defaultBookId: LedgerBudget()};
    _recurring = <RecurringRule>[];
    _lockEnabled = false;
    _lastAccountId = '';
    _statsMode = 'month';
    _statsSpan = 1;
    _fixedMarks = <String>{};
    _fixedHides = <String>{};
    _fixedReminder = false;
    _fixedReminderDay = 1;
    _fixedMinMonths = 3;
    _fixedDeviationPct = 10;
    _fixedPerMonthTenth = 25;
    _fixedMaxStaleMonths = 2;
    _fixedLookbackMonths = 8;
    _lastBackupAt = null;
    _categoryRules = <String, String>{};
  }

  /// 读 JSON：兼容 v1（无 books / 无 bookId）与 v2
  void _applyJson(Map<String, dynamic> j) {
    final List<LedgerBook> books = _listOf(j['books']).map((Map<String, dynamic> m) => LedgerBook.fromJson(m)).toList();
    _entries = _listOf(j['entries']).map((Map<String, dynamic> m) => LedgerEntry.fromJson(m)).toList();
    _categories = _listOf(j['cats']).map((Map<String, dynamic> m) => LedgerCategory.fromJson(m)).toList();
    _accounts = _listOf(j['accs']).map((Map<String, dynamic> m) => LedgerAccount.fromJson(m)).toList();
    _recurring = _listOf(j['rules']).map((Map<String, dynamic> m) => RecurringRule.fromJson(m)).toList();
    _lockEnabled = (j['lock'] ?? false) as bool;
    _lastAccountId = (j['lastAcc'] ?? '') as String;
    final String mode = (j['statsMode'] ?? 'month') as String;
    _statsMode = mode == 'year' ? 'year' : 'month';
    final int span = (j['statsSpan'] as num?)?.toInt() ?? 1;
    _statsSpan = span.clamp(1, 24);
    _readFixedPrefs(j);
    _readCategoryRules(j);

    final bool hasBooks = books.isNotEmpty;
    if (hasBooks) {
      _books = books;
    } else {
      // v1：旧数据整体归入默认账本
      _books = <LedgerBook>[
        LedgerBook(id: defaultBookId, name: defaultBookName, order: 0, createdAt: DateTime.now().toIso8601String()),
      ];
    }

    final Map<String, LedgerBudget> budgets = <String, LedgerBudget>{};
    final Map<String, dynamic> budgetMap =
        (j['budgets'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    for (final MapEntry<String, dynamic> e in budgetMap.entries) {
      final Map<String, dynamic> m =
          (e.value as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
      budgets[e.key] = LedgerBudget.fromJson(m);
    }
    // v1 的平铺 budget 字段
    final Map<String, dynamic> flatBudget =
        (j['budget'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    if (budgets.isEmpty && flatBudget.isNotEmpty) {
      budgets[defaultBookId] = LedgerBudget.fromJson(flatBudget);
    }
    _budgets = budgets;

    final String active = (j['activeBook'] ?? '') as String;
    _activeBookId = active.isEmpty ? _books.first.id : active;
  }

  /// 修整：账本缺失、账本 id 指向不存在的账本、账户缺失、预算缺失
  void _normalize() {
    if (_books.isEmpty) {
      _books = <LedgerBook>[
        LedgerBook(id: defaultBookId, name: defaultBookName, order: 0, createdAt: DateTime.now().toIso8601String()),
      ];
    }
    // 保证每个账本在 _books 里都有对应项
    for (int i = 0; i < _books.length; i++) {
      _books[i] = _books[i].copyWith(order: _books[i].order == 0 ? i : _books[i].order);
    }
    if (bookById(_activeBookId) == null) {
      _activeBookId = _books.first.id;
    }
    // 隐藏的账本不能是当前账本
    final LedgerBook? active = bookById(_activeBookId);
    if (active != null && active.hidden) {
      final List<LedgerBook> vis = _books.where((LedgerBook b) => !b.hidden).toList();
      _activeBookId = vis.isEmpty ? _books.first.id : vis.first.id;
    }

    if (_accounts.isEmpty) _accounts = defaultAccounts();
    if (_categories.isEmpty) _categories = defaultCategories();

    for (int i = 0; i < _entries.length; i++) {
      if (bookById(_entries[i].bookId) == null) {
        _entries[i] = _entries[i].copyWith(bookId: _books.first.id);
      }
    }
    for (int i = 0; i < _accounts.length; i++) {
      if (bookById(_accounts[i].bookId) == null) {
        _accounts[i] = _accounts[i].copyWith(bookId: _books.first.id);
      }
    }
    for (int i = 0; i < _recurring.length; i++) {
      if (bookById(_recurring[i].bookId) == null) {
        _recurring[i] = _recurring[i].copyWith(bookId: _books.first.id);
      }
    }
    for (final LedgerBook b in _books) {
      _budgets.putIfAbsent(b.id, () => LedgerBudget());
    }
  }

  List<Map<String, dynamic>> _listOf(Object? v) => ((v as List<dynamic>?) ?? const <dynamic>[])
      .map((dynamic e) => (e as Map<dynamic, dynamic>).cast<String, dynamic>())
      .toList();

  /// 固定支出与备份时间（v2 起才有；旧数据缺这些键就退回默认）
  void _readFixedPrefs(Map<String, dynamic> j) {
    _fixedMarks = ((j['fixedMark'] as List<dynamic>?) ?? const <dynamic>[])
        .map((dynamic e) => '$e'.trim())
        .where((String s) => s.isNotEmpty)
        .toSet();
    _fixedHides = ((j['fixedHide'] as List<dynamic>?) ?? const <dynamic>[])
        .map((dynamic e) => '$e'.trim())
        .where((String s) => s.isNotEmpty)
        .toSet();
    _fixedReminder = (j['fixedRemind'] ?? false) as bool;
    _fixedReminderDay = ((j['fixedRemindDay'] as num?)?.toInt() ?? 1).clamp(1, 28);
    _fixedMinMonths = ((j['fixedMinMonths'] as num?)?.toInt() ?? 3).clamp(2, 6);
    _fixedDeviationPct = ((j['fixedDeviationPct'] as num?)?.toInt() ?? 10).clamp(5, 200);
    _fixedPerMonthTenth = ((j['fixedPerMonthTenth'] as num?)?.toInt() ?? 25).clamp(5, 50);
    _fixedMaxStaleMonths = ((j['fixedMaxStaleMonths'] as num?)?.toInt() ?? 2).clamp(0, 6);
    _fixedLookbackMonths = ((j['fixedLookbackMonths'] as num?)?.toInt() ?? 8).clamp(3, 24);
    final String at = (j['lastBackup'] ?? '') as String;
    _lastBackupAt = at.isEmpty ? null : DateTime.tryParse(at);
  }

  void _invalidateCache() => _activeEntriesCache = null;

  /// 读分类规则记忆：`{商户名: 分类 id}`，键值任一为空就丢掉
  void _readCategoryRules(Map<String, dynamic> j) {
    _categoryRules = <String, String>{};
    final Map<String, dynamic> m =
        (j['categoryRules'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    for (final MapEntry<String, dynamic> e in m.entries) {
      final String k = e.key.trim();
      final String v = '${e.value}'.trim();
      if (k.isEmpty || v.isEmpty) continue;
      _categoryRules[k] = v;
    }
  }

  void _sortEntries() {
    _entries.sort((LedgerEntry a, LedgerEntry b) => b.time.compareTo(a.time));
  }

  Future<void> _save() async {
    if (!_loaded) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> j = <String, dynamic>{
      'books': _books.map((LedgerBook b) => b.toJson()).toList(),
      'activeBook': _activeBookId,
      'entries': _entries.map((LedgerEntry e) => e.toJson()).toList(),
      'cats': _categories.map((LedgerCategory c) => c.toJson()).toList(),
      'accs': _accounts.map((LedgerAccount a) => a.toJson()).toList(),
      'budgets': <String, dynamic>{for (final LedgerBook b in _books) b.id: budgetOf(b.id).toJson()},
      'rules': _recurring.map((RecurringRule r) => r.toJson()).toList(),
      'lock': _lockEnabled,
      'lastAcc': _lastAccountId,
      'statsMode': _statsMode,
      'statsSpan': _statsSpan,
      'fixedMark': _fixedMarks.toList(),
      'fixedHide': _fixedHides.toList(),
      'fixedRemind': _fixedReminder,
      'fixedRemindDay': _fixedReminderDay,
      'fixedMinMonths': _fixedMinMonths,
      'fixedDeviationPct': _fixedDeviationPct,
      'fixedPerMonthTenth': _fixedPerMonthTenth,
      'fixedMaxStaleMonths': _fixedMaxStaleMonths,
      'fixedLookbackMonths': _fixedLookbackMonths,
      'categoryRules': _categoryRules,
      'lastBackup': _lastBackupAt?.toIso8601String() ?? '',
      'v': 2,
    };
    await prefs.setString(storageKey, jsonEncode(j));
    notifyListeners();
  }

  // ---------- 查询 ----------

  LedgerCategory? categoryById(String id) {
    for (final LedgerCategory c in _categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  LedgerAccount? accountById(String id) {
    for (final LedgerAccount a in _accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// 分类在某账本里是否可用（全局隐藏 + 该账本自己标记不用）
  bool categoryVisibleIn(String bookId, LedgerCategory c) {
    if (c.hidden) return false;
    return !c.hideIn.contains(bookId);
  }

  List<LedgerCategory> categoriesOf(EntryType type, {bool includeHidden = false, String? bookId}) {
    final String bid = bookId ?? _activeBookId;
    final List<LedgerCategory> list = _categories.where((LedgerCategory c) {
      if (c.type != type) return false;
      if (!includeHidden) return categoryVisibleIn(bid, c);
      return !c.hidden;
    }).toList();
    list.sort((LedgerCategory a, LedgerCategory b) => a.order.compareTo(b.order));
    return list;
  }

  List<LedgerAccount> get sortedAccounts => accounts;

  /// 账户余额 = 期初 + 收入 - 支出 + 转入 - 转出（只看该账户所属账本的流水）
  int balanceOf(String accountId) {
    int balance = accountById(accountId)?.initialCents ?? 0;
    final List<LedgerEntry> scope = _entries
        .where((LedgerEntry e) => e.bookId == (accountById(accountId)?.bookId ?? _activeBookId))
        .toList();
    for (final LedgerEntry e in scope) {
      if (e.type == EntryType.income && e.accountId == accountId) {
        balance += e.amountCents;
      } else if (e.type == EntryType.expense && e.accountId == accountId) {
        balance -= e.amountCents;
      } else if (e.type == EntryType.transfer) {
        if (e.accountId == accountId) balance -= e.amountCents;
        if (e.toAccountId == accountId) balance += e.amountCents;
      }
    }
    return balance;
  }

  /// 组合查询：时间区间 / 类型 / 分类 / 账户 / 关键词（备注、标签、分类名、账户名）
  ///
  /// 默认只看当前账本；[allBooks] 为 true 时跨账本查询（统计页「全部账本汇总」用）。
  List<LedgerEntry> query({
    DateTime? from,
    DateTime? to,
    EntryType? type,
    String categoryId = '',
    String accountId = '',
    String keyword = '',
    bool allBooks = false,
  }) {
    final String kw = keyword.trim().toLowerCase();
    return _entries.where((LedgerEntry e) {
      if (!allBooks && e.bookId != _activeBookId) return false;
      if (from != null && e.time.isBefore(from)) return false;
      if (to != null && !e.time.isBefore(to)) return false;
      if (type != null && e.type != type) return false;
      if (categoryId.isNotEmpty && e.categoryId != categoryId) return false;
      if (accountId.isNotEmpty && !(e.accountId == accountId || e.toAccountId == accountId)) return false;
      if (kw.isEmpty) return true;
      if (e.note.toLowerCase().contains(kw)) return true;
      for (final String t in e.tags) {
        if (t.toLowerCase().contains(kw)) return true;
      }
      final LedgerCategory? c = categoryById(e.categoryId);
      if (c != null && c.name.toLowerCase().contains(kw)) return true;
      final LedgerAccount? a = accountById(e.accountId);
      if (a != null && a.name.toLowerCase().contains(kw)) return true;
      final LedgerAccount? to2 = accountById(e.toAccountId);
      if (to2 != null && to2.name.toLowerCase().contains(kw)) return true;
      return false;
    }).toList();
  }

  /// 区间收支合计（转账不计入）；默认当前账本
  (int, int) totalsIn(DateTime from, DateTime to, {bool allBooks = false}) {
    int income = 0;
    int expense = 0;
    for (final LedgerEntry e in _entries) {
      if (!allBooks && e.bookId != _activeBookId) continue;
      if (e.time.isBefore(from) || !e.time.isBefore(to)) continue;
      if (e.type == EntryType.income) income += e.amountCents;
      if (e.type == EntryType.expense) expense += e.amountCents;
    }
    return (income, expense);
  }

  /// 某类收支按分类汇总（转账不计入）；默认当前账本
  Map<String, int> categoryTotals(EntryType type, DateTime from, DateTime to, {bool allBooks = false}) {
    final Map<String, int> out = <String, int>{};
    for (final LedgerEntry e in _entries) {
      if (!allBooks && e.bookId != _activeBookId) continue;
      if (e.time.isBefore(from) || !e.time.isBefore(to)) continue;
      if (e.type != type) continue;
      final String key = e.categoryId.isEmpty ? 'cat_unknown' : e.categoryId;
      out[key] = (out[key] ?? 0) + e.amountCents;
    }
    return out;
  }

  /// 近 N 个月（含本月）的收支合计
  List<LedgerMonthTotal> trend({int months = 6, DateTime? endMonth, bool allBooks = false}) {
    final DateTime end = endMonth ?? DateTime.now();
    final List<LedgerMonthTotal> out = <LedgerMonthTotal>[];
    for (int i = months - 1; i >= 0; i--) {
      final DateTime start = DateTime(end.year, end.month - i, 1);
      final DateTime stop = DateTime(start.year, start.month + 1, 1);
      final (int income, int expense) = totalsIn(start, stop, allBooks: allBooks);
      out.add(LedgerMonthTotal(year: start.year, month: start.month, incomeCents: income, expenseCents: expense));
    }
    return out;
  }

  // ---------- 流水 ----------

  Future<LedgerEntry> addEntry({
    required EntryType type,
    required int amountCents,
    required String accountId,
    String categoryId = '',
    String toAccountId = '',
    DateTime? time,
    String note = '',
    List<String> tags = const <String>[],
    String recurringId = '',
    String? bookId,
  }) async {
    final LedgerEntry entry = LedgerEntry(
      id: 'e${DateTime.now().microsecondsSinceEpoch}${(_seq++ % 1000)}',
      bookId: bookId ?? _activeBookId,
      type: type,
      amountCents: amountCents,
      categoryId: categoryId,
      accountId: accountId,
      toAccountId: toAccountId,
      time: time ?? DateTime.now(),
      note: note,
      tags: tags,
      recurringId: recurringId,
    );
    _entries.insert(0, entry);
    if (type != EntryType.transfer) _lastAccountId = accountId;
    _trim();
    _sortEntries();
    _invalidateCache();
    await _save();
    return entry;
  }

  Future<void> deleteEntries(Iterable<String> ids) async {
    final Set<String> set = ids.toSet();
    _entries.removeWhere((LedgerEntry e) => set.contains(e.id));
    _invalidateCache();
    await _save();
  }

  /// 批量写入：导入整年账单时不能一条一条 save（531 次落盘会很慢），这里只落一次
  Future<void> addEntries(Iterable<LedgerEntry> items) async {
    final List<LedgerEntry> list = items.where((LedgerEntry e) => e.id.isNotEmpty).toList();
    if (list.isEmpty) return;
    _entries.addAll(list);
    for (final LedgerEntry e in list) {
      if (e.type != EntryType.transfer) _lastAccountId = e.accountId;
    }
    _trim();
    _sortEntries();
    _invalidateCache();
    await _save();
  }

  /// 批量改分类 / 账户 / 日期；转账条目跳过分类与账户改写（语义上它没有分类）
  Future<void> batchUpdate(Iterable<String> ids, {String? categoryId, String? accountId, DateTime? time}) async {
    final Set<String> set = ids.toSet();
    for (int i = 0; i < _entries.length; i++) {
      final LedgerEntry e = _entries[i];
      if (!set.contains(e.id)) continue;
      final bool isTransfer = e.type == EntryType.transfer;
      _entries[i] = e.copyWith(
        categoryId: (categoryId != null && !isTransfer) ? categoryId : null,
        accountId: (accountId != null && !isTransfer) ? accountId : null,
        time: time,
      );
    }
    _sortEntries();
    _invalidateCache();
    await _save();
  }

  /// 每个账本各自保留最近 [maxEntries] 条
  void _trim() {
    if (_entries.length <= maxEntries) {
      final Map<String, int> counts = <String, int>{};
      for (final LedgerEntry e in _entries) {
        counts[e.bookId] = (counts[e.bookId] ?? 0) + 1;
      }
      if (counts.values.every((int c) => c <= maxEntries)) return;
    }
    _entries.sort((LedgerEntry a, LedgerEntry b) => b.time.compareTo(a.time));
    final Map<String, int> counts = <String, int>{};
    final List<LedgerEntry> kept = <LedgerEntry>[];
    for (final LedgerEntry e in _entries) {
      final int c = counts[e.bookId] ?? 0;
      if (c >= maxEntries) continue;
      counts[e.bookId] = c + 1;
      kept.add(e);
    }
    _entries = kept;
  }

  int _seq = 0;

  // ---------- 分类 ----------

  Future<LedgerCategory> addCategory({
    required String name,
    required EntryType type,
    required String iconKey,
    required int color,
  }) async {
    final int order = categoriesOf(type, includeHidden: true).length;
    final LedgerCategory c = LedgerCategory(
      id: 'cat_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      type: type,
      iconKey: iconKey,
      color: color,
      order: order,
    );
    _categories.add(c);
    await _save();
    return c;
  }

  Future<void> updateCategory(LedgerCategory c) async {
    for (int i = 0; i < _categories.length; i++) {
      if (_categories[i].id == c.id) {
        _categories[i] = c;
        break;
      }
    }
    await _save();
  }

  /// 删除分类：该分类下的流水改挂到同类「其他」，不静默丢账
  Future<void> deleteCategory(String id) async {
    final LedgerCategory? c = categoryById(id);
    if (c == null) return;
    final String fallback = c.type == EntryType.expense ? 'cat_other_ex' : 'cat_other_in';
    for (int i = 0; i < _entries.length; i++) {
      if (_entries[i].categoryId == id) {
        _entries[i] = _entries[i].copyWith(categoryId: fallback);
      }
    }
    _categories.removeWhere((LedgerCategory x) => x.id == id);
    for (final MapEntry<String, LedgerBudget> e in _budgets.entries.toList()) {
      if (e.value.byCategory.containsKey(id)) {
        final Map<String, int> map = Map<String, int>.from(e.value.byCategory)..remove(id);
        _budgets[e.key] = LedgerBudget(totalCents: e.value.totalCents, byCategory: map);
      }
    }
    _invalidateCache();
    await _save();
  }

  Future<void> reorderCategory(EntryType type, int oldIndex, int newIndex) async {
    final List<LedgerCategory> list = categoriesOf(type, includeHidden: true);
    if (oldIndex < 0 || oldIndex >= list.length) return;
    int target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target < 0) target = 0;
    if (target >= list.length) target = list.length - 1;
    final LedgerCategory moved = list.removeAt(oldIndex);
    list.insert(target, moved);
    for (int i = 0; i < list.length; i++) {
      final LedgerCategory c = list[i];
      for (int k = 0; k < _categories.length; k++) {
        if (_categories[k].id == c.id) _categories[k] = c.copyWith(order: i);
      }
    }
    await _save();
  }

  /// 按 id 顺序重排（界面拖完后直接落库，避免两套索引换算出错）
  Future<void> setCategoryOrder(List<String> ids) async {
    for (int i = 0; i < ids.length; i++) {
      for (int k = 0; k < _categories.length; k++) {
        if (_categories[k].id == ids[i]) _categories[k] = _categories[k].copyWith(order: i);
      }
    }
    await _save();
  }

  /// 标记「这个账本不用这个分类」（分类本身是共享的，其他账本不受影响）
  Future<void> setCategoryVisibleInBook(String categoryId, String bookId, bool visible) async {
    for (int i = 0; i < _categories.length; i++) {
      if (_categories[i].id != categoryId) continue;
      final List<String> hideIn = List<String>.from(_categories[i].hideIn);
      if (visible) {
        hideIn.remove(bookId);
      } else if (!hideIn.contains(bookId)) {
        hideIn.add(bookId);
      }
      _categories[i] = _categories[i].copyWith(hideIn: hideIn);
      await _save();
      return;
    }
  }

  // ---------- 账户 ----------

  Future<LedgerAccount> addAccount({required String name, required String iconKey, int initialCents = 0}) async {
    final LedgerAccount a = LedgerAccount(
      id: 'acc_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      iconKey: iconKey,
      initialCents: initialCents,
      order: accounts.length,
      bookId: _activeBookId,
    );
    _accounts.add(a);
    await _save();
    return a;
  }

  Future<void> updateAccount(LedgerAccount a) async {
    for (int i = 0; i < _accounts.length; i++) {
      if (_accounts[i].id == a.id) {
        // 外部构造的账户可能没带 bookId，别把归属写丢
        _accounts[i] = a.bookId.isEmpty ? a.copyWith(bookId: _accounts[i].bookId) : a;
        break;
      }
    }
    await _save();
  }

  /// 账户还有流水时不允许删除，返回 false 由界面提示
  Future<bool> deleteAccount(String id) async {
    final bool used = _entries.any((LedgerEntry e) => e.accountId == id || e.toAccountId == id);
    if (used) return false;
    if (accounts.length <= 1) return false;
    _accounts.removeWhere((LedgerAccount a) => a.id == id);
    await _save();
    return true;
  }

  // ---------- 预算（按账本） ----------

  Future<void> setBudgetTotal(int cents) async {
    final LedgerBudget b = budgetOf(_activeBookId);
    _budgets[_activeBookId] = b.copyWith(totalCents: cents < 0 ? 0 : cents);
    await _save();
  }

  Future<void> setCategoryBudget(String categoryId, int cents) async {
    final LedgerBudget b = budgetOf(_activeBookId);
    final Map<String, int> map = Map<String, int>.from(b.byCategory);
    if (cents <= 0) {
      map.remove(categoryId);
    } else {
      map[categoryId] = cents;
    }
    _budgets[_activeBookId] = LedgerBudget(totalCents: b.totalCents, byCategory: map);
    await _save();
  }

  /// 指定账本的分类预算（账本管理里查看用）
  Map<String, int> categoryBudgetOf(String bookId) => budgetOf(bookId).byCategory;

  // ---------- 周期记账（按账本） ----------

  Future<void> addRule(RecurringRule rule) async {
    final RecurringRule r = rule.bookId.isEmpty ? rule.copyWith(bookId: _activeBookId) : rule;
    _recurring.add(r);
    await _save();
  }

  Future<void> updateRule(RecurringRule rule) async {
    for (int i = 0; i < _recurring.length; i++) {
      if (_recurring[i].id == rule.id) {
        _recurring[i] = rule;
        break;
      }
    }
    await _save();
  }

  Future<void> deleteRule(String id) async {
    _recurring.removeWhere((RecurringRule r) => r.id == id);
    await _save();
  }

  /// 把到期的周期账单补齐（打开 App / 进记账页时调用），返回新增条数
  ///
  /// 只在本地按日历推算，不排后台任务：错过几天再打开也会一次补齐，
  /// 同一天重复调用不会重复生成（调完把规则的 lastDate 推进到最后一天）。
  /// 规则各自归自己的账本，生成的流水不回填到当前账本。
  Future<int> materializeRecurring({DateTime? now}) async {
    if (!_loaded) return 0;
    final DateTime today = now ?? DateTime.now();
    int created = 0;
    for (int i = 0; i < _recurring.length; i++) {
      final RecurringRule rule = _recurring[i];
      if (!rule.enabled) continue;
      final List<DateTime> due = dueDates(rule, today);
      if (due.isEmpty) continue;
      DateTime last = due.last;
      for (final DateTime date in due) {
        if (created >= 400) break;
        final LedgerEntry entry = LedgerEntry(
          id: 'e${DateTime.now().microsecondsSinceEpoch}${(_seq++ % 1000)}r',
          bookId: rule.bookId,
          type: rule.type,
          amountCents: rule.amountCents,
          categoryId: rule.categoryId,
          accountId: rule.accountId,
          toAccountId: rule.toAccountId,
          time: DateTime(date.year, date.month, date.day, rule.hour, rule.minute),
          note: rule.note,
          recurringId: rule.id,
        );
        _entries.insert(0, entry);
        created++;
        last = date;
      }
      _recurring[i] = rule.copyWith(lastDate: L.dateKey(last));
    }
    if (created > 0) {
      _trim();
      _sortEntries();
      _invalidateCache();
      await _save();
    }
    return created;
  }

  /// 算出「从上次生成日之后到今天」应该生成的日期（含当天）
  @visibleForTesting
  List<DateTime> dueDates(RecurringRule rule, DateTime today) {
    final DateTime start = DateTime(rule.startDate.year, rule.startDate.month, rule.startDate.day);
    final DateTime last = rule.lastDate.isEmpty
        ? start.subtract(const Duration(days: 1))
        : DateTime.parse(rule.lastDate);
    final DateTime todayDate = DateTime(today.year, today.month, today.day);
    final List<DateTime> out = <DateTime>[];
    if (!todayDate.isAfter(last)) return out;
    switch (rule.freq) {
      case RecurringFreq.daily:
        DateTime d = start;
        while (!d.isAfter(todayDate) && out.length < 400) {
          if (d.isAfter(last)) out.add(d);
          d = d.add(const Duration(days: 1));
        }
        break;
      case RecurringFreq.weekly:
        DateTime d = start;
        while (!d.isAfter(todayDate) && out.length < 400) {
          if (d.isAfter(last)) out.add(d);
          d = d.add(const Duration(days: 7));
        }
        break;
      case RecurringFreq.monthly:
        int k = 0;
        while (out.length < 400) {
          final int y = start.year;
          final int m = start.month + k;
          final int daysInMonth = DateTime(y, m + 1, 0).day;
          final int day = start.day > daysInMonth ? daysInMonth : start.day;
          final DateTime d = DateTime(y, m, day);
          if (d.isAfter(todayDate)) break;
          if (d.isAfter(last)) out.add(d);
          k++;
          if (k > 400) break;
        }
        break;
    }
    return out;
  }

  /// 设置账本锁
  Future<void> setLockEnabled(bool value) async {
    _lockEnabled = value;
    await _save();
  }

  /// 导出备份（全量 JSON，v2 带账本；仍带 kind 供恢复时校验）
  String backupJson() {
    return jsonEncode(<String, dynamic>{
      'app': '寻烬工具箱',
      'kind': 'ledger-backup',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'books': _books.map((LedgerBook b) => b.toJson()).toList(),
      'activeBook': _activeBookId,
      'entries': _entries.map((LedgerEntry e) => e.toJson()).toList(),
      'cats': _categories.map((LedgerCategory c) => c.toJson()).toList(),
      'accs': _accounts.map((LedgerAccount a) => a.toJson()).toList(),
      'budgets': <String, dynamic>{for (final LedgerBook b in _books) b.id: budgetOf(b.id).toJson()},
      'rules': _recurring.map((RecurringRule r) => r.toJson()).toList(),
      'statsMode': _statsMode,
      'statsSpan': _statsSpan,
      'fixedMark': _fixedMarks.toList(),
      'fixedHide': _fixedHides.toList(),
      'fixedRemind': _fixedReminder,
      'fixedRemindDay': _fixedReminderDay,
      'fixedMinMonths': _fixedMinMonths,
      'fixedDeviationPct': _fixedDeviationPct,
      'fixedPerMonthTenth': _fixedPerMonthTenth,
      'fixedMaxStaleMonths': _fixedMaxStaleMonths,
      'fixedLookbackMonths': _fixedLookbackMonths,
      'categoryRules': _categoryRules,
      'lastBackup': _lastBackupAt?.toIso8601String() ?? '',
    });
  }

  /// 导入备份：整体替换当前数据（导入前界面会二次确认）
  ///
  /// 兼容 v1（没有 books / bookId 的旧备份）：整体落到默认账本。
  Future<String> restoreFromJson(String raw) async {
    final Map<String, dynamic> j = jsonDecode(raw) as Map<String, dynamic>;
    if ((j['kind'] ?? '') != 'ledger-backup') {
      throw FormatException(LanguageStore.instance.isEnglish ? 'Not a ledger backup file' : '不是记账备份文件');
    }
    final int version = (j['version'] as num?)?.toInt() ?? 1;

    final List<LedgerBook> books = _listOf(j['books']).map((Map<String, dynamic> m) => LedgerBook.fromJson(m)).toList();
    final List<LedgerEntry> entries = _listOf(j['entries'])
        .map((Map<String, dynamic> m) => LedgerEntry.fromJson(m))
        .toList();
    final List<LedgerCategory> cats = _listOf(j['cats'])
        .map((Map<String, dynamic> m) => LedgerCategory.fromJson(m))
        .toList();
    final List<LedgerAccount> accs = _listOf(j['accs'])
        .map((Map<String, dynamic> m) => LedgerAccount.fromJson(m))
        .toList();
    final List<RecurringRule> rules = _listOf(j['rules'])
        .map((Map<String, dynamic> m) => RecurringRule.fromJson(m))
        .toList();

    if (books.isEmpty || version < 2) {
      _books = <LedgerBook>[
        LedgerBook(id: defaultBookId, name: defaultBookName, order: 0, createdAt: DateTime.now().toIso8601String()),
      ];
    } else {
      _books = books;
    }

    final Map<String, LedgerBudget> budgets = <String, LedgerBudget>{};
    final Map<String, dynamic> budgetMap =
        (j['budgets'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    for (final MapEntry<String, dynamic> e in budgetMap.entries) {
      final Map<String, dynamic> m =
          (e.value as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
      budgets[e.key] = LedgerBudget.fromJson(m);
    }
    final Map<String, dynamic> flatBudget =
        (j['budget'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    if (budgets.isEmpty && flatBudget.isNotEmpty) {
      budgets[_books.first.id] = LedgerBudget.fromJson(flatBudget);
    }
    _budgets = budgets;

    // 旧备份的条目没有 bookId，统一落到第一个（默认）账本
    final String fallbackBook = _books.first.id;
    _entries = entries.map((LedgerEntry e) => e.bookId.isEmpty ? e.copyWith(bookId: fallbackBook) : e).toList();
    _accounts = accs.map((LedgerAccount a) => a.bookId.isEmpty ? a.copyWith(bookId: fallbackBook) : a).toList();
    _recurring = rules.map((RecurringRule r) => r.bookId.isEmpty ? r.copyWith(bookId: fallbackBook) : r).toList();

    _categories = cats.isEmpty ? defaultCategories() : cats;
    final String active = (j['activeBook'] ?? '') as String;
    _activeBookId = active.isEmpty ? fallbackBook : active;
    // 备份里带视图偏好（v2 起写入）；旧备份没有这两项就回到默认单月
    if (j['statsMode'] != null || j['statsSpan'] != null) {
      _statsMode = (j['statsMode'] ?? 'month') == 'year' ? 'year' : 'month';
      _statsSpan = ((j['statsSpan'] as num?)?.toInt() ?? 1).clamp(1, 24);
    }
    // 固定支出标记与备份时间也跟着备份走，换机恢复后不用重新标一遍
    _readFixedPrefs(j);
    // 分类规则记忆一起跟着备份走（旧备份没有这个键，读出来就是空表）
    _readCategoryRules(j);

    _normalize();
    _trim();
    _sortEntries();
    _invalidateCache();
    await _save();
    return LanguageStore.instance.isEnglish
        ? 'Restored ${_entries.length} entries, ${_categories.length} categories and ${_books.length} books'
        : '已恢复 ${_entries.length} 笔流水、${_categories.length} 个分类、${_books.length} 个账本';
  }

  /// 清空流水：只清当前账本，保留分类、账户、预算与规则
  Future<void> clearEntries() async {
    _entries.removeWhere((LedgerEntry e) => e.bookId == _activeBookId);
    _invalidateCache();
    await _save();
  }

  /// 当前账本流水笔数（设置页文案用）
  int get activeEntryCount => entries.length;
}
