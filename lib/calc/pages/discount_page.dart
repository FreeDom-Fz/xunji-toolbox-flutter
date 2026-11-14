import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../engine/discount_engine.dart';

/// 折扣与比价：折扣 / 满减 / 第二件半价 / 多件折扣，以及不同规格的单位价对比
class DiscountPage extends StatefulWidget {
  const DiscountPage({super.key});

  @override
  State<DiscountPage> createState() => _DiscountPageState();
}

class _DiscountPageState extends State<DiscountPage> {
  static const List<String> _units = <String>['克', '毫升', '个', '片', '包'];

  bool _compare = false;
  PromoMode _mode = PromoMode.discount;
  String _unit = '克';

  final TextEditingController _priceCtrl = TextEditingController(text: '99');
  final TextEditingController _percentCtrl = TextEditingController(text: '85');
  final TextEditingController _thresholdCtrl = TextEditingController(text: '200');
  final TextEditingController _minusCtrl = TextEditingController(text: '30');
  final TextEditingController _qtyCtrl = TextEditingController(text: '2');

  final TextEditingController _priceACtrl = TextEditingController(text: '29.9');
  final TextEditingController _sizeACtrl = TextEditingController(text: '500');
  final TextEditingController _priceBCtrl = TextEditingController(text: '45.9');
  final TextEditingController _sizeBCtrl = TextEditingController(text: '750');

  PromoResult _promo = const PromoResult(listTotal: 0, pay: 0, saved: 0, qty: 1, effectiveRate: 0);
  UnitCompareResult _unitResult = const UnitCompareResult(
    unitPriceA: 0,
    unitPriceB: 0,
    cheaper: '无法比较',
    diffPercent: 0,
    unit: '克',
  );

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _priceCtrl,
      _percentCtrl,
      _thresholdCtrl,
      _minusCtrl,
      _qtyCtrl,
      _priceACtrl,
      _sizeACtrl,
      _priceBCtrl,
      _sizeBCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _percent => Fmt.parse(_percentCtrl.text) / 100;

  void _recompute() {
    _promo = computePromo(
      price: Fmt.parse(_priceCtrl.text),
      mode: _mode,
      qty: Fmt.parse(_qtyCtrl.text).round(),
      percent: _percent,
      threshold: Fmt.parse(_thresholdCtrl.text),
      minus: Fmt.parse(_minusCtrl.text),
    );
    _unitResult = computeUnitCompare(
      priceA: Fmt.parse(_priceACtrl.text),
      sizeA: Fmt.parse(_sizeACtrl.text),
      priceB: Fmt.parse(_priceBCtrl.text),
      sizeB: Fmt.parse(_sizeBCtrl.text),
      unit: _unit,
    );
  }

  void _update() {
    setState(_recompute);
  }

