import 'dart:async';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../i18n/tr.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../util/app_clock.dart';
import '../data/ledger_breakdown.dart';
import '../data/ledger_export.dart';
import '../data/ledger_icons.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import '../widgets/ledger_widgets.dart';
import 'ledger_edit_page.dart';
import 'ledger_settings_page.dart';
import 'ledger_stats_page.dart';

enum _Range { month, threeMonths, year, span, all }

/// 记账主页：本月概览 + 账户余额 + 时间轴流水
///
/// 列表按日分组、每天底部给当日收支小计；长按任意一条进多选，可批量删/改分类/改日期/改账户。
/// 从统计页下钻过来时会带上 `initialFrom` / `initialTo`（区间是 [from, to) 左闭右开），
/// 同时带上分类 / 商户 / 类型条件，列表直接落到那个窗口，标题显示区间本身。
class LedgerPage extends StatefulWidget {
  const LedgerPage({
    super.key,
    this.initialFrom,
    this.initialTo,
    this.initialType,
    this.initialCategoryId = '',
    this.initialMerchant = '',
    this.initialEntryId = '',
    this.focusEntryId = '',
  });

  final DateTime? initialFrom;
  final DateTime? initialTo;
  final EntryType? initialType;
  final String initialCategoryId;
  final String initialMerchant;

  /// 全局搜索直达：进页面后直接展开这一笔的详情
  final String initialEntryId;

  /// 记录页时间线进来时要定位的那一笔：滚到屏幕中间并亮一下，
  /// 不弹详情面板（用户点是「看这条记在哪」，不是「看它内容」）
  final String focusEntryId;

  @override
  State<LedgerPage> createState() => LedgerPageState();
}

class LedgerPageState extends State<LedgerPage> {
  final LedgerStore _store = LedgerStore.instance;

  DateTime _month = DateTime(appNow().year, appNow().month, 1);
  _Range _range = _Range.month;
  EntryType? _type;
  String _categoryId = '';
  String _accountId = '';
  String _keyword = '';
  String _merchant = '';

  /// 自定义区间（左闭右开），只在 _Range.span 下生效
  DateTime? _spanFrom;
  DateTime? _spanTo;

  bool _selecting = false;
  final Set<String> _selected = <String>{};

  bool _inited = false;

  /// 定位目标用的滚动控制器与锚点（记录页时间线进来时用）
  final ScrollController _scroll = ScrollController();
  final GlobalKey _focusKey = GlobalKey();
  String? _highlightId;
  bool _focusStarted = false;

  /// 本次进页面把「该备份了」的提示关掉了（下次进来还会再提，直到真的备份一次）
  bool _backupHintHidden = false;

