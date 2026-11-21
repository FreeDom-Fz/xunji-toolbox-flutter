import 'package:flutter/material.dart';

import '../../services/share_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/simple_sheet.dart';
import '../data/tax_export.dart';
import '../tax_i18n.dart';
import '../data/tax_store.dart';
import '../widgets/tax_widgets.dart';
import 'tax_calc_page.dart';

/// 历史记录：按账本筛选、加备注、回填参数、导出
class TaxHistoryPage extends StatefulWidget {
  const TaxHistoryPage({super.key});

  @override
  State<TaxHistoryPage> createState() => _TaxHistoryPageState();
}

class _TaxHistoryPageState extends State<TaxHistoryPage> {
  String _ledgerFilter = '';

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(palette),
            Expanded(
              child: ValueListenableBuilder<List<TaxRecord>>(
                valueListenable: TaxStore.instance.records,
                builder: (context, records, _) {
                  if (records.isEmpty) {
                    return _buildEmpty(palette);
                  }
                  final List<TaxRecord> filtered = _ledgerFilter.isEmpty
                      ? records
                      : records.where((TaxRecord r) => r.ledger == _ledgerFilter).toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLedgerFilter(palette),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => _buildRecordCard(palette, filtered[index]),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(AppPalette palette) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: taxTr('返回'),
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: Text(
              taxTr('历史记录'),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
          ),
          IconButton(
            onPressed: _openExportSheet,
            tooltip: taxTr('导出'),
            icon: Icon(Icons.ios_share_rounded, size: 21, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildEmpty(AppPalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_rounded, size: 44, color: palette.textTertiary),
            const SizedBox(height: 12),
            Text(taxTr('还没有计算记录'), style: TextStyle(fontSize: 15, color: palette.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _buildLedgerFilter(AppPalette palette) {
    final List<String> ledgers = TaxStore.instance.ledgers.value;
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          _chip(palette, taxTr('全部'), _ledgerFilter.isEmpty, () => setState(() => _ledgerFilter = '')),
          for (final String l in ledgers) ...[
            const SizedBox(width: 8),
            _chip(palette, taxTr(l), _ledgerFilter == l, () => setState(() => _ledgerFilter = l)),
          ],
        ],
      ),
    );
  }

  Widget _chip(AppPalette palette, String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? palette.brandBlue.withValues(alpha: 0.55) : palette.cardStroke),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.brandBlueDark : palette.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildRecordCard(AppPalette palette, TaxRecord record) {
    return TaxCard(
      onTap: () => _openRecordSheet(record),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  taxTr(record.calcName),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                record.headlineText,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${taxTime(record.createdAt)}　${taxTr(record.ledger)}',
            style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
          ),
          if (record.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              record.note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.4, color: palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openRecordSheet(TaxRecord record) async {
    final AppPalette palette = paletteOf(context);
    await showAppSheet<void>(
      context,
      title: '${taxTr(record.calcName)}　${record.headlineText}',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: Text(
            '${taxTime(record.createdAt)}　${taxTr(record.ledger)}${record.note.isEmpty ? '' : (taxIsEn ? '\nNote: ${record.note}' : '\n备注：${record.note}')}',
            style: TextStyle(fontSize: 12, height: 1.5, color: palette.textTertiary),
          ),
        ),
        SheetGap(),
        SheetRow(
          title: taxTr('回填参数重新计算'),
          subtitle: taxTr('带入这条记录的原始输入'),
          onTap: () {
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/tax/calc'),
                builder: (_) => TaxCalcPage(calcId: record.calcId, initialValues: record.values),
              ),
            );
          },
        ),
        SheetRow(
          title: taxTr('改备注'),
          subtitle: record.note.isEmpty
            ? taxTr('给这条记录加个说明')
            : '${taxTr('当前：')}${record.note}',
          showChevron: false,
          onTap: () {
            Navigator.of(context).pop();
            _editNote(record);
          },
        ),
        SheetRow(
          title: taxTr('归到账本'),
          subtitle: taxTr(record.ledger),
          onTap: () {
            Navigator.of(context).pop();
            _chooseLedger(record);
          },
        ),
        SheetRow(
          title: taxTr('分享这一条'),
          subtitle: taxTr('带算式与政策提示的纯文本'),
          showChevron: false,
          onTap: () async {
            Navigator.of(context).pop();
            final bool ok = await ShareService.shareText(title: taxIsEn ? 'Xunji-Tax-Calculation' : '寻烬-税务计算', text: TaxExport.buildText([record]));
            if (!ok && mounted) _toast(taxTr('分享面板没起来'));
          },
        ),
        SheetRow(
          title: taxTr('删除这条记录'),
          showChevron: false,
          danger: true,
          onTap: () {
            Navigator.of(context).pop();
            _deleteRecord(record);
          },
        ),
      ],
    );
  }

  Future<void> _editNote(TaxRecord record) async {
    final TextEditingController controller = TextEditingController(text: record.note);
    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(taxTr('备注'), style: dialogTitleStyle(paletteOf(dialogContext))),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          cursorColor: paletteOf(dialogContext).brandBlue,
          decoration: InputDecoration(hintText: taxTr('例如：双十一预售订单测算'), border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(taxTr('取消'))),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()), child: Text(taxTr('保存'))),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await TaxStore.instance.updateRecord(record.id, note: result);
  }

