import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/calc_defs.dart';
import '../data/tax_store.dart';
import '../models/tax_models.dart';
import '../rules/tax_rules.dart';
import '../widgets/tax_widgets.dart';
import 'tax_calc_page.dart';
import 'tax_history_page.dart';

/// 税务与利润入口页：旗舰计算 + 常用 + 场景模板 + 全部计算器 + 最近记录
class TaxPage extends StatefulWidget {
  const TaxPage({super.key});

  @override
  State<TaxPage> createState() => _TaxPageState();
}

class _TaxPageState extends State<TaxPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TaxStore.instance.load();
      if (!mounted) return;
      if (!TaxStore.instance.disclaimerOk.value) {
        _showDisclaimer();
      }
    });
  }

  Future<void> _showDisclaimer() async {
    final AppPalette palette = paletteOf(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text('免责声明', style: dialogTitleStyle(palette)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(TaxPolicy.disclaimer, style: dialogBodyStyle(palette)),
            const SizedBox(height: 12),
            Text('本模块全部数据只保存在本机，不上传、不联网。', style: TextStyle(fontSize: 12.5, height: 1.5, color: palette.textTertiary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: dialogActionStyle(palette),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await TaxStore.instance.markDisclaimerOk();
    }
  }

  void _openCalc(String calcId, {Map<String, double>? values, String? note}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/tax/calc'),
        builder: (_) => TaxCalcPage(calcId: calcId, initialValues: values, presetNote: note),
      ),
    );
  }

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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildFlagship(palette),
                    _buildFavorites(palette),
                    TaxSectionHeader(title: '场景模板', subtitle: '一键带入税率与参数，改成自己的数就行'),
                    _buildPresets(palette),
                    for (final CalcCategory category in [
                      CalcCategory.tax,
                      CalcCategory.profit,
                      CalcCategory.reverse,
                    ]) ...[
                      TaxSectionHeader(title: _categoryTitle(category), subtitle: _categoryHint(category)),
                      _buildCategoryList(palette, category),
                    ],
                    _buildRecent(palette),
                    const SizedBox(height: 20),
                    Text(
                      '政策口径 ${TaxPolicy.version}（适用 ${TaxPolicy.effectiveFrom} ~ ${TaxPolicy.effectiveTo}）\n'
                      '${TaxPolicy.disclaimer}\n'
                      '所有计算记录、备注、账本只保存在本机。',
                      style: TextStyle(fontSize: 11, height: 1.6, color: palette.textTertiary),
                    ),
                  ],
                ),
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
            tooltip: '返回',
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: Text(
              '税务与利润',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/tax/history'),
                builder: (_) => const TaxHistoryPage(),
              ),
            ),
            tooltip: '历史记录',
            icon: Icon(Icons.history_rounded, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  String _categoryTitle(CalcCategory c) {
    switch (c) {
      case CalcCategory.flagship:
        return '旗舰';
      case CalcCategory.tax:
        return '税种计算';
      case CalcCategory.profit:
        return '利润与经营';
      case CalcCategory.reverse:
        return '反向测算';
    }
  }

  String _categoryHint(CalcCategory c) {
    switch (c) {
      case CalcCategory.flagship:
        return '';
      case CalcCategory.tax:
        return '增值税 / 附加 / 所得税 / 个税（按月·全年）/ 印花税';
      case CalcCategory.profit:
        return '利润拆解、保本点、方案对比';
      case CalcCategory.reverse:
        return '从想要的结果倒推条件';
    }
  }

  Widget _buildFlagship(AppPalette palette) {
    final CalculatorDef def = calculatorById('comprehensive');
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x0F111827), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _openCalc(def.id),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.cardStroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(14)),
                  child: Icon(Icons.receipt_long_rounded, size: 26, color: palette.brandBlueDark),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '综合税费',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text('增值税 + 附加 + 所得税，一路算到净利润', style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: palette.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFavorites(AppPalette palette) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: TaxStore.instance.favoriteCalcs,
      builder: (context, ids, _) {
        if (ids.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TaxSectionHeader(title: '常用'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final String id in ids)
                  InkWell(
                    onTap: () => _openCalc(id),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: palette.iconTileBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.cardStroke),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(taxIcon(calculatorById(id).iconKey), size: 15, color: palette.brandBlueDark),
                          const SizedBox(width: 6),
                          Text(
                            calculatorById(id).name,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildPresets(AppPalette palette) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final TaxPreset preset in kPresets)
              SizedBox(
                width: itemWidth,
                child: TaxCard(
                  onTap: () => _openCalc(preset.calcId, values: preset.values, note: preset.note),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(taxIcon(preset.iconKey), size: 20, color: palette.brandBlueDark),
                      const SizedBox(height: 8),
                      Text(
                        preset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        preset.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryList(AppPalette palette, CalcCategory category) {
    final List<CalculatorDef> defs = kCalculators.where((CalculatorDef c) => c.category == category).toList();
    if (defs.isEmpty) return const SizedBox.shrink();
    return ValueListenableBuilder<List<String>>(
      valueListenable: TaxStore.instance.favoriteCalcs,
      builder: (context, favorites, _) {
        return TaxCard(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
          child: Column(
            children: [
              for (int i = 0; i < defs.length; i++)
                TaxCalcTile(
                  iconKey: defs[i].iconKey,
                  name: defs[i].name,
                  subtitle: defs[i].subtitle,
                  favorite: favorites.contains(defs[i].id),
                  onTap: () => _openCalc(defs[i].id),
                  onToggleFavorite: () => TaxStore.instance.toggleFavoriteCalc(defs[i].id),
                  showDivider: i != defs.length - 1,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecent(AppPalette palette) {
    return ValueListenableBuilder<List<TaxRecord>>(
      valueListenable: TaxStore.instance.records,
      builder: (context, records, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TaxSectionHeader(
              title: '最近记录',
              subtitle: records.isEmpty ? '算过一次就会留在这里' : '共 ${records.length} 条，点开可回填参数',
              trailing: records.isEmpty
                  ? null
                  : TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/tax/history'),
                          builder: (_) => const TaxHistoryPage(),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: palette.brandBlueDark,
                      ),
                      child: const Text('全部', style: TextStyle(fontSize: 12.5)),
                    ),
            ),
            if (records.isEmpty)
              TaxCard(
                color: palette.surfaceContainer,
                child: Row(
                  children: [
                    Icon(Icons.history_rounded, size: 18, color: palette.textTertiary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '还没有记录。任意计算填了参数，退出时自动保存。',
                        style: TextStyle(fontSize: 12.5, height: 1.5, color: palette.textSecondary),
                      ),
                    ),
                  ],
                ),
              )
            else
              TaxCard(
                padding: const EdgeInsets.fromLTRB(0, 2, 0, 2),
                child: Column(
                  children: [
                    for (int i = 0; i < records.length && i < 3; i++)
                      InkWell(
                        onTap: () => _openCalc(
                          records[i].calcId,
                          values: records[i].values,
                          note: records[i].note.isEmpty ? null : '回填：${records[i].note}',
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      records[i].calcName,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${taxTime(records[i].createdAt)}　${records[i].ledger}',
                                      style: TextStyle(fontSize: 11, color: palette.textTertiary),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                records[i].headlineText,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right, size: 16, color: palette.textTertiary),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