  @override
  void initState() {
    super.initState();
    final DateTime? f = widget.initialFrom;
    final DateTime? t = widget.initialTo;
    if (f != null && t != null && t.isAfter(f)) {
      _range = _Range.span;
      _spanFrom = DateTime(f.year, f.month, 1);
      _spanTo = t;
      _month = DateTime(
        t.subtract(const Duration(milliseconds: 1)).year,
        t.subtract(const Duration(milliseconds: 1)).month,
        1,
      );
      _type = widget.initialType;
      _categoryId = widget.initialCategoryId;
      _merchant = widget.initialMerchant;
    }
    // 搜索直达的那一笔可能不在本月，先把范围放到全部，避免详情压在空列表上
    if (widget.initialEntryId.isNotEmpty) {
      _range = _Range.all;
    }
    // 时间线点进来要定位的那一笔同理：它多半不在本月
    if (widget.focusEntryId.isNotEmpty) {
      _range = _Range.all;
    }
    // 设置页改分类、清空流水、预算与周期规则都会落到同一个 Store 上，主页需要跟着刷新
    _store.addListener(_onStoreChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    if (!_store.loaded) await _store.load();
    await _store.materializeRecurring();
    if (!mounted) return;
    setState(() => _inited = true);
    if (widget.initialEntryId.isNotEmpty) {
      final LedgerEntry? entry = _store.allEntries.where((LedgerEntry e) => e.id == widget.initialEntryId).firstOrNull;
      if (entry != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showEntry(entry);
        });
      }
    }
    if (widget.focusEntryId.isNotEmpty) {
      _startFocus();
    }
  }

  // ---------- 定位到某一条 ----------

  void _startFocus() {
    if (_focusStarted || widget.focusEntryId.isEmpty || !mounted) return;
    _focusStarted = true;
    unawaited(_focusOn(widget.focusEntryId));
  }

  /// 目标行滚到视口中间再亮 1.5 秒。
  ///
  /// 流水按日分组、外层是懒加载 ListView，目标在屏幕外时那一行还没构建，
  /// 先整屏步进推到它进了构建范围，再用 ensureVisible 精确对到中间。
  Future<void> _focusOn(String id) async {
    for (int i = 0; i < 16; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final BuildContext? target = _focusKey.currentContext;
      if (target != null) {
        if (!target.mounted) return;
        await Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
        if (!mounted) return;
        setState(() => _highlightId = id);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        if (!mounted) return;
        setState(() => _highlightId = null);
        return;
      }
      if (!_scroll.hasClients) return;
      final double max = _scroll.position.maxScrollExtent;
      final double next = (_scroll.offset + _scroll.position.viewportDimension * 0.75).clamp(0.0, max);
      if (next <= _scroll.offset + 1) return;
      _scroll.jumpTo(next);
    }
  }

  void _toast(String text) {
    AppToast.show(context, SnackBar(content: Text(text), duration: const Duration(milliseconds: 1600)));
  }

  (DateTime?, DateTime?) get _bounds {
    switch (_range) {
      case _Range.month:
        return (L.monthStart(_month), L.monthEnd(_month).add(const Duration(milliseconds: 1)));
      case _Range.threeMonths:
        return (DateTime(_month.year, _month.month - 2, 1), L.monthEnd(_month).add(const Duration(milliseconds: 1)));
      case _Range.year:
        return (DateTime(_month.year, 1, 1), DateTime(_month.year + 1, 1, 1));
      case _Range.span:
        return (_spanFrom, _spanTo);
      case _Range.all:
        return (null, null);
    }
  }

  List<LedgerEntry> get _visible {
    final (DateTime? from, DateTime? to) = _bounds;
    return _store
        .query(from: from, to: to, type: _type, categoryId: _categoryId, accountId: _accountId, keyword: _keyword)
        .where((LedgerEntry e) => _merchant.isEmpty || LedgerBreakdown.merchantMatches(e, _merchant))
        .toList();
  }

  String get _rangeLabel {
    final bool en = LanguageStore.instance.isEnglish;
    switch (_range) {
      case _Range.month:
        return L.monthLabel(_month);
      case _Range.threeMonths:
        return en ? 'Last 3 months' : '近 3 个月';
      case _Range.year:
        return en ? '${_month.year}' : '${_month.year} 年';
      case _Range.span:
        return _spanLabelOf(_spanFrom, _spanTo);
      case _Range.all:
        return en ? 'All entries' : '全部账单';
    }
  }

  bool get _filterActive =>
      _range != _Range.month ||
      _type != null ||
      _categoryId.isNotEmpty ||
      _accountId.isNotEmpty ||
      _keyword.isNotEmpty ||
      _merchant.isNotEmpty;

  /// 区间文案：单月直接写月份，同年写「3 月 – 9 月」，跨年带两个年份
  String _spanLabelOf(DateTime? f, DateTime? t) {
    final bool en = LanguageStore.instance.isEnglish;
    if (f == null || t == null) return en ? 'Custom range' : '自定义区间';
    final DateTime last = t.subtract(const Duration(milliseconds: 1));
    if (f.year == last.year && f.month == last.month) return L.monthLabel(f);
    if (f.year == last.year) {
      return en
          ? '${L.monthShort(f)} – ${L.monthShort(last)}'
          : '${f.year} 年 ${f.month} 月 – ${last.month} 月';
    }
    return en
        ? '${L.monthShort(f)} ${f.year} – ${L.monthShort(last)} ${last.year}'
        : '${f.year} 年 ${f.month} 月 – ${last.year} 年 ${last.month} 月';
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<LedgerEntry> entries = _visible;

    return Scaffold(
      backgroundColor: palette.surface,
      appBar: _selecting ? _buildSelectAppBar(palette) : _buildNormalAppBar(palette),
      body: !_inited
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildBookStrip(palette),
                if (!_backupHintHidden && _store.backupDue) _buildBackupHint(palette),
                _buildOverview(palette, entries),
                _buildAccounts(palette),
                _buildQuickRow(palette),
                _buildFilterBar(palette),
                Expanded(child: entries.isEmpty ? _buildEmpty(palette) : _buildTimeline(palette, entries)),
              ],
            ),
    );
  }

  /// 「该备份了」的提示条：超过 30 天没导出过就出现，可以直接在这里导一份
  Widget _buildBackupHint(AppPalette palette) {
    final int? days = _store.daysSinceBackup;
    final bool en = LanguageStore.instance.isEnglish;
    final String when = days == null
        ? (en ? 'No backup yet' : '还没导出过备份')
        : (days == 0
            ? (en ? 'Backed up today, but entries changed' : '今天备份过，但账目又有变化')
            : (en ? 'Last backup $days days ago' : '上次备份是 $days 天前'));
    return Container(
      key: const ValueKey<String>('ledger_backup_hint'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: palette.brandBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.backup_outlined, size: 16, color: palette.brandBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              en
                  ? '$when · Entries live on this device only. Export a JSON backup.'
                  : '$when · 账目只存在本机，建议导一份 JSON 备份',
              style: TextStyle(fontSize: 11.5, color: palette.textSecondary, height: 1.35),
            ),
          ),
          TextButton(
            key: const ValueKey<String>('ledger_backup_now'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _backupNow,
            child: Text(tr(context, '备份'), style: TextStyle(fontSize: 12, color: palette.brandBlue)),
          ),
          IconButton(
            key: const ValueKey<String>('ledger_backup_later'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: Icon(Icons.close_rounded, size: 15, color: palette.textTertiary),
            onPressed: () => setState(() => _backupHintHidden = true),
          ),
        ],
      ),
    );
  }

  Future<void> _backupNow() async {
    final String? path = await LedgerExport.shareBackup(_store.backupJson());
    if (!mounted) return;
    if (path == null) {
      _toast(tr(context, '备份失败，看看系统分享面板是否被拦'));
      return;
    }
    await _store.markBackedUp();
    if (!mounted) return;
    _toast(tr(context, '备份文件已生成，选个应用保存或发送'));
  }

  PreferredSizeWidget _buildNormalAppBar(AppPalette palette) {
    return AppBar(
      backgroundColor: palette.surface,
      elevation: 0,
      titleSpacing: 4,
      title: Row(
        children: [
          IconButton(
            key: const ValueKey<String>('ledger_prev_month'),
            icon: const Icon(Icons.chevron_left_rounded, size: 22),
            onPressed: () => setState(() => _shift(-1)),
          ),
          GestureDetector(
            onTap: _range == _Range.month ? _pickMonth : (_range == _Range.span ? _pickSpan : null),
            child: Text(
              _rangeLabel,
              key: const ValueKey<String>('ledger_range_title'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
          ),
          IconButton(
            key: const ValueKey<String>('ledger_next_month'),
            icon: const Icon(Icons.chevron_right_rounded, size: 22),
            onPressed: () => setState(() => _shift(1)),
          ),
        ],
      ),
      actions: [
        IconButton(
          key: const ValueKey<String>('ledger_stats'),
          tooltip: tr(context, '统计'),
          icon: const Icon(Icons.pie_chart_outline_rounded, size: 21),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LedgerStatsPage(
                initialMonth: _month,
                initialFrom: _range == _Range.span ? _spanFrom : null,
                initialTo: _range == _Range.span ? _spanTo : null,
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey<String>('ledger_settings'),
          tooltip: tr(context, '设置'),
          icon: const Icon(Icons.tune_rounded, size: 21),
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LedgerSettingsPage())),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  PreferredSizeWidget _buildSelectAppBar(AppPalette palette) {
    return AppBar(
      backgroundColor: palette.surface,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        onPressed: () => setState(() {
          _selecting = false;
          _selected.clear();
        }),
      ),
      title: Text(
        LanguageStore.instance.isEnglish
            ? '${_selected.length} selected'
            : '已选 ${_selected.length} 项',
        style: TextStyle(fontSize: 16, color: palette.textPrimary),
      ),
      actions: [
        IconButton(
          key: const ValueKey<String>('ledger_batch_cat'),
          tooltip: tr(context, '改分类'),
          icon: const Icon(Icons.category_outlined, size: 20),
          onPressed: _selected.isEmpty ? null : _batchCategory,
        ),
        IconButton(
          key: const ValueKey<String>('ledger_batch_date'),
          tooltip: tr(context, '改日期'),
          icon: const Icon(Icons.event_outlined, size: 20),
          onPressed: _selected.isEmpty ? null : _batchDate,
        ),
        IconButton(
          key: const ValueKey<String>('ledger_batch_acc'),
          tooltip: tr(context, '改账户'),
          icon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
          onPressed: _selected.isEmpty ? null : _batchAccount,
        ),
        IconButton(
          key: const ValueKey<String>('ledger_batch_delete'),
          tooltip: tr(context, '删除'),
          icon: Icon(Icons.delete_outline_rounded, size: 20, color: palette.danger),
          onPressed: _selected.isEmpty ? null : _batchDelete,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  // ---------- 账本切换 ----------

  Widget _buildBookStrip(AppPalette palette) {
    final List<LedgerBook> books = _store.visibleBooks;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        children: [
          for (final LedgerBook b in books)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                key: ValueKey<String>('ledger_book_${b.id}'),
                onTap: () => _switchBook(b.id),
                onLongPress: () => _renameBook(b),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: b.id == _store.activeBookId
                        ? palette.brandBlue.withValues(alpha: 0.14)
                        : palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: b.id == _store.activeBookId ? palette.brandBlue : Colors.transparent),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 14,
                        color: b.id == _store.activeBookId ? palette.brandBlue : palette.textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tr(context, b.name),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: b.id == _store.activeBookId ? FontWeight.w700 : FontWeight.w500,
                          color: b.id == _store.activeBookId ? palette.brandBlue : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          GestureDetector(
            key: const ValueKey<String>('ledger_book_add'),
            onTap: _newBook,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: palette.cardStroke),
              ),
              child: Row(
                children: [
                  Icon(Icons.add_rounded, size: 14, color: palette.textTertiary),
                  const SizedBox(width: 3),
                  Text(tr(context, '新建'), style: TextStyle(fontSize: 12.5, color: palette.textTertiary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _switchBook(String id) async {
    if (id == _store.activeBookId) return;
    await _store.setActiveBook(id);
    if (!mounted) return;
    setState(() {
      // 分类/账户筛选跟着账本走，切本后旧条件可能指向本账本没有的账户
      _categoryId = '';
      _accountId = '';
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _newBook() async {
    final TextEditingController c = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '新建账本')),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: tr(ctx, '如「店里」「装修」「旅行」')),
          onSubmitted: (String s) => Navigator.of(ctx).pop(s),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr(ctx, '取消'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '新建'))),
        ],
      ),
    );
    if (name == null || !mounted) return;
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final LedgerBook book = await _store.addBook(trimmed);
    if (!mounted) return;
    setState(() {
      _categoryId = '';
      _accountId = '';
      _selecting = false;
      _selected.clear();
    });
    _toast(LanguageStore.instance.isEnglish
        ? 'Book "${book.name}" created. Entries and accounts start here.'
        : '已新建账本「${book.name}」，流水和账户都从这里开始记');
  }

  Future<void> _renameBook(LedgerBook book) async {
    final TextEditingController c = TextEditingController(text: book.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '改账本名')),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: tr(ctx, '账本名称')),
          onSubmitted: (String s) => Navigator.of(ctx).pop(s),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr(ctx, '取消'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '保存'))),
        ],
      ),
    );
    if (name == null || !mounted) return;
    await _store.renameBook(book.id, name);
    if (!mounted) return;
    setState(() {});
    _toast(LanguageStore.instance.isEnglish
        ? 'Book renamed to "${_store.bookNameOf(book.id)}"'
        : '账本名已改为「${_store.bookNameOf(book.id)}」');
  }

  Widget _buildOverview(AppPalette palette, List<LedgerEntry> visible) {
    // 概览取「当前时间范围」的合计，和下面的列表一致；预算只按自然月算。
    // 有分类 / 商户 / 关键词这类筛选时，合计也跟着筛，否则一屏上两个数对不上。
    final (DateTime? from, DateTime? to) = _bounds;
    int income;
    int expense;
    if (_filterActive) {
      income = visible
          .where((LedgerEntry e) => e.type == EntryType.income)
          .fold(0, (int a, LedgerEntry e) => a + e.amountCents);
      expense = visible
          .where((LedgerEntry e) => e.type == EntryType.expense)
          .fold(0, (int a, LedgerEntry e) => a + e.amountCents);
    } else {
      final (int incomeTotal, int expenseTotal) = _store.totalsIn(from ?? DateTime(2000), to ?? DateTime(2100));
      income = incomeTotal;
      expense = expenseTotal;
    }
    final int net = income - expense;
    final DateTime bFrom = L.monthStart(_month);
    final DateTime bTo = L.monthEnd(_month).add(const Duration(milliseconds: 1));
    // 预算只盯「真实消费」：人情往来、提现/充值、已退款的原单都不占额度
    final LedgerBreakdown bSplit = LedgerBreakdown.of(_store, from: bFrom, to: bTo);
    final int budget = _store.budget.totalCents;
    final double used = budget > 0 ? (bSplit.consumptionCents / budget) : 0;
    final bool over = budget > 0 && bSplit.consumptionCents > budget;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, '支出'), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                    const SizedBox(height: 2),
                    Text(
                      L.money(expense),
                      key: const ValueKey<String>('ledger_total_expense'),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    LanguageStore.instance.isEnglish
                        ? 'In ${L.money(income)}'
                        : '收入 ${L.money(income)}',
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    LanguageStore.instance.isEnglish
                        ? 'Net ${L.money(net)}'
                        : '结余 ${L.money(net)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: net >= 0 ? const Color(kIncomeColor) : palette.danger,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (budget > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: used.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: palette.surface,
                valueColor: AlwaysStoppedAnimation<Color>(over ? palette.danger : palette.brandBlue),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              LanguageStore.instance.isEnglish
                  ? (over
                      ? 'Over budget by ${L.money(bSplit.consumptionCents - budget)} (budget ${L.money(budget)})'
                      : 'Budget ${L.money(budget)}, ${L.money(budget - bSplit.consumptionCents)} left')
                  : (over
                      ? '本月已超预算 ${L.money(bSplit.consumptionCents - budget)}（预算 ${L.money(budget)}）'
                      : '本月预算 ${L.money(budget)}，还剩 ${L.money(budget - bSplit.consumptionCents)}'),
              style: TextStyle(fontSize: 11.5, color: over ? palette.danger : palette.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              LanguageStore.instance.isEnglish
                  ? 'Budget counts spending only, not gifts or refunded originals.'
                  : '预算只算消费，不含人情往来与退款原单',
              style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
            ),
          ],
          if (visible.isEmpty && _filterActive) ...[
            const SizedBox(height: 8),
            Text(tr(context, '当前筛选没有账单'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
          ],
        ],
      ),
    );
  }

  Widget _buildAccounts(AppPalette palette) {
    final List<LedgerAccount> accounts = _store.sortedAccounts;
    if (accounts.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        itemCount: accounts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int i) {
          final LedgerAccount a = accounts[i];
          final int balance = _store.balanceOf(a.id);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(9)),
            child: Row(
              children: [
                Icon(ledgerIcon(a.iconKey), size: 14, color: palette.textSecondary),
                const SizedBox(width: 5),
                Text(
                  '${tr(context, a.name)} ${balance < 0 ? '-' : ''}${L.plain(balance)}',
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickRow(AppPalette palette) {
    Widget btn(String label, IconData icon, EntryType type, String keyName) {
      return Expanded(
        child: GestureDetector(
          key: ValueKey<String>(keyName),
          onTap: () async {
            await Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => LedgerEditPage(initialType: type)));
            if (mounted) setState(() {});
          },
          child: Container(
            height: 42,
            decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: type == EntryType.expense ? const Color(kExpenseColor) : const Color(kIncomeColor),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          btn(tr(context, '记支出'), Icons.remove_circle_outline_rounded, EntryType.expense, 'ledger_add_expense'),
          const SizedBox(width: 8),
          btn(tr(context, '记收入'), Icons.add_circle_outline_rounded, EntryType.income, 'ledger_add_income'),
          const SizedBox(width: 8),
          btn(tr(context, '转账'), Icons.swap_horiz_rounded, EntryType.transfer, 'ledger_add_transfer'),
        ],
      ),
    );
  }

  Widget _buildFilterBar(AppPalette palette) {
    String summary = _filterActive ? _filterSummary() : tr(context, '筛选 · 搜索');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              key: const ValueKey<String>('ledger_filter'),
              onTap: _openFilter,
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(9)),
                child: Row(
                  children: [
                    Icon(
                      Icons.filter_alt_outlined,
                      size: 15,
                      color: _filterActive ? palette.brandBlue : palette.textTertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: _filterActive ? palette.brandBlue : palette.textTertiary),
                      ),
                    ),
                    if (_filterActive)
                      GestureDetector(
                        onTap: _clearFilter,
                        child: Icon(Icons.close_rounded, size: 15, color: palette.textTertiary),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            key: const ValueKey<String>('ledger_search'),
            onTap: _openSearch,
            child: Container(
              height: 34,
              width: 40,
              decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(9)),
              child: Icon(Icons.search_rounded, size: 18, color: palette.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  String _filterSummary() {
    final bool en = LanguageStore.instance.isEnglish;
    final List<String> parts = <String>[];
    parts.add(_rangeLabel);
    if (_type != null) parts.add(entryTypeLabel(_type!));
    if (_categoryId.isNotEmpty) {
      parts.add(tr(context, _store.categoryById(_categoryId)?.name ?? '分类'));
    }
    if (_accountId.isNotEmpty) {
      parts.add(tr(context, _store.accountById(_accountId)?.name ?? '账户'));
    }
    if (_merchant.isNotEmpty) parts.add(en ? 'Merchant "$_merchant"' : '商户“$_merchant”');
    if (_keyword.isNotEmpty) parts.add('“$_keyword”');
    return parts.join(' · ');
  }

  Widget _buildEmpty(AppPalette palette) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_rounded, size: 46, color: palette.textTertiary),
          const SizedBox(height: 10),
          Text(
            _filterActive ? tr(context, '这个条件下没有账单') : tr(context, '还没有账单'),
            style: TextStyle(fontSize: 13, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(AppPalette palette, List<LedgerEntry> entries) {
    // 按日分组，保持倒序
    final List<LedgerEntry> sorted = List<LedgerEntry>.from(entries)
      ..sort((LedgerEntry a, LedgerEntry b) => b.time.compareTo(a.time));
    final List<String> dayKeys = <String>[];
    final Map<String, List<LedgerEntry>> groups = <String, List<LedgerEntry>>{};
    for (final LedgerEntry e in sorted) {
      final String k = L.dateKey(e.time);
      if (!groups.containsKey(k)) {
        groups[k] = <LedgerEntry>[];
        dayKeys.add(k);
      }
      groups[k]!.add(e);
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: dayKeys.length,
      itemBuilder: (BuildContext context, int index) {
        final String key = dayKeys[index];
        final List<LedgerEntry> day = groups[key]!;
        int dayExpense = 0;
        int dayIncome = 0;
        for (final LedgerEntry e in day) {
          if (e.type == EntryType.expense) dayExpense += e.amountCents;
          if (e.type == EntryType.income) dayIncome += e.amountCents;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(2, index == 0 ? 6 : 14, 2, 6),
              child: Row(
                children: [
                  Text(
                    L.dayLabel(day.first.time),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: palette.textTertiary),
                  ),
                  const Spacer(),
                  Text(
                    LanguageStore.instance.isEnglish
                        ? <String>[
                            if (dayExpense > 0) 'Out ${L.plain(dayExpense)}',
                            if (dayIncome > 0) 'In ${L.plain(dayIncome)}',
                          ].join('  ')
                        : '${dayExpense > 0 ? '支出 ${L.plain(dayExpense)}' : ''}${dayExpense > 0 && dayIncome > 0 ? '  ' : ''}${dayIncome > 0 ? '收入 ${L.plain(dayIncome)}' : ''}',
                    style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  for (int i = 0; i < day.length; i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 0.6, color: palette.cardStroke, indent: 52),
                    _buildRow(palette, day[i]),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRow(AppPalette palette, LedgerEntry e) {
    final bool picked = _selected.contains(e.id);
    final LedgerCategory? cat = _store.categoryById(e.categoryId);
    final LedgerAccount? acc = _store.accountById(e.accountId);
    final IconData icon = e.type == EntryType.transfer ? Icons.swap_horiz_rounded : ledgerIcon(cat?.iconKey ?? 'more');
    final Color color = e.type == EntryType.transfer ? const Color(kTransferColor) : Color(cat?.color ?? kExpenseColor);
    final String title = e.type == EntryType.transfer
        ? '${tr(context, acc?.name ?? '账户')} → ${tr(context, _store.accountById(e.toAccountId)?.name ?? '账户')}'
        : tr(context, cat?.name ?? '未分类');
    final String subtitle = <String>[
      if (acc != null && e.type != EntryType.transfer) tr(context, acc.name),
      if (e.note.isNotEmpty) e.note,
      // 已退款的支出用右侧角标表示，副标题里不再重复一次
      ...e.tags.where((String t) => !(e.refunded && t == '已退款')).map((String t) => tr(context, t)),
    ].join(' · ');

    Widget row = InkWell(
      key: ValueKey<String>('ledger_row_${e.id}'),
      onTap: () {
        if (_selecting) {
          setState(() {
            if (picked) {
              _selected.remove(e.id);
            } else {
              _selected.add(e.id);
            }
          });
        } else {
          _showEntry(e);
        }
      },
      onLongPress: () {
        setState(() {
          _selecting = true;
          _selected.add(e.id);
        });
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            if (_selecting)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  picked ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 19,
                  color: picked ? palette.brandBlue : palette.textTertiary,
                ),
              ),
            Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                LedgerAmountText(entry: e, fontSize: 14.5, strikeThrough: e.refunded),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (e.refunded) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: palette.danger.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(tr(context, '已退款'), style: TextStyle(fontSize: 9.5, color: palette.danger)),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(L.time(e.time), style: TextStyle(fontSize: 10.5, color: palette.textTertiary)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    // 定位锚点与高亮：壳只负责底色，行本身尺寸不动，亮灭不会把流水顶跳
    if (widget.focusEntryId == e.id) {
      final bool dark = Theme.of(context).brightness == Brightness.dark;
      row = Container(
        key: _focusKey,
        decoration: _highlightId == e.id
            ? BoxDecoration(
                color: palette.brandBlue.withValues(alpha: dark ? 0.20 : 0.13),
                borderRadius: BorderRadius.circular(14),
              )
            : null,
        child: row,
      );
    }
    return row;
  }

  void _showEntry(LedgerEntry e) {
    final AppPalette palette = paletteOf(context);
    final LedgerCategory? cat = _store.categoryById(e.categoryId);
    final LedgerAccount? acc = _store.accountById(e.accountId);
    final String accountText = e.type == EntryType.transfer
        ? '${tr(context, acc?.name ?? '账户')} → ${tr(context, _store.accountById(e.toAccountId)?.name ?? '账户')}'
        : tr(context, acc?.name ?? '账户');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      builder: (BuildContext ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    e.type == EntryType.transfer ? tr(ctx, '转账') : tr(ctx, cat?.name ?? '未分类'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                  ),
                ),
                LedgerAmountText(entry: e, fontSize: 20),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              LanguageStore.instance.isEnglish
                  ? 'Time  ${e.time.year}-${e.time.month.toString().padLeft(2, '0')}-${e.time.day.toString().padLeft(2, '0')} ${L.time(e.time)}'
                  : '时间　${e.time.year}-${e.time.month.toString().padLeft(2, '0')}-${e.time.day.toString().padLeft(2, '0')} ${L.time(e.time)}',
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(LanguageStore.instance.isEnglish ? 'Account  $accountText' : '账户　$accountText', style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            if (e.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(LanguageStore.instance.isEnglish ? 'Note  ${e.note}' : '备注　${e.note}', style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            ],
            if (e.tags.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(LanguageStore.instance.isEnglish ? 'Tags  ${e.tags.map((String t) => tr(context, t)).join(', ')}' : '标签　${e.tags.join('、')}', style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            ],
            const SizedBox(height: 16),
            if (e.type != EntryType.transfer) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('ledger_entry_change_category'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _changeOneCategory(e);
                  },
                  icon: Icon(Icons.edit_rounded, size: 16, color: palette.brandBlue),
                  label: Text(tr(ctx, '改分类（顺手记住这家商户）')),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _selecting = true;
                        _selected
                          ..clear()
                          ..add(e.id);
                      });
                    },
                    child: Text(tr(ctx, '批量选择')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: palette.danger),
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _deleteWithConfirm(<String>{e.id});
                    },
                    child: Text(tr(ctx, '删除')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------- 筛选 / 搜索 ----------

  Future<void> _openFilter() async {
    EntryType? tmpType = _type;
    String tmpCat = _categoryId;
    String tmpAcc = _accountId;
    _Range tmpRange = _range;
    DateTime? tmpFrom = _spanFrom;
    DateTime? tmpTo = _spanTo;
    final AppPalette palette = paletteOf(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            Widget chip(String label, bool active, VoidCallback onTap) => Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 6),
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surface,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
                  ),
                  child: Text(
                    tr(ctx, label),
                    style: TextStyle(fontSize: 12.5, color: active ? palette.brandBlue : palette.textSecondary),
                  ),
                ),
              ),
            );

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(ctx, '筛选'),
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                    ),
                    const SizedBox(height: 12),
                    Text(tr(ctx, '时间'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    const SizedBox(height: 6),
                    Wrap(
                      children: [
                        chip(tr(ctx, '本月'), tmpRange == _Range.month, () => setSheet(() => tmpRange = _Range.month)),
                        chip(
                          tr(ctx, '近 3 个月'),
                          tmpRange == _Range.threeMonths,
                          () => setSheet(() => tmpRange = _Range.threeMonths),
                        ),
                        chip(tr(ctx, '今年'), tmpRange == _Range.year, () => setSheet(() => tmpRange = _Range.year)),
                        chip(
                          tmpRange == _Range.span ? _spanLabelOf(tmpFrom, tmpTo) : tr(ctx, '自定义区间'),
                          tmpRange == _Range.span,
                          () async {
                            final (DateTime, DateTime)? picked = await _askSpan(
                              tmpFrom ?? DateTime(_month.year, _month.month - 2, 1),
                              tmpTo ?? L.monthEnd(_month).add(const Duration(milliseconds: 1)),
                            );
                            if (picked == null) return;
                            setSheet(() {
                              tmpFrom = picked.$1;
                              tmpTo = picked.$2;
                              tmpRange = _Range.span;
                            });
                          },
                        ),
                        chip(tr(ctx, '全部'), tmpRange == _Range.all, () => setSheet(() => tmpRange = _Range.all)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(tr(ctx, '类型'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    const SizedBox(height: 6),
                    Wrap(
                      children: [
                        chip(tr(ctx, '全部'), tmpType == null, () => setSheet(() => tmpType = null)),
                        chip(tr(ctx, '支出'), tmpType == EntryType.expense, () => setSheet(() => tmpType = EntryType.expense)),
                        chip(tr(ctx, '收入'), tmpType == EntryType.income, () => setSheet(() => tmpType = EntryType.income)),
                        chip(tr(ctx, '转账'), tmpType == EntryType.transfer, () => setSheet(() => tmpType = EntryType.transfer)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(tr(ctx, '分类'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    const SizedBox(height: 6),
                    Wrap(
                      children: [
                        chip(tr(ctx, '不限'), tmpCat.isEmpty, () => setSheet(() => tmpCat = '')),
                        for (final LedgerCategory c in _store.categories.where(
                          (LedgerCategory c) => _store.categoryVisibleIn(_store.activeBookId, c),
                        ))
                          chip(tr(ctx, c.name), tmpCat == c.id, () => setSheet(() => tmpCat = tmpCat == c.id ? '' : c.id)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(tr(ctx, '账户'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    const SizedBox(height: 6),
                    Wrap(
                      children: [
                        chip(tr(ctx, '不限'), tmpAcc.isEmpty, () => setSheet(() => tmpAcc = '')),
                        for (final LedgerAccount a in _store.sortedAccounts)
                          chip(tr(ctx, a.name), tmpAcc == a.id, () => setSheet(() => tmpAcc = tmpAcc == a.id ? '' : a.id)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setSheet(() {
                                tmpType = null;
                                tmpCat = '';
                                tmpAcc = '';
                                tmpRange = _Range.month;
                                tmpFrom = null;
                                tmpTo = null;
                              });
                              // 商户条件只能从下钻带进来，面板里没有对应 chip，重置时一并清掉
                              if (_merchant.isNotEmpty) setState(() => _merchant = '');
                            },
                            child: Text(tr(ctx, '重置')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            key: const ValueKey<String>('ledger_filter_apply'),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              setState(() {
                                _type = tmpType;
                                _categoryId = tmpCat;
                                _accountId = tmpAcc;
                                _range = tmpRange;
                                if (tmpRange == _Range.span) {
                                  if (tmpFrom != null && tmpTo != null) {
                                    _spanFrom = tmpFrom;
                                    _spanTo = tmpTo;
                                    final DateTime last = tmpTo!.subtract(const Duration(milliseconds: 1));
                                    _month = DateTime(last.year, last.month, 1);
                                  } else {
                                    // 没有具体日期就别停在 span，退回本月
                                    _range = _Range.month;
                                  }
                                }
                              });
                            },
                            child: Text(tr(ctx, '看结果')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openSearch() async {
    final TextEditingController c = TextEditingController(text: _keyword);
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '搜索账单')),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: tr(ctx, '备注 / 标签 / 分类 / 账户')),
          onSubmitted: (String s) => Navigator.of(ctx).pop(s),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(''), child: Text(tr(ctx, '清空'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '搜索'))),
        ],
      ),
    );
    if (v == null || !mounted) return;
    setState(() => _keyword = v.trim());
  }

  void _clearFilter() {
    setState(() {
      _range = _Range.month;
      _type = null;
      _categoryId = '';
      _accountId = '';
      _keyword = '';
      _merchant = '';
      _spanFrom = null;
      _spanTo = null;
    });
  }

  Future<void> _pickMonth() async {
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: tr(context, '跳到某个月'),
    );
    if (d == null || !mounted) return;
    setState(() => _month = DateTime(d.year, d.month, 1));
  }

  /// 区间模式下箭头整段平移一个月（单月是长度 1 的特例，结果一致）
  void _shift(int delta) {
    if (_range == _Range.span) {
      final DateTime? f = _spanFrom;
      final DateTime? t = _spanTo;
      if (f != null && t != null) {
        _spanFrom = L.addMonths(f, delta);
        _spanTo = L.addMonths(t, delta);
        final DateTime last = _spanTo!.subtract(const Duration(milliseconds: 1));
        _month = DateTime(last.year, last.month, 1);
        return;
      }
    }
    _month = L.addMonths(_month, delta);
  }

  /// 选起止日：返回按自然月对齐的 [from, to)（首页点标题、筛选面板「自定义区间」共用）
  Future<(DateTime, DateTime)?> _askSpan(DateTime start, DateTime endExclusive) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: start, end: endExclusive.subtract(const Duration(days: 1))),
      helpText: tr(context, '选择起止日期（按整月取账）'),
      saveText: tr(context, '用这个区间'),
    );
    if (picked == null) return null;
    return (DateTime(picked.start.year, picked.start.month, 1), DateTime(picked.end.year, picked.end.month + 1, 1));
  }

  Future<void> _pickSpan() async {
    final (DateTime, DateTime)? picked = await _askSpan(
      _spanFrom ?? L.monthStart(_month),
      _spanTo ?? L.monthEnd(_month).add(const Duration(milliseconds: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = _Range.span;
      _spanFrom = picked.$1;
      _spanTo = picked.$2;
      final DateTime last = picked.$2.subtract(const Duration(milliseconds: 1));
      _month = DateTime(last.year, last.month, 1);
    });
  }

  // ---------- 批量操作 ----------

  Future<void> _batchDelete() async {
    await _deleteWithConfirm(Set<String>.from(_selected));
  }

  Future<void> _deleteWithConfirm(Set<String> ids) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(LanguageStore.instance.isEnglish ? 'Delete ${ids.length} entries?' : '删除 ${ids.length} 笔账单？'),
        content: Text(tr(ctx, '删除后不能恢复；如果只是想排除统计，可以先用分类或账户筛选。')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '取消'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr(ctx, '删除'), style: TextStyle(color: paletteOf(context).danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.deleteEntries(ids);
    if (!mounted) return;
    setState(() {
      _selecting = false;
      _selected.clear();
    });
    _toast(LanguageStore.instance.isEnglish ? 'Deleted ${ids.length} entries' : '已删除 ${ids.length} 笔');
  }

  Future<void> _batchCategory() async {
    final String? picked = await _pickCategory();
    if (picked == null || picked.isEmpty) return;
    final Set<String> ids = _selected.toSet();
    final List<LedgerEntry> before = _store.entries.where((LedgerEntry e) => ids.contains(e.id)).toList();
    await _store.batchUpdate(ids, categoryId: picked);
    // 改完就学：以后导入同一家店直接落到这个分类
    final List<String> learned = await _store.learnCategoryRules(before, picked);
    if (!mounted) return;
    setState(() => _selecting = false);
    final String catName = _store.categoryById(picked)?.name ?? '';
    final String shownCat = tr(context, catName);
    _toast(
      LanguageStore.instance.isEnglish
          ? (learned.isEmpty
              ? 'Moved ${ids.length} entries to "$shownCat"'
              : 'Moved ${ids.length} entries to "$shownCat", remembered ${learned.length} merchants')
          : (learned.isEmpty
              ? '已把 ${ids.length} 笔改到「$catName」'
              : '已把 ${ids.length} 笔改到「$catName」，记住 ${learned.length} 家商户'),
    );
    setState(() => _selected.clear());
  }

  /// 改一笔的分类（明细弹层里的「改分类」），同样顺手记住商户
  Future<void> _changeOneCategory(LedgerEntry e) async {
    final String? picked = await _pickCategory(title: tr(context, '这笔改到哪个分类'));
    if (picked == null || picked.isEmpty) return;
    LedgerEntry? current;
    for (final LedgerEntry x in _store.entries) {
      if (x.id == e.id) {
        current = x;
        break;
      }
    }
    if (current == null) return;
    await _store.batchUpdate(<String>[e.id], categoryId: picked);
    final List<String> learned = await _store.learnCategoryRules(<LedgerEntry>[current], picked);
    if (!mounted) return;
    final String catName = _store.categoryById(picked)?.name ?? '';
    final String shownCat = tr(context, catName);
    _toast(LanguageStore.instance.isEnglish
        ? (learned.isEmpty
            ? 'Moved to "$shownCat"'
            : 'Moved to "$shownCat"; "${learned.first}" will use this category')
        : (learned.isEmpty
            ? '已改到「$catName」'
            : '已改到「$catName」，以后「${learned.first}」都按这个分类'));
  }

  Future<String?> _pickCategory({String title = '改到哪个分类'}) async {
    final AppPalette palette = paletteOf(context);
    final List<LedgerCategory> cats = _store.categories
        .where((LedgerCategory c) => _store.categoryVisibleIn(_store.activeBookId, c))
        .toList();
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey<String>('ledger_pick_category'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(ctx, title),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: cats.map((LedgerCategory c) {
                  return GestureDetector(
                    key: ValueKey<String>('ledger_pick_cat_${c.id}'),
                    onTap: () => Navigator.of(ctx).pop(c.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.cardStroke),
                      ),
                      child: Row(
                        children: [
                          Icon(ledgerIcon(c.iconKey), size: 15, color: Color(c.color)),
                          const SizedBox(width: 6),
                          Text(tr(ctx, c.name), style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _batchDate() async {
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: appNow(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: tr(context, '统一改到哪一天'),
    );
    if (d == null || !mounted) return;
    // 保留原时间点，只换日期
    final List<LedgerEntry> targets = _store.entries.where((LedgerEntry e) => _selected.contains(e.id)).toList();
    for (int i = 0; i < targets.length; i++) {
      final LedgerEntry e = targets[i];
      await _store.batchUpdate(<String>[e.id], time: DateTime(d.year, d.month, d.day, e.time.hour, e.time.minute));
    }
    if (!mounted) return;
    setState(() {
      _selecting = false;
      _selected.clear();
    });
    _toast(tr(context, '已改日期'));
  }

  Future<void> _batchAccount() async {
    final AppPalette palette = paletteOf(context);
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(ctx, '改到哪个账户'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _store.sortedAccounts.map((LedgerAccount a) {
                  return GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(a.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.cardStroke),
                      ),
                      child: Row(
                        children: [
                          Icon(ledgerIcon(a.iconKey), size: 15, color: palette.textSecondary),
                          const SizedBox(width: 6),
                          Text(tr(ctx, a.name), style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    await _store.batchUpdate(_selected, accountId: picked);
    if (!mounted) return;
    setState(() {
      _selecting = false;
      _selected.clear();
    });
    _toast(tr(context, '已改账户'));
  }

  /// 供设置页导出后回到主页时刷新用
  void refresh() => setState(() {});
}
