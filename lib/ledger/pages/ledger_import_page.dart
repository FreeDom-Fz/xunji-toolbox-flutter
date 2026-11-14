import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/transfer_service.dart';
import '../../theme/app_theme.dart';
import '../data/bill_import.dart';
import '../data/bill_models.dart';
import '../data/bill_parser.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';

/// 账单导入：选文件 → 解析 → 预览对账 → 确认写入
///
/// 这一页只做一件事：把微信导出的账单变成流水，并且在写入前用账单自带的汇总
/// 对一遍账（总笔数、收入、支出、中性四项），对不上就不让盲目导入。
class LedgerImportPage extends StatefulWidget {
  const LedgerImportPage({super.key});

  @override
  State<LedgerImportPage> createState() => _LedgerImportPageState();
}

class _LedgerImportPageState extends State<LedgerImportPage> {
  final LedgerStore _store = LedgerStore.instance;

  BillPlan? _plan;
  String _fileName = '';
  String _error = '';
  bool _busy = false;
  BillApplyResult? _result;

  static const int _maxBytes = 20 * 1024 * 1024;

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final Map<String, String>? picked = await TransferService.pickDocument();
      if (picked == null) {
        setState(() => _busy = false);
        return;
      }
      final String path = picked['path'] ?? '';
      final String name = picked['name'] ?? '账单文件';
      if (path.isEmpty) {
        setState(() {
          _busy = false;
          _error = '没拿到文件路径';
        });
        return;
      }
      final File file = File(path);
      if (!file.existsSync()) {
        setState(() {
          _busy = false;
          _error = '文件已经不可读了，重新选一次';
        });
        return;
      }
      if (file.lengthSync() > _maxBytes) {
        setState(() {
          _busy = false;
          _error = '文件超过 20MB，不支持这么大的账单';
        });
        return;
      }
      if (!name.toLowerCase().endsWith('.xlsx')) {
        setState(() {
          _busy = false;
          _error = '目前只认微信导出的 .xlsx 账单；这个是「$name」';
        });
        return;
      }
      final BillDoc doc = BillParser.parseXlsx(await file.readAsBytes(), fileName: name);
      final BillPlan plan = BillImporter.plan(doc, _store);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _fileName = name;
        _plan = plan;
        _result = null;
      });
    } on BillParseException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '解析失败：$e';
      });
    }
  }

  Future<void> _apply() async {
    final BillPlan? plan = _plan;
    if (plan == null || _busy) return;
    setState(() => _busy = true);
    try {
      final BillApplyResult r = await BillImporter.apply(plan, _store);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = r;
        _plan = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '写入失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(backgroundColor: palette.surface, elevation: 0, title: const Text('导入账单')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          _intro(palette),
          if (_error.isNotEmpty) _errorCard(palette),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: palette.brandBlue)),
            ),
          if (_result != null) _resultCard(palette, _result!),
          if (_plan != null) ..._planCards(palette, _plan!),
        ],
      ),
    );
  }

  Widget _intro(AppPalette palette) {
    final String bookName = _store.bookNameOf(_store.activeBookId);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.receipt_long_rounded, size: 18, color: palette.brandBlue),
              const SizedBox(width: 8),
              Text(
                '微信支付账单（.xlsx）',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '微信 → 我 → 服务 → 钱包 → 账单 → 常见问题 → 下载账单 → 用于个人对账，'
            '填邮箱后会收到一个 xlsx，把它传到手机再在这里选。',
            style: TextStyle(fontSize: 12, height: 1.6, color: palette.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            '流水会记到当前账本「$bookName」；重复导入同一份账单时按交易单号跳过，不会重复记账。',
            style: TextStyle(fontSize: 11.5, height: 1.6, color: palette.textTertiary),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey<String>('ledger_import_pick'),
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: Text(_plan == null ? '选择账单文件' : '换一份账单'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(AppPalette palette) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 16, color: palette.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_error, style: TextStyle(fontSize: 12.5, height: 1.5, color: palette.danger)),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(AppPalette palette, BillApplyResult r) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.brandBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '导入完成',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            '写入 ${r.inserted} 笔，跳过重复 ${r.skipped} 笔'
            '${r.createdAccounts.isEmpty ? '' : '；新建账户：${r.createdAccounts.join('、')}'}',
            style: TextStyle(fontSize: 12.5, height: 1.6, color: palette.textSecondary),
          ),
          const SizedBox(height: 6),
          Text('账本里的流水已经按日期排好，回上一页就能看到。', style: TextStyle(fontSize: 11.5, color: palette.textTertiary)),
        ],
      ),
    );
  }

  List<Widget> _planCards(AppPalette palette, BillPlan plan) {
    final BillDoc doc = plan.doc;
    final List<BillReconcile> check = plan.reconcile;
    final String range = (doc.beginAt != null && doc.endAt != null)
        ? '${_date(doc.beginAt!)} ~ ${_date(doc.endAt!)}'
        : '时间范围未识别';

    final Map<String, int> byCategory = <String, int>{};
    for (final BillDraft d in plan.drafts) {
      if (d.type != EntryType.expense) continue;
      byCategory[d.categoryId] = (byCategory[d.categoryId] ?? 0) + d.amountCents;
    }
    final List<MapEntry<String, int>> cats = byCategory.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value));

    return <Widget>[
      _section(palette, '文件', <Widget>[
        _kv(palette, '文件', _fileName.isEmpty ? doc.fileName : _fileName),
        _kv(palette, '时间范围', range),
        if (doc.nickname.isNotEmpty) _kv(palette, '账单昵称', doc.nickname),
        _kv(palette, '目标账本', _store.bookNameOf(_store.activeBookId)),
      ]),
      if (check.isNotEmpty)
        _section(palette, plan.reconciled ? '对账：与账单自带汇总一致' : '对账：有差异，先看清楚再导', <Widget>[
          for (final BillReconcile c in check) _checkRow(palette, c),
        ], warn: !plan.reconciled),
      _section(palette, '将要写入', <Widget>[
        _kv(palette, '支出', '${plan.countOf(EntryType.expense)} 笔 · ${L.money(plan.centsOf(EntryType.expense))}'),
        _kv(palette, '收入', '${plan.countOf(EntryType.income)} 笔 · ${L.money(plan.centsOf(EntryType.income))}'),
        _kv(
          palette,
          '中性（提现 / 充值）',
          '${plan.countOf(EntryType.transfer)} 笔 · ${L.money(plan.centsOf(EntryType.transfer))}',
        ),
        if (plan.existing.isNotEmpty) _kv(palette, '已导入过、跳过', '${plan.existing.length} 笔'),
        if (plan.refundPairs > 0) _kv(palette, '退款配对', '${plan.refundPairs} 组 · 涉及支出 ${L.money(plan.refundedCents)}'),
        if (plan.ruledCount > 0) _kv(palette, '按记住的规则分好', '${plan.ruledCount} 笔'),
        _kv(palette, '合计新增', '${plan.pendingCount} 笔'),
      ]),
      if (cats.isNotEmpty)
        _section(palette, '支出分类预览', <Widget>[
          for (final MapEntry<String, int> e in cats.take(8)) _kv(palette, _categoryName(e.key), L.money(e.value)),
        ]),
      if (plan.warnings.isNotEmpty)
        _section(palette, '提示（不影响导入）', <Widget>[
          for (final String w in plan.warnings) _warnLine(palette, w),
        ], warn: true),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey<String>('ledger_import_apply'),
            onPressed: _busy || plan.pendingCount == 0 ? null : _apply,
            child: Text(plan.pendingCount == 0 ? '没有新流水可导入' : '确认导入 ${plan.pendingCount} 笔'),
          ),
        ),
      ),
    ];
  }

  String _categoryName(String id) {
    if (id.isEmpty) return '转账';
    return _store.categoryById(id)?.name ?? '未分类';
  }

  Widget _section(AppPalette palette, String title, List<Widget> children, {bool warn = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warn ? palette.danger : palette.textTertiary,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ],
    );
  }

  Widget _kv(AppPalette palette, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 132,
            child: Text(k, style: TextStyle(fontSize: 12, color: palette.textTertiary)),
          ),
          Expanded(
            child: Text(v, style: TextStyle(fontSize: 12.5, height: 1.5, color: palette.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _checkRow(AppPalette palette, BillReconcile c) {
    final String expected = c.isMoney ? L.money(c.expected) : '${c.expected}';
    final String actual = c.isMoney ? L.money(c.actual) : '${c.actual}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Icon(
            c.ok ? Icons.check_circle_rounded : Icons.error_rounded,
            size: 15,
            color: c.ok ? const Color(kIncomeColor) : palette.danger,
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 62,
            child: Text(c.label, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
          ),
          Expanded(
            child: Text(
              c.ok ? expected : '账单 $expected / 读取 $actual',
              style: TextStyle(fontSize: 12.5, color: c.ok ? palette.textPrimary : palette.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _warnLine(AppPalette palette, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 14, color: palette.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.textTertiary)),
          ),
        ],
      ),
    );
  }

  String _date(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}
