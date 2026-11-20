import 'package:flutter/material.dart';

import '../../services/transfer_service.dart';
import '../../i18n/app_language.dart';
import '../../i18n/tr.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../data/amount_calc.dart';
import '../data/ledger_export.dart';
import '../data/ledger_icons.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import '../services/ledger_native.dart';
import 'ledger_import_page.dart';

/// 记账设置：账本锁 / 分类 / 账户 / 预算 / 周期记账 / 数据导出与备份
class LedgerSettingsPage extends StatefulWidget {
  const LedgerSettingsPage({super.key});

  @override
  State<LedgerSettingsPage> createState() => _LedgerSettingsPageState();
}

class _LedgerSettingsPageState extends State<LedgerSettingsPage> {
  final LedgerStore _store = LedgerStore.instance;
  bool _biometricAvailable = true;

  @override
  void initState() {
    super.initState();
    LedgerNative.isBiometricAvailable().then((bool v) {
      if (mounted) setState(() => _biometricAvailable = v);
    });
  }

  void _toast(String text) {
    AppToast.show(context, SnackBar(content: Text(text), duration: const Duration(milliseconds: 1800)));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    // 账本名可能是默认名（日常）也可能是用户自起的名，统一走查表
    final String bookName = tr(context, _store.bookNameOf(_store.activeBookId));
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Text(
          tr(context, '记账设置'),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _section(palette, tr(context, '安全'), <Widget>[
            _switchRow(
              palette,
              title: tr(context, '账本锁'),
              subtitle: _biometricAvailable
                  ? tr(context, '每次进入记账前验证指纹 / 面容（数据仍然只在本机）')
                  : tr(context, '这台设备没有可用的指纹或面容，打开后进记账会提示关闭'),
              value: _store.lockEnabled,
              onChanged: (bool v) async {
                final String noFingerprintHint = tr(context, '设备没有录入指纹，下次进记账会让你先关掉锁');
                await _store.setLockEnabled(v);
                if (!mounted) return;
                setState(() {});
                if (v && !_biometricAvailable) _toast(noFingerprintHint);
              },
            ),
          ]),
          _section(palette, tr(context, '账本'), <Widget>[
            for (final LedgerBook b in _store.books) _bookRow(palette, b),
            _row(palette, icon: Icons.add_rounded, title: tr(context, '新建账本'), onTap: _newBook),
          ]),
          _section(palette, tr(context, '分类'), <Widget>[
            for (final EntryType t in <EntryType>[EntryType.expense, EntryType.income])
              _row(
                palette,
                icon: t == EntryType.expense ? Icons.remove_circle_outline_rounded : Icons.add_circle_outline_rounded,
                title: t == EntryType.expense ? tr(context, '支出分类') : tr(context, '收入分类'),
                onTap: () => _openCategoryManager(t),
              ),
            _row(
              palette,
              icon: Icons.auto_fix_high_rounded,
              title: tr(context, '分类规则记忆'),
              onTap: _openCategoryRules,
            ),
          ]),
          _section(palette, LanguageStore.instance.isEnglish
              ? 'Accounts · $bookName'
              : '账户 · $bookName', <Widget>[
            for (final LedgerAccount a in _store.sortedAccounts)
              _row(
                palette,
                icon: ledgerIcon(a.iconKey),
                title: tr(context, a.name),
                subtitle: LanguageStore.instance.isEnglish
                    ? 'Balance ${L.money(_store.balanceOf(a.id))}'
                    : '余额 ${L.money(_store.balanceOf(a.id))}',
                onTap: () => _editAccount(a),
              ),
            _row(
              palette,
              icon: Icons.add_rounded,
              title: tr(context, '新增账户'),
              subtitle: tr(context, '只属于当前账本；现金、微信之外的自定义账户'),
              onTap: () => _editAccount(null),
            ),
          ]),
          _section(palette, LanguageStore.instance.isEnglish
              ? 'Budget · $bookName'
              : '预算 · $bookName', <Widget>[
            _row(
              palette,
              icon: Icons.speed_rounded,
              title: tr(context, '月度总预算'),
              subtitle: _store.budget.totalCents > 0
                  ? L.money(_store.budget.totalCents)
                  : tr(context, '未设置'),
              onTap: _editTotalBudget,
            ),
            _row(
              palette,
              icon: Icons.pie_chart_outline_rounded,
              title: tr(context, '分类预算'),
              subtitle: LanguageStore.instance.isEnglish
                  ? '${_store.budget.byCategory.length} categories have caps'
                  : '${_store.budget.byCategory.length} 个分类设了上限',
              onTap: _editCategoryBudgets,
            ),
          ]),
          _section(palette, LanguageStore.instance.isEnglish
              ? 'Recurring · $bookName'
              : '周期记账 · $bookName', <Widget>[
            for (final RecurringRule r in _store.recurring) _ruleRow(palette, r),
            _row(
              palette,
              icon: Icons.repeat_rounded,
              title: tr(context, '新增周期账单'),
              subtitle: tr(context, '房租、话费这类固定支出，到点自动补一笔'),
              onTap: () => _editRule(null),
            ),
          ]),
          _section(palette, tr(context, '数据'), <Widget>[
            _row(
              palette,
              icon: Icons.receipt_long_rounded,
              title: tr(context, '导入账单'),
              onTap: _openImport,
            ),
            _row(
              palette,
              icon: Icons.table_chart_outlined,
              title: tr(context, '导出 CSV'),
              onTap: _exportCsv,
            ),
            _row(
              palette,
              icon: Icons.backup_outlined,
              title: tr(context, '备份到文件'),
              onTap: _exportBackup,
            ),
            _row(
              palette,
              icon: Icons.restore_rounded,
              title: tr(context, '从备份恢复'),
              onTap: _restoreBackup,
            ),
            _row(
              palette,
              icon: Icons.delete_sweep_outlined,
              title: tr(context, '清空本账本流水'),
              danger: true,
              onTap: _clearEntries,
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            tr(context, '数据只存在本机（shared_preferences），不上传、不联网；卸载或清除应用数据会丢账，重要账目请定期导出备份。'),
            style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _section(AppPalette palette, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
          child: Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textTertiary),
          ),
        ),
        Container(
          decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
          child: Column(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 0.6, color: palette.cardStroke, indent: 46),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    AppPalette palette, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: danger ? palette.danger : palette.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: danger ? palette.danger : palette.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 11.5, color: palette.textTertiary)),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }

  Widget _switchRow(
    AppPalette palette, {
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      child: Row(
        children: [
          Icon(Icons.fingerprint_rounded, size: 18, color: palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 11.5, color: palette.textTertiary)),
              ],
            ),
          ),
          Switch(key: const ValueKey<String>('ledger_lock_switch'), value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  // ---------- 账本 ----------

  Widget _bookRow(AppPalette palette, LedgerBook b) {
    final bool active = b.id == _store.activeBookId;
    return InkWell(
      key: ValueKey<String>('ledger_book_row_${b.id}'),
      onTap: () => _openBookSheet(b),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            Icon(Icons.menu_book_rounded, size: 18, color: active ? palette.brandBlue : palette.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(context, b.name),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: active ? palette.brandBlue : palette.textPrimary,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.textTertiary),
          ],
        ),
      ),
    );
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
    setState(() {});
    final String bookLabel = tr(context, book.name);
    _toast(LanguageStore.instance.isEnglish
        ? 'Book "$bookLabel" created and switched. Accounts start at 0.'
        : '已新建「${book.name}」并切过去，账户从 0 开始');
  }

  Future<void> _openBookSheet(LedgerBook book) async {
    final AppPalette palette = paletteOf(context);
    final String bookLabel = tr(context, book.name);
    final bool active = book.id == _store.activeBookId;
    final String? act = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                tr(ctx, book.name),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
            ),
            ListTile(
              key: const ValueKey<String>('ledger_book_switch'),
              leading: const Icon(Icons.swap_horiz_rounded, size: 20),
              title: Text(tr(ctx, '切到这个账本'), style: TextStyle(fontSize: 13.5)),
              enabled: !active,
              subtitle: active
                  ? Text(tr(ctx, '已经是当前账本'), style: TextStyle(fontSize: 11.5))
                  : null,
              onTap: () => Navigator.of(ctx).pop('switch'),
            ),
            ListTile(
              key: const ValueKey<String>('ledger_book_rename'),
              leading: const Icon(Icons.edit_outlined, size: 20),
              title: Text(tr(ctx, '改名字'), style: TextStyle(fontSize: 13.5)),
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            ListTile(
              key: const ValueKey<String>('ledger_book_hide'),
              leading: Icon(book.hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
              title: Text(
                book.hidden ? tr(ctx, '重新显示到主页') : tr(ctx, '隐藏（主页不再显示）'),
                style: const TextStyle(fontSize: 13.5),
              ),
              subtitle: active
                  ? Text(tr(ctx, '当前账本不能隐藏，先切到别的账本'), style: TextStyle(fontSize: 11.5))
                  : null,
              enabled: !active,
              onTap: () => Navigator.of(ctx).pop('hide'),
            ),
            ListTile(
              key: const ValueKey<String>('ledger_book_cats'),
              leading: const Icon(Icons.category_outlined, size: 20),
              title: Text(tr(ctx, '本账本用哪些分类'), style: TextStyle(fontSize: 13.5)),
              subtitle: Text(tr(ctx, '分类全局共享，这里只标记这个账本不用的'), style: TextStyle(fontSize: 11.5)),
              onTap: () => Navigator.of(ctx).pop('cats'),
            ),
            ListTile(
              key: const ValueKey<String>('ledger_book_delete'),
              leading: Icon(Icons.delete_outline_rounded, size: 20, color: palette.danger),
              title: Text(tr(ctx, '删除这个账本'), style: TextStyle(fontSize: 13.5, color: palette.danger)),
              subtitle: Text(
                active
                    ? tr(ctx, '当前账本不能删，先切到别的账本')
                    : (_store.books.length <= 1
                        ? tr(ctx, '至少得留一个账本')
                        : tr(ctx, '流水、账户、预算、规则一起删，不可恢复')),
                style: const TextStyle(fontSize: 11.5),
              ),
              enabled: !active && _store.books.length > 1,
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (!mounted || act == null) return;
    switch (act) {
      case 'switch':
        await _store.setActiveBook(book.id);
        if (mounted) setState(() {});
        break;
      case 'rename':
        await _renameBook(book);
        break;
      case 'hide':
        await _store.setBookHidden(book.id, !book.hidden);
        if (mounted) setState(() {});
        _toast(book.hidden
            ? (LanguageStore.instance.isEnglish
                ? 'Shown "$bookLabel" again'
                : '已重新显示「${book.name}」')
            : (LanguageStore.instance.isEnglish
                ? 'Hid "$bookLabel". Its data is kept.'
                : '已隐藏「${book.name}」，数据都还在'));
        break;
      case 'cats':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _BookCategoriesPage(bookId: book.id, bookName: bookLabel),
          ),
        );
        if (mounted) setState(() {});
        break;
      case 'delete':
        await _confirmDeleteBook(book);
        break;
    }
  }

  Future<void> _confirmDeleteBook(LedgerBook book) async {
    final AppPalette palette = paletteOf(context);
    final ({int entries, int accounts, int rules}) s = _store.bookStats(book.id);
    final bool en = LanguageStore.instance.isEnglish;
    final String bookLabel = tr(context, book.name);
    final List<String> parts = <String>[
      if (s.entries > 0) en ? '${s.entries} entries' : '${s.entries} 笔流水',
      if (s.accounts > 0) en ? '${s.accounts} accounts' : '${s.accounts} 个账户',
      if (s.rules > 0) en ? '${s.rules} recurring rules' : '${s.rules} 条周期规则',
    ];
    final String detail = parts.isEmpty
        ? (en
            ? 'This book has no entries, accounts or rules. Only its budget settings will be cleared.'
            : '这本里还没有流水、账户和规则，只有预算设置会被清掉')
        : (en
            ? 'Will delete ${parts.join(', ')} and the budget settings of this book.'
            : '将删除 ${parts.join('、')}，以及这本的预算设置');
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(en ? 'Delete "$bookLabel"' : '删除「${book.name}」'),
        content: Text(en
            ? '$detail\n\nThis cannot be undone. Back up under Data below first if unsure.'
            : '$detail。\n\n删除后不可恢复；担心误删可以先在下面的「数据」里做一次备份。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '取消'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr(ctx, '删除'), style: TextStyle(color: palette.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final bool done = await _store.deleteBook(book.id);
    if (!mounted) return;
    setState(() {});
    _toast(done
        ? (LanguageStore.instance.isEnglish ? 'Deleted "$bookLabel"' : '已删除「${book.name}」')
        : (LanguageStore.instance.isEnglish
            ? 'Not deleted: the active book or the last book cannot be removed.'
            : '没删成：当前账本或最后一本不能删'));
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
  }

  Widget _ruleRow(AppPalette palette, RecurringRule r) {
    final LedgerCategory? c = _store.categoryById(r.categoryId);
    final String label = '${recurringFreqLabel(r.freq)} · ${tr(context, c?.name ?? '未分类')} · ${L.money(r.amountCents)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          Icon(ledgerIcon(c?.iconKey ?? 'more'), size: 18, color: Color(c?.color ?? 0xFF8A6A5B)),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => _editRule(r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.note.isEmpty ? tr(context, '周期账单') : r.note,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    LanguageStore.instance.isEnglish
                        ? '$label${r.lastDate.isEmpty ? '' : ' · last ${r.lastDate}'}'
                        : '$label${r.lastDate.isEmpty ? '' : ' · 上次 ${r.lastDate}'}',
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
          ),
          Switch(
            value: r.enabled,
            onChanged: (bool v) async {
              await _store.updateRule(r.copyWith(enabled: v));
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  // ---------- 分类管理 ----------

  Future<void> _openCategoryManager(EntryType type) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CategoryManagerPage(type: type)));
    if (mounted) setState(() {});
  }

  // ---------- 账户 ----------

  Future<void> _editAccount(LedgerAccount? account) async {
    final AppPalette palette = paletteOf(context);
    final TextEditingController name = TextEditingController(text: account?.name ?? '');
    final TextEditingController initial = TextEditingController(
      text: account == null ? '' : AmountExpr.display(account.initialCents),
    );
    String iconKey = account?.iconKey ?? 'wallet';
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setD) {
          return AlertDialog(
            title: Text(account == null ? tr(ctx, '新增账户') : tr(ctx, '编辑账户')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: InputDecoration(labelText: tr(ctx, '账户名'), hintText: tr(ctx, '如「招行储蓄卡」')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: initial,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: tr(ctx, '期初余额（元）'), hintText: tr(ctx, '不填按 0 算')),
                  ),
                  const SizedBox(height: 12),
                  Text(tr(ctx, '图标'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <String>['wallet', 'wechat', 'alipay', 'bank', 'shop', 'invest'].map((String k) {
                      final bool active = iconKey == k;
                      return GestureDetector(
                        onTap: () => setD(() => iconKey = k),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
                          ),
                          child: Icon(
                            ledgerIcon(k),
                            size: 17,
                            color: active ? palette.brandBlue : palette.textSecondary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              if (account != null)
                TextButton(
                  onPressed: () async {
                    final bool ok = await _store.deleteAccount(account.id);
                    if (!ctx.mounted) return;
                    if (!ok) {
                      Navigator.of(ctx).pop(false);
                      _toast(tr(ctx, '这个账户还有流水，先把流水改到别的账户再删'));
                    } else {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: Text(tr(ctx, '删除'), style: TextStyle(color: palette.danger)),
                ),
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '取消'))),
              TextButton(
                onPressed: () {
                  final String n = name.text.trim();
                  if (n.isEmpty) return;
                  Navigator.of(ctx).pop(true);
                },
                child: Text(tr(ctx, '保存')),
              ),
            ],
          );
        },
      ),
    );
    if (saved != true || !mounted) return;
    final int? initCents = AmountExpr.centsOf(initial.text);
    if (account == null) {
      await _store.addAccount(name: name.text.trim(), iconKey: iconKey, initialCents: initCents ?? 0);
    } else {
      await _store.updateAccount(
        account.copyWith(name: name.text.trim(), iconKey: iconKey, initialCents: initCents ?? 0),
      );
    }
    if (mounted) setState(() {});
  }

  // ---------- 预算 ----------

  Future<void> _editTotalBudget() async {
    final TextEditingController c = TextEditingController(
      text: _store.budget.totalCents > 0 ? AmountExpr.display(_store.budget.totalCents) : '',
    );
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '月度总预算')),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(hintText: tr(ctx, '如 6000，填 0 表示不设')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: Text(tr(ctx, '取消'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '保存'))),
        ],
      ),
    );
    if (v == null || !mounted) return;
    final int cents = AmountExpr.centsOf(v) ?? 0;
    await _store.setBudgetTotal(cents);
    if (mounted) setState(() {});
  }

  Future<void> _openCategoryRules() async {
    final AppPalette palette = paletteOf(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final Map<String, String> rules = _store.categoryRules;
            final List<MapEntry<String, String>> rows =
                rules.entries.where((MapEntry<String, String> e) => _store.categoryById(e.value) != null).toList()
                  ..sort((MapEntry<String, String> a, MapEntry<String, String> b) => a.key.compareTo(b.key));
            final int ruleable = _store.countRuleableEntries();
            Future<bool> ask(String title, String body) async {
              final bool? ok = await showDialog<bool>(
                context: ctx,
                builder: (BuildContext d) => AlertDialog(
                  title: Text(title),
                  content: Text(body),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(tr(d, '先不动'))),
                    TextButton(onPressed: () => Navigator.of(d).pop(true), child: Text(tr(d, '确定'))),
                  ],
                ),
              );
              return ok == true;
            }

            return SafeArea(
              key: const ValueKey<String>('ledger_category_rules_sheet'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.72),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(ctx, '分类规则记忆'),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(ctx, '在流水里把某家店的分类改掉，这里就会记一条；以后导入账单遇到同一个商户，先按规则分，再走关键词。点一条可以删掉。'),
                        style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.5),
                      ),
                      const SizedBox(height: 10),
                      if (rows.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                          decoration: BoxDecoration(color: palette.surface, borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            tr(ctx, '还没记过规则。在流水里点开一笔，点「改分类」之后就会自动记住这家商户。'),
                            style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.5),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: rows.length,
                            separatorBuilder: (_, _) => Divider(height: 1, thickness: 0.6, color: palette.cardStroke),
                            itemBuilder: (BuildContext c, int i) {
                              final MapEntry<String, String> r = rows[i];
                              final LedgerCategory? cat = _store.categoryById(r.value);
                              return InkWell(
                                key: ValueKey<String>('ledger_category_rule_${r.key}'),
                                onTap: () async {
                                  await _store.removeCategoryRule(r.key);
                                  if (ctx.mounted) setSheet(() {});
                                  if (mounted) setState(() {});
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                                  child: Row(
                                    children: [
                                      Icon(
                                        ledgerIcon(cat?.iconKey ?? 'more'),
                                        size: 16,
                                        color: Color(cat?.color ?? kExpenseColor),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(r.key, style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                                      ),
                                      Text(
                                        '→ ${tr(ctx, cat?.name ?? '已删除的分类')}',
                                        style: TextStyle(fontSize: 12, color: palette.textSecondary),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(Icons.close_rounded, size: 15, color: palette.textTertiary),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const ValueKey<String>('ledger_category_rules_apply'),
                              onPressed: ruleable == 0
                                  ? null
                                  : () async {
                                      final bool ok = await ask(
                                        tr(ctx, '按规则重分历史流水'),
                                        LanguageStore.instance.isEnglish
                                            ? '$ruleable expense entries in this book do not match the remembered rules and will be reassigned. This cannot be undone.'
                                            : '当前账本有 $ruleable 笔支出的分类和记住的规则不一致，会改成规则里的分类。这一步不能撤销。',
                                      );
                                      if (!ok) return;
                                      final int n = await _store.applyCategoryRulesToEntries();
                                      if (ctx.mounted) setSheet(() {});
                                      if (mounted) {
                                        setState(() {});
                                        _toast(LanguageStore.instance.isEnglish
                                            ? 'Reassigned $n entries by rules'
                                            : '已按规则改了 $n 笔');
                                      }
                                    },
                              child: Text(
                                ruleable == 0
                                    ? tr(ctx, '历史已一致')
                                    : (LanguageStore.instance.isEnglish
                                        ? 'Reassign $ruleable'
                                        : '重分 $ruleable 笔'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              key: const ValueKey<String>('ledger_category_rules_clear'),
                              onPressed: rows.isEmpty
                                  ? null
                                  : () async {
                                      final bool ok = await ask(
                                        tr(ctx, '清空分类规则'),
                                        LanguageStore.instance.isEnglish
                                            ? 'All ${rows.length} remembered rules will be removed. Entries already sorted stay as they are.'
                                            : '记忆里的 ${rows.length} 条规则都会删掉，已分好的流水不动。',
                                      );
                                      if (!ok) return;
                                      await _store.clearCategoryRules();
                                      if (ctx.mounted) setSheet(() {});
                                      if (mounted) setState(() {});
                                    },
                              child: Text(tr(ctx, '清空记忆')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editCategoryBudgets() async {
    final AppPalette palette = paletteOf(context);
    final List<LedgerCategory> cats = _store.categoriesOf(EntryType.expense);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 12 + MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(ctx, '分类预算'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(tr(ctx, '点一行填上限，填 0 取消该分类预算'),
                        style: TextStyle(fontSize: 11.5, color: palette.textTertiary)),
                    const SizedBox(height: 10),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: cats.map((LedgerCategory c) {
                          final int cur = _store.budget.byCategory[c.id] ?? 0;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(ledgerIcon(c.iconKey), size: 17, color: Color(c.color)),
                            title: Text(tr(ctx, c.name), style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                            trailing: Text(
                              cur > 0 ? L.money(cur) : tr(ctx, '未设'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cur > 0 ? palette.brandBlue : palette.textTertiary,
                              ),
                            ),
                            onTap: () async {
                              final String? v = await _askAmount(LanguageStore.instance.isEnglish
                                  ? 'Monthly budget for ${tr(ctx, c.name)}'
                                  : '${c.name} 的月预算');
                              if (v == null) return;
                              await _store.setCategoryBudget(c.id, AmountExpr.centsOf(v) ?? 0);
                              setSheet(() {});
                              if (mounted) setState(() {});
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (mounted) setState(() {});
  }

  Future<String?> _askAmount(String title) async {
    final TextEditingController c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(hintText: tr(ctx, '金额（元），0 = 取消')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: Text(tr(ctx, '取消'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '保存'))),
        ],
      ),
    );
  }

  // ---------- 周期规则 ----------

  Future<void> _editRule(RecurringRule? rule) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _RuleDialog(existing: rule),
    );
    if (mounted) setState(() {});
  }

  // ---------- 数据 ----------

  Future<void> _openImport() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LedgerImportPage()));
    if (mounted) setState(() {});
  }

  Future<void> _exportCsv() async {
    if (_store.totalEntryCount == 0) {
      _toast(tr(context, '还没有流水'));
      return;
    }
    final String? path = await LedgerExport.shareCsv(_store.allEntries, _store);
    if (!mounted) return;
    _toast(path == null
        ? tr(context, '导出失败，看看系统分享面板是否被拦')
        : tr(context, '已导出 CSV（全部账本），选个应用保存或发送'));
  }

  Future<void> _exportBackup() async {
    final String? path = await LedgerExport.shareBackup(_store.backupJson());
    if (path != null) await _store.markBackedUp();
    if (!mounted) return;
    setState(() {});
    _toast(path == null
        ? tr(context, '备份失败，看看系统分享面板是否被拦')
        : tr(context, '备份文件已生成，选个应用保存'));
  }

  Future<void> _restoreBackup() async {
    final Map<String, String>? picked = await TransferService.pickTreeFile();
    if (picked == null || !mounted) return;
    final String raw = picked['content'] ?? '';
    if (raw.isEmpty) {
      _toast(tr(context, '这个文件读不出内容'));
      return;
    }
    final bool en = LanguageStore.instance.isEnglish;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '用这个备份替换全部账本？')),
        content: Text(
          en
              ? 'You have ${_store.books.length} books and ${_store.totalEntryCount} entries. All of it will be replaced by the backup content. Legacy single-book backups also work (they restore into the book "${LedgerStore.defaultBookName}"). Back up the current data first if unsure.'
              : '当前共有 ${_store.books.length} 个账本、${_store.totalEntryCount} 笔流水，'
                  '会被备份里的内容整体替换。旧版单账本备份也能导入（会落到「${LedgerStore.defaultBookName}」这个账本）。'
                  '建议先把当前数据备份一份再导入。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '先不动'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr(ctx, '替换'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final String msg = await _store.restoreFromJson(raw);
      if (!mounted) return;
      setState(() {});
      _toast(msg);
    } catch (e) {
      if (!mounted) return;
      _toast(LanguageStore.instance.isEnglish
          ? 'Import failed: not a valid ledger backup ($e)'
          : '导入失败：不是有效的记账备份（$e）');
    }
  }

  Future<void> _clearEntries() async {
    final String bookLabel = tr(context, _store.bookNameOf(_store.activeBookId));
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '清空这个账本的流水？')),
        content: Text(
          LanguageStore.instance.isEnglish
              ? 'All ${_store.activeEntryCount} entries in "$bookLabel" will be deleted. Other books, categories, accounts, budgets and recurring rules stay. Export a backup first.'
              : '「${_store.bookNameOf(_store.activeBookId)}」的 ${_store.activeEntryCount} 笔流水会被删除，'
                  '其他账本、分类、账户、预算与周期规则都保留。删除前建议先导出一份备份。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '取消'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr(ctx, '清空'), style: TextStyle(color: paletteOf(context).danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.clearEntries();
    if (!mounted) return;
    setState(() {});
    _toast(LanguageStore.instance.isEnglish
        ? 'Cleared entries in "$bookLabel"'
        : '已清空「${_store.bookNameOf(_store.activeBookId)}」的流水');
  }
}

/// 某账本用哪些分类：分类全局共享，这里只关掉本账本不用的
class _BookCategoriesPage extends StatefulWidget {
  const _BookCategoriesPage({required this.bookId, required this.bookName});

  final String bookId;
  final String bookName;

  @override
  State<_BookCategoriesPage> createState() => _BookCategoriesPageState();
}

class _BookCategoriesPageState extends State<_BookCategoriesPage> {
  final LedgerStore _store = LedgerStore.instance;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Text(
          '${widget.bookName} · ${tr(context, '分类')}',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Text(
              tr(context, '关掉表示「这个账本不用它」，只影响这一个账本；分类本身仍属于全局，其他账本照旧。'),
              style: TextStyle(fontSize: 11.5, color: palette.textTertiary, height: 1.5),
            ),
          ),
          for (final EntryType t in <EntryType>[EntryType.expense, EntryType.income]) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Text(
                t == EntryType.expense ? tr(context, '支出分类') : tr(context, '收入分类'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textTertiary),
              ),
            ),
            Container(
              decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  for (final LedgerCategory c in _store.categoriesOf(t, includeHidden: true))
                    SwitchListTile(
                      key: ValueKey<String>('ledger_book_cat_${c.id}'),
                      dense: true,
                      secondary: Container(
                        height: 30,
                        width: 30,
                        decoration: BoxDecoration(
                          color: Color(c.color).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(ledgerIcon(c.iconKey), size: 16, color: Color(c.color)),
                      ),
                      title: Text(tr(context, c.name), style: TextStyle(fontSize: 13.5, color: palette.textPrimary)),
                      value: _store.categoryVisibleIn(widget.bookId, c),
                      onChanged: (bool v) async {
                        await _store.setCategoryVisibleInBook(c.id, widget.bookId, v);
                        if (mounted) setState(() {});
                      },
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 分类管理：增删改 + 拖拽排序 + 隐藏
class _CategoryManagerPage extends StatefulWidget {
  const _CategoryManagerPage({required this.type});

  final EntryType type;

  @override
  State<_CategoryManagerPage> createState() => _CategoryManagerPageState();
}

class _CategoryManagerPageState extends State<_CategoryManagerPage> {
  final LedgerStore _store = LedgerStore.instance;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<LedgerCategory> cats = _store.categoriesOf(widget.type, includeHidden: true);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Text(
          widget.type == EntryType.expense ? tr(context, '支出分类') : tr(context, '收入分类'),
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
        ),
        actions: [
          TextButton(
              key: const ValueKey<String>('ledger_cat_add'),
              onPressed: _addCategory,
              child: Text(tr(context, '添加'))),
          IconButton(
            tooltip: tr(context, '调整顺序'),
            icon: const Icon(Icons.swap_vert_rounded, size: 20),
            onPressed: cats.isEmpty ? null : () => _openReorder(cats),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final LedgerCategory c in cats)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: palette.surfaceContainer,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                onTap: () => _editCategory(c),
                leading: Container(
                  height: 34,
                  width: 34,
                  decoration: BoxDecoration(color: Color(c.color).withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(ledgerIcon(c.iconKey), size: 17, color: Color(c.color)),
                ),
                title: Text(
                  tr(context, c.name),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                subtitle: Text(
                  c.hidden
                      ? tr(context, '已隐藏（全部账本都看不到）')
                      : (!_store.categoryVisibleIn(_store.activeBookId, c)
                          ? tr(context, '本账本不用（其他账本照旧）')
                          : tr(context, '本账本可选')),
                  style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(c.hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18),
                      onPressed: () async {
                        await _store.updateCategory(c.copyWith(hidden: !c.hidden));
                        if (mounted) setState(() {});
                      },
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: palette.textTertiary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addCategory() async {
    final _CatDraft? draft = await showDialog<_CatDraft>(
      context: context,
      builder: (_) => _CategoryDialog(type: widget.type),
    );
    if (draft == null || !mounted) return;
    await _store.addCategory(name: draft.name, type: widget.type, iconKey: draft.iconKey, color: draft.color);
    if (mounted) setState(() {});
  }

  Future<void> _editCategory(LedgerCategory c) async {
    final _CatDraft? draft = await showDialog<_CatDraft>(
      context: context,
      builder: (_) => _CategoryDialog(type: c.type, existing: c),
    );
    if (draft == null || !mounted) return;
    if (draft.deleted) {
      await _store.deleteCategory(c.id);
    } else {
      await _store.updateCategory(
        c.copyWith(name: draft.name, iconKey: draft.iconKey, color: draft.color, hidden: draft.hidden),
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _openReorder(List<LedgerCategory> cats) async {
    final AppPalette palette = paletteOf(context);
    final List<LedgerCategory> list = List<LedgerCategory>.from(cats);
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '调整顺序')),
        content: SizedBox(
          height: 380,
          width: 320,
          child: StatefulBuilder(
            builder: (BuildContext ctx, StateSetter setD) {
              return ReorderableListView(
                children: list
                    .map(
                      (LedgerCategory c) => ListTile(
                        key: ValueKey<String>(c.id),
                        dense: true,
                        leading: Icon(ledgerIcon(c.iconKey), size: 17, color: Color(c.color)),
                        title: Text(tr(ctx, c.name), style: TextStyle(fontSize: 13, color: palette.textPrimary)),
                        trailing: const Icon(Icons.drag_handle_rounded, size: 18),
                      ),
                    )
                    .toList(),
                onReorderItem: (int oldIndex, int newIndex) async {
                  // onReorderItem 已把 newIndex 修正为「移除后」的位置
                  final LedgerCategory moved = list.removeAt(oldIndex);
                  list.insert(newIndex, moved);
                  setD(() {});
                  await _store.setCategoryOrder(list.map((LedgerCategory c) => c.id).toList());
                  if (mounted) setState(() {});
                },
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr(ctx, '好')))],
      ),
    );
    if (mounted) setState(() {});
  }
}

class _CatDraft {
  _CatDraft({
    required this.name,
    required this.iconKey,
    required this.color,
    this.hidden = false,
    this.deleted = false,
  });

  final String name;
  final String iconKey;
  final int color;
  final bool hidden;
  final bool deleted;
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.type, this.existing});

  final EntryType type;
  final LedgerCategory? existing;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _icon = widget.existing?.iconKey ?? 'more';
  late int _color = widget.existing?.color ?? kLedgerColors.first;
  late bool _hidden = widget.existing?.hidden ?? false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return AlertDialog(
      title: Text(widget.existing == null ? tr(context, '新增分类') : tr(context, '编辑分类')),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 8,
                decoration: InputDecoration(labelText: tr(context, '名称'), counterText: ''),
              ),
              const SizedBox(height: 10),
              Text(tr(context, '图标'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kLedgerIconKeys.map((String k) {
                  final bool active = _icon == k;
                  return GestureDetector(
                    onTap: () => setState(() => _icon = k),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surface,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
                      ),
                      child: Icon(ledgerIcon(k), size: 16, color: active ? palette.brandBlue : palette.textSecondary),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Text(tr(context, '颜色'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kLedgerColors.map((int c) {
                  final bool active = _color == c;
                  return GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      height: 24,
                      width: 24,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: active ? palette.textPrimary : Colors.transparent, width: 2),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(tr(context, '隐藏（选分类时不显示）'),
                        style: TextStyle(fontSize: 12.5, color: palette.textSecondary)),
                  ),
                  Switch(value: _hidden, onChanged: (bool v) => setState(() => _hidden = v)),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_CatDraft(name: '', iconKey: _icon, color: _color, deleted: true)),
            child: Text(tr(context, '删除'), style: TextStyle(color: palette.danger)),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(null), child: Text(tr(context, '取消'))),
        TextButton(
          key: const ValueKey<String>('ledger_cat_save'),
          onPressed: () {
            final String n = _name.text.trim();
            if (n.isEmpty) return;
            Navigator.of(context).pop(_CatDraft(name: n, iconKey: _icon, color: _color, hidden: _hidden));
          },
          child: Text(tr(context, '保存')),
        ),
      ],
    );
  }
}

/// 周期规则编辑
class _RuleDialog extends StatefulWidget {
  const _RuleDialog({this.existing});

  final RecurringRule? existing;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  final LedgerStore _store = LedgerStore.instance;
  late EntryType _type = widget.existing?.type ?? EntryType.expense;
  late RecurringFreq _freq = widget.existing?.freq ?? RecurringFreq.monthly;
  late String _categoryId = widget.existing?.categoryId ?? _store.categoriesOf(_type).firstOrNullId();
  late String _accountId =
      widget.existing?.accountId ?? (_store.sortedAccounts.isEmpty ? '' : _store.sortedAccounts.first.id);
  late DateTime _start = widget.existing?.startDate ?? DateTime.now();
  late final TextEditingController _amount = TextEditingController(
    text: widget.existing == null ? '' : AmountExpr.display(widget.existing!.amountCents),
  );
  late final TextEditingController _note = TextEditingController(text: widget.existing?.note ?? '');

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<LedgerCategory> cats = _store.categoriesOf(_type);
    return AlertDialog(
      title: Text(widget.existing == null ? tr(context, '新增周期账单') : tr(context, '编辑周期账单')),
      content: SizedBox(
        width: 330,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _chip(
                      tr(context, '支出'),
                      _type == EntryType.expense,
                      () => setState(() {
                        _type = EntryType.expense;
                        _categoryId = _store.categoriesOf(_type).firstOrNullId();
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _chip(
                      tr(context, '收入'),
                      _type == EntryType.income,
                      () => setState(() {
                        _type = EntryType.income;
                        _categoryId = _store.categoriesOf(_type).firstOrNullId();
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr(context, '金额（元）')),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const ValueKey<String>('ledger_rule_cat'),
                initialValue: cats.any((LedgerCategory c) => c.id == _categoryId) ? _categoryId : null,
                decoration: InputDecoration(labelText: tr(context, '分类')),
                items: cats
                    .map((LedgerCategory c) => DropdownMenuItem<String>(value: c.id, child: Text(tr(context, c.name))))
                    .toList(),
                onChanged: (String? v) => setState(() => _categoryId = v ?? ''),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _store.sortedAccounts.any((LedgerAccount a) => a.id == _accountId) ? _accountId : null,
                decoration: InputDecoration(labelText: tr(context, '账户')),
                items: _store.sortedAccounts
                    .map((LedgerAccount a) => DropdownMenuItem<String>(value: a.id, child: Text(tr(context, a.name))))
                    .toList(),
                onChanged: (String? v) => setState(() => _accountId = v ?? ''),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                decoration: InputDecoration(labelText: tr(context, '备注'), hintText: tr(context, '如「房租」')),
              ),
              const SizedBox(height: 10),
              Text(tr(context, '频率'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
              const SizedBox(height: 6),
              Row(
                children: RecurringFreq.values.map((RecurringFreq f) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _chip(recurringFreqLabel(f), _freq == f, () => setState(() => _freq = f)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final DateTime? d = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    helpText: tr(context, '从哪天开始'),
                  );
                  if (d != null && mounted) setState(() => _start = d);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, size: 16, color: palette.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        LanguageStore.instance.isEnglish
                            ? 'Starts ${_start.year}-${_start.month.toString().padLeft(2, '0')}-${_start.day.toString().padLeft(2, '0')}'
                            : '从 ${_start.year}-${_start.month.toString().padLeft(2, '0')}-${_start.day.toString().padLeft(2, '0')} 开始',
                        style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                      ),
                      const Spacer(),
                      Text(tr(context, '改'), style: TextStyle(fontSize: 12, color: palette.brandBlue)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () async {
              await _store.deleteRule(widget.existing!.id);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: Text(tr(context, '删除'), style: TextStyle(color: palette.danger)),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr(context, '取消'))),
        TextButton(
          key: const ValueKey<String>('ledger_rule_save'),
          onPressed: () async {
            final int? cents = AmountExpr.centsOf(_amount.text);
            if (cents == null || cents <= 0 || _categoryId.isEmpty || _accountId.isEmpty) {
              AppToast.show(context, SnackBar(content: Text(tr(context, '金额、分类、账户都要填'))));
              return;
            }
            final RecurringRule rule = RecurringRule(
              id: widget.existing?.id ?? 'rule_${DateTime.now().microsecondsSinceEpoch}',
              bookId: widget.existing?.bookId ?? _store.activeBookId,
              type: _type,
              amountCents: cents,
              categoryId: _categoryId,
              accountId: _accountId,
              freq: _freq,
              startDate: _start,
              note: _note.text.trim(),
              lastDate: widget.existing?.lastDate ?? '',
              enabled: widget.existing?.enabled ?? true,
            );
            if (widget.existing == null) {
              await _store.addRule(rule);
            } else {
              await _store.updateRule(rule);
            }
            await _store.materializeRecurring();
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(tr(context, '保存')),
        ),
      ],
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final AppPalette palette = paletteOf(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
        ),
        child: Text(label, style: TextStyle(fontSize: 12.5, color: active ? palette.brandBlue : palette.textSecondary)),
      ),
    );
  }
}

extension on List<LedgerCategory> {
  String firstOrNullId() => isEmpty ? '' : first.id;
}
