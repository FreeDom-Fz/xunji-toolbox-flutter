import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../data/amount_calc.dart';
import '../data/ledger_icons.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import '../widgets/ledger_widgets.dart';
import '../../i18n/app_language.dart';
import '../../i18n/tr.dart';

/// 记一笔：数字键盘 + 分类格子 + 账户同屏，备注/时间/标签收进「更多」
///
/// 不做系统键盘输入金额：自绘键盘常驻，进入页面即可直接键入，
/// 表达式（29.9+15.5）由 [AmountExpr] 实时求值，保存时再取整到分。
class LedgerEditPage extends StatefulWidget {
  const LedgerEditPage({
    super.key,
    this.initialType = EntryType.expense,
    this.initialAccountId = '',
    this.fromShortcut = false,
  });

  final EntryType initialType;
  final String initialAccountId;

  /// 从桌面快捷方式进来时，标题改成更明确的「记一笔」
  final bool fromShortcut;

  @override
  State<LedgerEditPage> createState() => _LedgerEditPageState();
}

class _LedgerEditPageState extends State<LedgerEditPage> {
  final LedgerStore _store = LedgerStore.instance;

  late EntryType _type = widget.initialType;
  String _expr = '';
  String _categoryId = '';
  late String _accountId = widget.initialAccountId;
  String _toAccountId = '';
  DateTime _time = DateTime.now();
  final TextEditingController _noteCtrl = TextEditingController();
  final List<String> _tags = <String>[];
  bool _moreOpen = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // 账户按账本私有：上一个用过的账户可能在别的账本里，不能直接沿用
    final List<LedgerAccount> accounts = _store.sortedAccounts;
    final bool known = accounts.any((LedgerAccount a) => a.id == _accountId);
    if (!known) {
      final bool lastKnown = accounts.any((LedgerAccount a) => a.id == _store.lastAccountId);
      _accountId = lastKnown ? _store.lastAccountId : (accounts.isEmpty ? '' : accounts.first.id);
    }
    if (accounts.length > 1 && !accounts.any((LedgerAccount a) => a.id == _toAccountId)) {
      _toAccountId = accounts.firstWhere((LedgerAccount a) => a.id != _accountId, orElse: () => accounts.first).id;
    }
    final List<LedgerCategory> cats = _store.categoriesOf(_type);
    if (cats.isNotEmpty) _categoryId = cats.first.id;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  int? get _cents => AmountExpr.centsOf(_expr);

  bool get _canSave {
    final int? c = _cents;
    if (c == null || c <= 0) return false;
    if (_type == EntryType.transfer) {
      return _accountId.isNotEmpty && _toAccountId.isNotEmpty && _accountId != _toAccountId;
    }
    return _categoryId.isNotEmpty && _accountId.isNotEmpty;
  }

  void _onKey(String key) {
    setState(() {
      if (key == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
        return;
      }
      if (key == '+' || key == '-' || key == '×' || key == '÷') {
        if (_expr.isEmpty) {
          if (key == '-') _expr = '-';
          return;
        }
        if (AmountExpr.endsWithOperator(_expr)) {
          _expr = '${_expr.substring(0, _expr.length - 1)}$key';
        } else {
          _expr = '$_expr$key';
        }
        return;
      }
      if (key == '00') {
        if (_expr.isEmpty || AmountExpr.endsWithOperator(_expr)) return;
        _expr = '${_expr}00';
        return;
      }
      if (key == '.') {
        final int lastOp = _lastOperatorIndex();
        final String tail = _expr.substring(lastOp + 1);
        if (tail.contains('.')) return;
        _expr = tail.isEmpty ? '${_expr}0.' : '$_expr.';
        return;
      }
      // 数字：限制整数部分最多 8 位，避免手滑敲出一长串
      final int lastOp = _lastOperatorIndex();
      final String tail = _expr.substring(lastOp + 1);
      final int intLen = tail.split('.').first.length;
      if (!tail.contains('.') && intLen >= 8) return;
      _expr = '$_expr$key';
    });
  }

  int _lastOperatorIndex() {
    for (int i = _expr.length - 1; i >= 0; i--) {
      final String c = _expr[i];
      if (c == '+' || c == '-' || c == '×' || c == '÷') return i;
    }
    return -1;
  }

