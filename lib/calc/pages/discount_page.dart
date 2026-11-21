import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/discount_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 比价单位的显示名；存储值保持原样，供键名与口径使用
String _unitLabel(String unit) {
  if (!_en) return unit;
  return switch (unit) {
    '克' => 'g',
    '毫升' => 'ml',
    '个' => 'piece',
    '片' => 'tablet',
    '包' => 'pack',
    _ => unit,
  };
}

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
      unit: _unitLabel(_unit),
    );
  }

  void _update() {
    setState(_recompute);
  }

  void _copy(String text, String toast) {
    Clipboard.setData(ClipboardData(text: text));
    AppToast.show(context,
      SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult get _promoResult {
    final PromoResult r = _promo;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine(_s('原价合计', 'List total'), r.listTotal),
      CalcLine(_s('优惠金额', 'Amount saved'), r.saved, emphasis: true),
      CalcLine(
        _en
            ? 'Discount rate (${(100 - r.effectiveRate * 100).toStringAsFixed(1)}% off)'
            : '折扣率（${(r.effectiveRate * 10).toStringAsFixed(1)} 折）',
        r.effectiveRate,
        kind: CalcFieldKind.percent,
      ),
      if (r.qty > 1)
        CalcLine(_s('单件均价', 'Average per item'), r.pay / r.qty, note: _s('共 ${r.qty} 件', '${r.qty} items')),
    ];
    return CalcResult(
      headline: _s('实付金额', 'You pay'),
      headlineValue: r.pay,
      lines: lines,
      summary: _s(
        '省 ${Fmt.money(r.saved)} · ${(r.effectiveRate * 10).toStringAsFixed(1)} 折',
        'Saves ${Fmt.money(r.saved)} · ${(100 - r.effectiveRate * 100).toStringAsFixed(1)}% off',
      ),
      warning: r.warning,
      notes: <String>[_s('按单笔订单、同款商品计算，不叠加优惠券、不跨店。', 'Calculated for one order of the same item; coupons and cross-store offers are not stacked.')],
    );
  }

  /// 单位价通常小于 1 元，两位小数会糊成一个数，这里按需给四位
  String _unitPrice(double v) => '¥${Fmt.number(v, decimals: v.abs() < 1 ? 4 : 2)} / ${_unitResult.unit}';

  CalcResult get _compareResult {
    final UnitCompareResult r = _unitResult;
    final bool invalid = r.warning != null;
    final double low = r.unitPriceA < r.unitPriceB ? r.unitPriceA : r.unitPriceB;
    final List<CalcLine> lines = <CalcLine>[
      CalcLine(_s('A 每${r.unit}单价', 'A price per ${r.unit}'), r.unitPriceA, textOverride: _unitPrice(r.unitPriceA)),
      CalcLine(_s('B 每${r.unit}单价', 'B price per ${r.unit}'), r.unitPriceB, textOverride: _unitPrice(r.unitPriceB)),
      if (!invalid)
        CalcLine(
          r.cheaper == 'A' ? _s('B 比 A 贵', 'B costs more than A') : _s('A 比 B 贵', 'A costs more than B'),
          r.diffPercent,
          kind: CalcFieldKind.percent,
        ),
    ];
    String? note;
    final bool same = r.cheaper == (_en ? 'Same' : '相同');
    if (!invalid && !same) {
      final double sizeA = Fmt.parse(_sizeACtrl.text);
      final double sizeB = Fmt.parse(_sizeBCtrl.text);
      final double priceB = Fmt.parse(_priceBCtrl.text);
      final double priceA = Fmt.parse(_priceACtrl.text);
      final String cheaperPrice = r.cheaper == 'A' ? 'A' : 'B';
      final double saveAtB = r.cheaper == 'A' ? priceB - r.unitPriceA * sizeB : priceA - r.unitPriceB * sizeA;
      final double biggerSize = r.cheaper == 'A' ? sizeB : sizeA;
      final double gap = (r.unitPriceA - r.unitPriceB).abs();
      final String bigSizeText =
          Fmt.number(biggerSize, decimals: biggerSize == biggerSize.roundToDouble() ? 0 : 2);
      note = _en
          ? '$cheaperPrice is the better buy: ${Fmt.money(gap, decimals: gap < 1 ? 4 : 2)} cheaper per ${r.unit}. '
              'Buying $bigSizeText ${r.unit} at that rate costs '
              '${Fmt.money(r.cheaper == 'A' ? r.unitPriceA * sizeB : r.unitPriceB * sizeA)}, '
              'saving ${Fmt.money(saveAtB < 0 ? 0 : saveAtB)}.'
          : '$cheaperPrice 更划算：每${r.unit}便宜 ${Fmt.money(gap, decimals: gap < 1 ? 4 : 2)}。'
              '若按它的单价买 $bigSizeText'
              '${r.unit} 的规格，只需 '
              '${Fmt.money(r.cheaper == 'A' ? r.unitPriceA * sizeB : r.unitPriceB * sizeA)}，'
              '能省 ${Fmt.money(saveAtB < 0 ? 0 : saveAtB)}。';
    } else if (same) {
      note = _s('两边单位价一样，按包装大小、口味或保质期挑就行。', 'Both cost the same per unit; choose by pack size, flavour or shelf life.');
    }
    final List<String> notes = <String>[_s('规格按商品标注的净含量算；买赠、赠品不计入规格。', 'Sizes use the net content on the label; gifts and bonuses do not count.')];
    if (note != null) notes.insert(0, note);
    return CalcResult(
      headline: _s('更低的每${r.unit}单价', 'Lower price per ${r.unit}'),
      headlineValue: invalid ? 0 : low,
      headlineTextOverride: invalid ? '—' : _unitPrice(low),
      lines: lines,
      notes: notes,
      summary: invalid ? '' : (same ? _s('单位价相同', 'Same unit price') : _s('${r.cheaper} 更便宜', '${r.cheaper} is cheaper')),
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
            tooltip: _s('返回', 'Back'),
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
                  _s('折扣与比价', 'Discounts'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('折扣 · 满减 · 第二件半价 · 单位价', 'Discount · spend-and-save · half-price second item · unit price'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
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
            label: _s('算优惠', 'Discounts'),
            selected: !_compare,
            onTap: () => setState(() => _compare = false),
          ),
          const SizedBox(width: 8),
          _chip(
            palette,
            key: const ValueKey<String>('discount_page_mode_compare'),
            label: _s('比单位价', 'Price per unit'),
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
      TaxSectionHeader(title: _s('优惠方式', 'Offer type')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_discount'),
            label: _s('直接打折', 'Percentage off'),
            selected: _mode == PromoMode.discount,
            onTap: () {
              _mode = PromoMode.discount;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_threshold'),
            label: _s('满减', 'Spend and save'),
            selected: _mode == PromoMode.thresholdReduce,
            onTap: () {
              _mode = PromoMode.thresholdReduce;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_secondHalf'),
            label: _s('第二件半价', 'Half-price second item'),
            selected: _mode == PromoMode.secondHalf,
            onTap: () {
              _mode = PromoMode.secondHalf;
              _update();
            },
          ),
          _chip(
            palette,
            key: const ValueKey<String>('discount_mode_bulk'),
            label: _s('多件折扣', 'Multi-item discount'),
            selected: _mode == PromoMode.bulkDiscount,
            onTap: () {
              _mode = PromoMode.bulkDiscount;
              _update();
            },
          ),
        ],
      ),
      TaxSectionHeader(title: _s('价格与条件', 'Price and conditions')),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _row(
              palette,
              fieldKey: 'discount_field_price',
              label: _s('商品原价', 'Original price'),
              hint: _s('单件价格', 'Price per item'),
              controller: _priceCtrl,
              suffix: _s('元', 'CNY'),
            ),
            _divider(palette),
            if (_mode == PromoMode.discount || _mode == PromoMode.bulkDiscount) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_percent',
                label: _s('折扣力度', 'Discount rate'),
                hint: _s('8.5 折就填 85', 'For 15% off enter 85'),
                controller: _percentCtrl,
                suffix: '%',
              ),
              _divider(palette),
            ],
            if (_mode == PromoMode.thresholdReduce) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_threshold',
                label: _s('满多少', 'Spend at least'),
                hint: _s('满减门槛', 'Spend-and-save threshold'),
                controller: _thresholdCtrl,
                suffix: _s('元', 'CNY'),
              ),
              _divider(palette),
              _row(
                palette,
                fieldKey: 'discount_field_minus',
                label: _s('减多少', 'Deduct'),
                hint: _s('达到门槛后立减', 'Taken off once the threshold is met'),
                controller: _minusCtrl,
                suffix: _s('元', 'CNY'),
              ),
              _divider(palette),
            ],
            if (_mode == PromoMode.secondHalf || _mode == PromoMode.bulkDiscount) ...<Widget>[
              _row(
                palette,
                fieldKey: 'discount_field_qty',
                label: _s('买几件', 'Quantity'),
                hint: _mode == PromoMode.secondHalf
                    ? _s('第二件半价，奇数件最后一件原价', 'Second item half price; with an odd count the last one is full price')
                    : _s('统一按上面的折扣', 'All items use the discount above'),
                controller: _qtyCtrl,
                suffix: _s('件', 'pcs'),
              ),
              _divider(palette),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _mode == PromoMode.discount
                    ? (_en
                        ? 'List price ¥${Fmt.number(price)} per item, discounted by ${Fmt.parse(_percentCtrl.text)}%'
                        : '单件原价 ¥${Fmt.number(price)}，按 ${Fmt.parse(_percentCtrl.text)}% 折算')
                    : _mode == PromoMode.thresholdReduce
                    ? (_en
                        ? 'Spend ¥${Fmt.parse(_thresholdCtrl.text)}, save ¥${Fmt.parse(_minusCtrl.text)}, judged on a single order'
                        : '满 ¥${Fmt.parse(_thresholdCtrl.text)} 减 ¥${Fmt.parse(_minusCtrl.text)}，按单笔订单判断')
                    : _mode == PromoMode.secondHalf
                    ? _s('同款两件按 1.5 件计价', 'Two of the same item are billed as 1.5')
                    : _s('买多件统一打折，均价会显示在结果里', 'One discount for all items; the average appears in the results'),
                style: TextStyle(fontSize: 11, color: palette.textTertiary),
              ),
            ),
          ],
        ),
      ),
      TaxSectionHeader(title: _s('算下来', 'Results')),
      TaxResultCard(
        result: _promoResult,
        onCopy: () => _copy(
          _s(
            '实付 ${Fmt.money(_promo.pay)}，原价 ${Fmt.money(_promo.listTotal)}，'
                '省 ${Fmt.money(_promo.saved)}（${(_promo.effectiveRate * 10).toStringAsFixed(1)} 折）',
            'Pay ${Fmt.money(_promo.pay)}, list ${Fmt.money(_promo.listTotal)}, '
                'saved ${Fmt.money(_promo.saved)} (${(100 - _promo.effectiveRate * 100).toStringAsFixed(1)}% off)',
          ),
          _s('结果已复制', 'Result copied'),
        ),
      ),
    ];
  }

  List<Widget> _buildCompare(AppPalette palette) {
    return <Widget>[
      TaxSectionHeader(
        title: _s('两种规格', 'Two sizes'),
        subtitle: _s('填价格和净含量，自动换算成同一单位', 'Enter price and net content; both are converted to the same unit'),
      ),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _row(
              palette,
              fieldKey: 'compare_field_priceA',
              label: _s('商品 A 价格', 'Item A price'),
              hint: _s('A 的售价', 'What A sells for'),
              controller: _priceACtrl,
              suffix: _s('元', 'CNY'),
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_sizeA',
              label: _s('商品 A 规格', 'Item A size'),
              hint: _s('净含量，如 500', 'Net content, e.g. 500'),
              controller: _sizeACtrl,
              suffix: _unitLabel(_unit),
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_priceB',
              label: _s('商品 B 价格', 'Item B price'),
              hint: _s('B 的售价', 'What B sells for'),
              controller: _priceBCtrl,
              suffix: _s('元', 'CNY'),
            ),
            _divider(palette),
            _row(
              palette,
              fieldKey: 'compare_field_sizeB',
              label: _s('商品 B 规格', 'Item B size'),
              hint: _s('净含量，如 750', 'Net content, e.g. 750'),
              controller: _sizeBCtrl,
              suffix: _unitLabel(_unit),
            ),
            _divider(palette),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _s('按什么单位比', 'Compare by unit'),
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
                          label: _s('每$u', 'Per ${_unitLabel(u)}'),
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
      TaxSectionHeader(title: _s('哪个更划算', 'Which is better value')),
      TaxResultCard(
        result: _compareResult,
        compact: true,
        onCopy: () {
          final String unit = _unitResult.unit;
          final String cheaperText = _unitResult.warning == null
              ? (_en
                  ? ', ${_unitResult.cheaper == 'Same' ? 'same price' : '${_unitResult.cheaper} is cheaper'}'
                  : '，${_unitResult.cheaper} 更便宜')
              : '';
          _copy(
            _s(
              'A：¥${Fmt.number(_unitResult.unitPriceA, decimals: 4)}/$unit，'
                  'B：¥${Fmt.number(_unitResult.unitPriceB, decimals: 4)}/$unit$cheaperText',
              'A: ¥${Fmt.number(_unitResult.unitPriceA, decimals: 4)}/$unit, '
                  'B: ¥${Fmt.number(_unitResult.unitPriceB, decimals: 4)}/$unit$cheaperText',
            ),
            _s('结果已复制', 'Result copied'),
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