  Future<void> _chooseLedger(TaxRecord record) async {
    final AppPalette palette = paletteOf(context);
    await showAppSheet<void>(
      context,
      title: taxTr('归到账本'),
      children: [
        for (final String l in TaxStore.instance.ledgers.value)
          SheetRow(
            title: l,
            checked: l == record.ledger,
            showChevron: false,
            onTap: () {
              Navigator.of(context).pop();
              TaxStore.instance.updateRecord(record.id, ledger: l);
            },
          ),
        SheetGap(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _newLedger(record);
            },
            icon: Icon(Icons.add_rounded, size: 18, color: palette.brandBlueDark),
            label: Text(taxTr('新建账本'), style: TextStyle(fontSize: 13.5, color: palette.brandBlueDark)),
          ),
        ),
      ],
    );
  }

  Future<void> _newLedger(TaxRecord record) async {
    final TextEditingController controller = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(taxTr('新建账本'), style: dialogTitleStyle(paletteOf(dialogContext))),
        content: TextField(
          controller: controller,
          autofocus: true,
          cursorColor: paletteOf(dialogContext).brandBlue,
          decoration: InputDecoration(hintText: taxTr('例如：门店 A / 项目 B'), border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(taxTr('取消'))),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()), child: Text(taxTr('创建'))),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    await TaxStore.instance.addLedger(name);
    await TaxStore.instance.updateRecord(record.id, ledger: name);
  }

  Future<void> _deleteRecord(TaxRecord record) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(taxTr('删除这条记录？'), style: dialogTitleStyle(paletteOf(dialogContext))),
        content: Text('${taxTr(record.calcName)}　${record.headlineText}', style: dialogBodyStyle(paletteOf(dialogContext))),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(taxTr('取消'))),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: dialogActionStyle(paletteOf(dialogContext), color: paletteOf(dialogContext).danger),
            child: Text(taxTr('删除')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await TaxStore.instance.deleteRecord(record.id);
    }
  }

  Future<void> _openExportSheet() async {
    final List<TaxRecord> records = TaxStore.instance.records.value;
    final AppPalette palette = paletteOf(context);
    if (records.isEmpty) {
      _toast(taxTr('还没有记录可导出'));
      return;
    }
    await showAppSheet<void>(
      context,
      title: taxIsEn
          ? 'Export ${records.length} ${records.length == 1 ? 'record' : 'records'}'
          : '导出 ${records.length} 条记录',
      children: [
        SheetRow(
          title: taxTr('导出 CSV（Excel / WPS 可打开）'),
          subtitle: taxTr('长表格式：时间 / 计算器 / 账本 / 备注 / 项目 / 数值'),
          showChevron: false,
          onTap: () async {
            Navigator.of(context).pop();
            final String? path = await TaxExport.shareCsv(records);
            if (mounted) _toast(path == null ? taxTr('导出失败，分享面板没起来') : taxTr('已生成 CSV，选择接收位置'));
          },
        ),
        SheetRow(
          title: taxTr('导出纯文本明细'),
          subtitle: taxTr('含算式与政策提示，方便核对'),
          showChevron: false,
          onTap: () async {
            Navigator.of(context).pop();
            final String? path = await TaxExport.shareTxt(records);
            if (mounted) _toast(path == null ? taxTr('导出失败，分享面板没起来') : taxTr('已生成文本，选择接收位置'));
          },
        ),
        SheetGap(),
        SheetRow(
          title: taxTr('清空全部记录'),
          danger: true,
          showChevron: false,
          onTap: () {
            Navigator.of(context).pop();
            _clearAll();
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(taxTr('数据只存在本机，导出由你自己选目标'), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
        ),
      ],
    );
  }

  Future<void> _clearAll() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(taxTr('清空全部记录？'), style: dialogTitleStyle(paletteOf(dialogContext))),
        content: Text(taxTr('清空后无法恢复，收藏的计算器与账本不受影响。'), style: dialogBodyStyle(paletteOf(dialogContext))),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(taxTr('取消'))),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: dialogActionStyle(paletteOf(dialogContext), color: paletteOf(dialogContext).danger),
            child: Text(taxTr('清空')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await TaxStore.instance.clearRecords();
    }
  }

  void _toast(String text) {
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }
}