  Future<void> _save({required bool close}) async {
    final int? cents = _cents;
    if (cents == null || cents <= 0) return;
    setState(() => _saving = true);
    await _store.addEntry(
      type: _type,
      amountCents: cents,
      categoryId: _type == EntryType.transfer ? '' : _categoryId,
      accountId: _accountId,
      toAccountId: _type == EntryType.transfer ? _toAccountId : '',
      time: _time,
      note: _noteCtrl.text.trim(),
      tags: List<String>.from(_tags),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (close) {
      Navigator.of(context).pop();
      return;
    }
    // 连续记账：金额与备注清空，分类/账户保留，键盘不收
    setState(() {
      _expr = '';
      _noteCtrl.clear();
      _tags.clear();
      _time = DateTime.now();
    });
    AppToast.show(context,
      SnackBar(
        content: Text(LanguageStore.instance.isEnglish
            ? 'Saved · ${entryTypeLabel(_type)} ${L.money(cents)}'
            : '已记一笔 ${entryTypeLabel(_type)} ${L.money(cents)}'),
        duration: const Duration(milliseconds: 1200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.fromShortcut
                  ? tr(context, '记一笔')
                  : (_type == EntryType.expense
                      ? tr(context, '记支出')
                      : (_type == EntryType.income ? tr(context, '记收入') : tr(context, '转账'))),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
            const SizedBox(height: 1),
            Text(
              LanguageStore.instance.isEnglish
                  ? 'To ${tr(context, _store.bookNameOf(_store.activeBookId))}'
                  : '记到 ${_store.bookNameOf(_store.activeBookId)}',
              key: const ValueKey<String>('ledger_edit_book'),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: palette.textTertiary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _canSave && !_saving ? () => _save(close: true) : null,
            child: Text(tr(context, '完成'), style: TextStyle(color: _canSave ? palette.brandBlue : palette.textTertiary)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTypeSwitch(palette),
                  const SizedBox(height: 10),
                  _buildAmount(palette),
                  const SizedBox(height: 12),
                  if (_type != EntryType.transfer) _buildCategories(palette) else _buildTransferAccounts(palette),
                  if (_type != EntryType.transfer) ...[
                    const SizedBox(height: 14),
                    _sectionTitle(palette, tr(context, '账户')),
                    const SizedBox(height: 8),
                    _buildAccountChips(palette),
                  ],
                  const SizedBox(height: 14),
                  _buildMore(palette),
                ],
              ),
            ),
          ),
          LedgerKeypad(
            onKey: _onKey,
            canSave: _canSave,
            saving: _saving,
            onSaveContinue: () => _save(close: false),
            onSaveDone: () => _save(close: true),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(AppPalette palette, String text) => Text(
    text,
    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textTertiary, letterSpacing: 0.4),
  );

  Widget _buildTypeSwitch(AppPalette palette) {
    Widget item(EntryType t, String label) {
      final bool active = _type == t;
      return Expanded(
        child: GestureDetector(
          key: ValueKey<String>('ledger_type_${t.name}'),
          onTap: () {
            setState(() {
              _type = t;
              final List<LedgerCategory> cats = _store.categoriesOf(t);
              if (cats.isNotEmpty && _store.categoryById(_categoryId)?.type != t) {
                _categoryId = cats.first.id;
              }
            });
          },
          child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? palette.brandBlue.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? palette.brandBlue : palette.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        item(EntryType.expense, tr(context, '支出')),
        const SizedBox(width: 8),
        item(EntryType.income, tr(context, '收入')),
        const SizedBox(width: 8),
        item(EntryType.transfer, tr(context, '转账')),
      ],
    );
  }

  Widget _buildAmount(AppPalette palette) {
    final int? cents = _cents;
    final String shown = _expr.isEmpty ? '0' : _expr;
    final double size = shown.length > 13 ? 24 : (shown.length > 9 ? 30 : 38);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            shown,
            key: const ValueKey<String>('ledger_amount_expr'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _expr.contains('+') || _expr.contains('-') || _expr.contains('×') || _expr.contains('÷')
                ? (cents == null ? tr(context, '算式待补全') : '= ${L.money(cents)}')
                : (cents == null
                    ? ''
                    : (LanguageStore.instance.isEnglish
                        ? '${entryTypeLabel(_type)} amount'
                        : '${entryTypeLabel(_type)}金额')),
            key: const ValueKey<String>('ledger_amount_preview'),
            style: TextStyle(fontSize: 12, color: cents == null ? palette.danger : palette.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildCategories(AppPalette palette) {
    final List<LedgerCategory> cats = _store.categoriesOf(_type);
    if (cats.isEmpty) {
      return Text(tr(context, '还没有分类，去「记账设置 → 分类管理」里加一个'), style: TextStyle(fontSize: 13, color: palette.textTertiary));
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int perRow = 5;
        final double w = (constraints.maxWidth - (perRow - 1) * 10) / perRow;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: cats.map((LedgerCategory c) {
            final bool active = c.id == _categoryId;
            return SizedBox(
              width: w,
              child: GestureDetector(
                key: ValueKey<String>('ledger_cat_${c.name}'),
                onTap: () => setState(() => _categoryId = c.id),
                child: Column(
                  children: [
                    Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: Color(c.color).withValues(alpha: active ? 0.22 : 0.10),
                        shape: BoxShape.circle,
                        border: Border.all(color: active ? Color(c.color) : Colors.transparent, width: 1.5),
                      ),
                      child: Icon(ledgerIcon(c.iconKey), size: 22, color: Color(c.color)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(context, c.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? palette.textPrimary : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildAccountChips(AppPalette palette) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _store.sortedAccounts.map((LedgerAccount a) {
          final bool active = a.id == _accountId;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _accountId = a.id),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
                ),
                child: Row(
                  children: [
                    Icon(ledgerIcon(a.iconKey), size: 15, color: active ? palette.brandBlue : palette.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      tr(context, a.name),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? palette.brandBlue : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTransferAccounts(AppPalette palette) {
    Widget row(String label, String selected, ValueChanged<String> onPick) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(label, style: TextStyle(fontSize: 13, color: palette.textSecondary)),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _store.sortedAccounts.map((LedgerAccount a) {
                    final bool active = a.id == selected;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => onPick(a.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: active ? palette.brandBlue : palette.cardStroke),
                          ),
                          child: Text(
                            tr(context, a.name),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                              color: active ? palette.brandBlue : palette.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row(tr(context, '从'), _accountId, (String id) => setState(() => _accountId = id)),
        row(tr(context, '到'), _toAccountId, (String id) => setState(() => _toAccountId = id)),
      ],
    );
  }

  Widget _buildMore(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _moreOpen = !_moreOpen),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Icon(Icons.more_horiz_rounded, size: 18, color: palette.textSecondary),
                  const SizedBox(width: 8),
                  Text(tr(context, '备注 · 时间 · 标签'), style: TextStyle(fontSize: 13, color: palette.textSecondary)),
                  const Spacer(),
                  if (_noteCtrl.text.trim().isNotEmpty || _tags.isNotEmpty)
                    Text(tr(context, '已填'), style: TextStyle(fontSize: 12, color: palette.brandBlue)),
                  const SizedBox(width: 6),
                  Icon(
                    _moreOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 18,
                    color: palette.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (_moreOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.event_rounded, size: 16, color: palette.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        '${_time.year}-${_time.month.toString().padLeft(2, '0')}-${_time.day.toString().padLeft(2, '0')} '
                        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                      ),
                      const Spacer(),
                      TextButton(
                        key: const ValueKey<String>('ledger_pick_time'),
                        onPressed: _pickTime,
                        child: Text(tr(context, '改时间')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _noteCtrl,
                    key: const ValueKey<String>('ledger_note'),
                    style: TextStyle(fontSize: 13, color: palette.textPrimary),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: tr(context, '备注（如「午饭 和同事」）'),
                      hintStyle: TextStyle(fontSize: 13, color: palette.textTertiary),
                      filled: true,
                      fillColor: palette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: palette.cardStroke),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ..._tags.map(
                        (String t) => Chip(
                          label: Text(t, style: const TextStyle(fontSize: 12)),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () => setState(() => _tags.remove(t)),
                        ),
                      ),
                      ActionChip(
                        key: const ValueKey<String>('ledger_add_tag'),
                        avatar: const Icon(Icons.add_rounded, size: 14),
                        label: Text(tr(context, '标签'), style: TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        onPressed: _addTag,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickTime() async {
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _time,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    final TimeOfDay? t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_time));
    if (!mounted) return;
    setState(() {
      _time = DateTime(d.year, d.month, d.day, t?.hour ?? _time.hour, t?.minute ?? _time.minute);
    });
  }

  Future<void> _addTag() async {
    final TextEditingController c = TextEditingController();
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '加标签')),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: tr(ctx, '如「已报销」「待确认」')),
          onSubmitted: (String s) => Navigator.of(ctx).pop(s),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr(ctx, '取消'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr(ctx, '加上'))),
        ],
      ),
    );
    final String tag = (v ?? '').trim();
    if (tag.isEmpty || !mounted) return;
    if (_tags.contains(tag)) return;
    setState(() => _tags.add(tag));
  }
}