  void _copy(String text, String toast) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult get _promoResult {
    final PromoResult r = _promo;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine('原价合计', r.listTotal),
      CalcLine('优惠金额', r.saved, emphasis: true),
      CalcLine('折扣率（${(r.effectiveRate * 10).toStringAsFixed(1)} 折）', r.effectiveRate, kind: CalcFieldKind.percent),
      if (r.qty > 1) CalcLine('单件均价', r.pay / r.qty, note: '共 ${r.qty} 件'),
    ];
    return CalcResult(
      headline: '实付金额',
      headlineValue: r.pay,
      lines: lines,
      summary: '省 ${Fmt.money(r.saved)} · ${(r.effectiveRate * 10).toStringAsFixed(1)} 折',
      warning: r.warning,
      notes: const <String>['按单笔订单、同款商品计算，不叠加优惠券、不跨店。'],
    );
  }

  /// 单位价通常小于 1 元，两位小数会糊成一个数，这里按需给四位
  String _unitPrice(double v) => '¥${Fmt.number(v, decimals: v.abs() < 1 ? 4 : 2)} / ${_unitResult.unit}';

  CalcResult get _compareResult {
    final UnitCompareResult r = _unitResult;
    final bool invalid = r.warning != null;
    final double low = r.unitPriceA < r.unitPriceB ? r.unitPriceA : r.unitPriceB;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine('A 每${r.unit}单价', r.unitPriceA, textOverride: _unitPrice(r.unitPriceA)),
      CalcLine('B 每${r.unit}单价', r.unitPriceB, textOverride: _unitPrice(r.unitPriceB)),
      if (!invalid) CalcLine(r.cheaper == 'A' ? 'B 比 A 贵' : 'A 比 B 贵', r.diffPercent, kind: CalcFieldKind.percent),
    ];
    String? note;
    if (!invalid && r.cheaper != '相同') {
      final double sizeA = Fmt.parse(_sizeACtrl.text);
      final double sizeB = Fmt.parse(_sizeBCtrl.text);
      final double priceB = Fmt.parse(_priceBCtrl.text);
      final double priceA = Fmt.parse(_priceACtrl.text);
      final String cheaperPrice = r.cheaper == 'A' ? 'A' : 'B';
      final double saveAtB = r.cheaper == 'A' ? priceB - r.unitPriceA * sizeB : priceA - r.unitPriceB * sizeA;
      final double biggerSize = r.cheaper == 'A' ? sizeB : sizeA;
      final double gap = (r.unitPriceA - r.unitPriceB).abs();
      note =
          '$cheaperPrice 更划算：每${r.unit}便宜 ${Fmt.money(gap, decimals: gap < 1 ? 4 : 2)}。'
          '若按它的单价买 ${Fmt.number(biggerSize, decimals: biggerSize == biggerSize.roundToDouble() ? 0 : 2)}'
          '${r.unit} 的规格，只需 '
          '${Fmt.money(r.cheaper == 'A' ? r.unitPriceA * sizeB : r.unitPriceB * sizeA)}，'
          '能省 ${Fmt.money(saveAtB < 0 ? 0 : saveAtB)}。';
    } else if (r.cheaper == '相同') {
      note = '两边单位价一样，按包装大小、口味或保质期挑就行。';
    }
    final List<String> notes = <String>['规格按商品标注的净含量算；买赠、赠品不计入规格。'];
    if (note != null) notes.insert(0, note);
    return CalcResult(
      headline: '更低的每${r.unit}单价',
      headlineValue: invalid ? 0 : low,
      headlineTextOverride: invalid ? '—' : _unitPrice(low),
      lines: lines,
      notes: notes,
      summary: invalid ? '' : (r.cheaper == '相同' ? '单位价相同' : '${r.cheaper} 更便宜'),
      warning: r.warning,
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
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildModeSwitch(palette),
                    if (_compare) ..._buildCompare(palette) else ..._buildPromo(palette),
                    const SizedBox(height: 18),
                    Text(
                      '口径：优惠按单笔订单、同款商品计算，不叠加优惠券、不跨店、不含平台补贴；'
                      '第二件半价按「两件 1.5 件价」折算，奇数件最后一件按原价。\n'
                      '单位价按商品标注净含量算，赠品不计入规格。',
                      style: TextStyle(fontSize: 11, height: 1.65, color: palette.textTertiary),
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '折扣与比价',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text('折扣 · 满减 · 第二件半价 · 单位价', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildModeSwitch(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          _chip(
            palette,
            key: const ValueKey<String>('discount_page_mode_promo'),
            label: '算优惠',
            selected: !_compare,
            onTap: () => setState(() => _compare = false),
          ),
          const SizedBox(width: 8),
          _chip(
            palette,
            key: const ValueKey<String>('discount_page_mode_compare'),
            label: '比单位价',
            selected: _compare,
            onTap: () => setState(() => _compare = true),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPromo(AppPalette palette) {
    final double price = Fmt.parse(_priceCtrl.text);
    return <Widget>[
      const TaxSectionHeader(title: '优惠方式'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_discount'),
            label: '直接打折',
            selected: _mode == PromoMode.discount,
            onTap: () {
              _mode = PromoMode.discount;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_threshold'),
            label: '满减',
            selected: _mode == PromoMode.thresholdReduce,
            onTap: () {
              _mode = PromoMode.thresholdReduce;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_secondHalf'),
            label: '第二件半价',
            selected: _mode == PromoMode.secondHalf,
            onTap: () {
              _mode = PromoMode.secondHalf;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_bulk'),
            label: '多件折扣',
            selected: _mode == PromoMode.bulkDiscount,
            onTap: () {
              _mode = PromoMode.bulkDiscount;
              _update();
            },
          ),
        ],
      ),
      const TaxSectionHeader(title: '价格与条件'),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _row(
              palette,
              fieldKey: 'discount_field_price',
              label: '商品原价',
              hint: '单件价格',
              controller: _priceCtrl,
              suffix: '元',
            ),
            _divider(palette),
            if (_mode == PromoMode.discount || _mode == PromoMode.bulkDiscount) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_percent',
                label: '折扣力度',
                hint: '8.5 折就填 85',
                controller: _percentCtrl,
                suffix: '%',
              ),
              _divider(palette),
            ],
            if (_mode == PromoMode.thresholdReduce) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_threshold',
                label: '满多少',
                hint: '满减门槛',
                controller: _thresholdCtrl,
                suffix: '元',
              ),
              _divider(palette),
              _row(
                palette,
                fieldKey: 'discount_field_minus',
                label: '减多少',
                hint: '达到门槛后立减',
                controller: _minusCtrl,
                suffix: '元',
              ),
              _divider(palette),
            ],
            if (_mode == PromoMode.secondHalf || _mode == PromoMode.bulkDiscount) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_qty',
                label: '买几件',
                hint: _mode == PromoMode.secondHalf ? '第二件半价，奇数件最后一件原价' : '统一按上面的折扣',
                controller: _qtyCtrl,
                suffix: '件',
              ),
              _divider(palette),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _mode == PromoMode.discount
                    ? '单件原价 ¥${Fmt.number(price)}，按 ${Fmt.parse(_percentCtrl.text)}% 折算'
                    : _mode == PromoMode.thresholdReduce
                    ? '满 ¥${Fmt.parse(_thresholdCtrl.text)} 减 ¥${Fmt.parse(_minusCtrl.text)}，按单笔订单判断'
                    : _mode == PromoMode.secondHalf
                    ? '同款两件按 1.5 件计价'
                    : '买多件统一打折，均价会显示在结果里',
                style: TextStyle(fontSize: 11, color: palette.textTertiary),
              ),
            ),
          ],
        ),
      ),
      const TaxSectionHeader(title: '算下来'),
      TaxResultCard(
        result: _promoResult,
        onCopy: () => _copy(
          '实付 ${Fmt.money(_promo.pay)}，原价 ${Fmt.money(_promo.listTotal)}，'
              '省 ${Fmt.money(_promo.saved)}（${(_promo.effectiveRate * 10).toStringAsFixed(1)} 折）',
          '结果已复制',
        ),
      ),
    ];
  }

  List<Widget> _buildCompare(AppPalette palette) {
    return <Widget>[
      const TaxSectionHeader(title: '两种规格', subtitle: '填价格和净含量，自动换算成同一单位'),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _row(
              palette,
              fieldKey: 'compare_field_priceA',
              label: '商品 A 价格',
              hint: 'A 的售价',
              controller: _priceACtrl,
              suffix: '元',
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_sizeA',
              label: '商品 A 规格',
              hint: '净含量，如 500',
              controller: _sizeACtrl,
              suffix: _unit,
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_priceB',
              label: '商品 B 价格',
              hint: 'B 的售价',
              controller: _priceBCtrl,
              suffix: '元',
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_sizeB',
              label: '商品 B 规格',
              hint: '净含量，如 750',
              controller: _sizeBCtrl,
              suffix: _unit,
            ),
            _divider(palette),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '按什么单位比',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String u in _units)
                        _chip(
                          palette,
                          key: ValueKey<String>('compare_unit_$u'),
                          label: '每$u',
                          selected: _unit == u,
                          onTap: () {
                            _unit = u;
                            _update();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const TaxSectionHeader(title: '哪个更划算'),
      TaxResultCard(
        result: _compareResult,
        compact: true,
        onCopy: () {
          final String unit = _unitResult.unit;
          final String cheaper = _unitResult.warning == null ? '，${_unitResult.cheaper} 更便宜' : '';
          _copy(
            'A：¥${Fmt.number(_unitResult.unitPriceA, decimals: 4)}/$unit，'
                'B：¥${Fmt.number(_unitResult.unitPriceB, decimals: 4)}/$unit$cheaper',
            '结果已复制',
          );
        },
      ),
    ];
  }

  Widget _row(
    AppPalette palette, {
    required String fieldKey,
    required String label,
    required TextEditingController controller,
    String? hint,
    String? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                if (hint != null && hint.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(hint, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: TaxNumberField(
              key: ValueKey<String>(fieldKey),
              controller: controller,
              suffix: suffix,
              onChanged: (_) => _update(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppPalette palette) => Container(height: 1, color: palette.cardStroke);

  Widget _chip(
    AppPalette palette, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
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
}
