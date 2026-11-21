import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_result_card.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/unit_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 单位换算：长度 / 面积 / 重量 / 体积 / 温度 / 速度 / 存储
class UnitPage extends StatefulWidget {
  const UnitPage({super.key});

  @override
  State<UnitPage> createState() => _UnitPageState();
}

class _UnitPageState extends State<UnitPage> {
  int _categoryIndex = 0;
  String _from = '米';
  String _to = '厘米';
  final TextEditingController _valueCtrl = TextEditingController(text: '1');

  UnitCategory get _category => kUnitCategories[_categoryIndex];

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  double get _value => Fmt.parse(_valueCtrl.text);

  double get _converted => convertUnit(category: _category, value: _value, from: _from, to: _to) ?? 0;

  void _switchCategory(int index) {
    setState(() {
      _categoryIndex = index;
      _from = _category.units.first.label;
      _to = _category.units.length > 1 ? _category.units[1].label : _category.units.first.label;
    });
  }

  String _fmtNum(double v) {
    if (v.isNaN || v.isInfinite) return '—';
    if (v == 0) return '0';
    final double abs = v.abs();
    if (abs < 0.000001) return v.toStringAsExponential(2);
    if (abs >= 10000) return v.toStringAsFixed(2);
    // 0.00001 这类小数用定点写法更直观（对照表里写 1.0000e-5 看不出量级）
    String s = v.toStringAsFixed(abs < 1 ? 8 : 6);
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
    return s;
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  CalcResult get _calcResult {
    final List<MapEntry<String, double>> all = convertAll(category: _category, value: _value, from: _from);
    return CalcResult(
      headline: _s('换算结果', 'Converted'),
      headlineValue: _converted,
      headlineTextOverride: '${_fmtNum(_converted)} ${unitLabel(_to)}',
      lines: <CalcLine>[
        for (final MapEntry<String, double> e in all)
          CalcLine(
            unitLabel(e.key),
            e.value,
            textOverride: _fmtNum(e.value),
            emphasis: e.key == _to,
            note: e.key == _from ? _s('输入单位', 'Input unit') : null,
          ),
      ],
      steps: <String>[
        if (!_category.temperature)
          _s(
            '1 $_from = ${_fmtNum(_category.unitNamed(_from).factor)} ${_category.baseLabel}，'
                '1 $_to = ${_fmtNum(_category.unitNamed(_to).factor)} ${_category.baseLabel}',
            '1 ${unitLabel(_from)} = ${_fmtNum(_category.unitNamed(_from).factor)} ${unitLabel(_category.baseLabel)}; '
                '1 ${unitLabel(_to)} = ${_fmtNum(_category.unitNamed(_to).factor)} ${unitLabel(_category.baseLabel)}',
          ),
        '${_fmtNum(_value)} ${unitLabel(_from)} = ${_fmtNum(_converted)} ${unitLabel(_to)}',
      ],
      notes: <String>[
        _s(
          '换算倍率按国际通用定义，1 斤 = 500 克、1 亩 = 666.67 平方米、1 英里 = 1.609344 千米。',
          'Factors follow standard definitions: 1 jin = 500 g, 1 mu = 666.67 m², 1 mile = 1.609344 km.',
        ),
        _s(
          '存储按 1024 进制（1 GB = 1024 MB），硬盘厂商常按 1000 进制标容量，会显示得小一些。',
          'Storage uses powers of 1024 (1 GB = 1024 MB); drive makers usually quote 1000-based sizes, so the value looks smaller.',
        ),
      ],
      summary: '${_fmtNum(_value)} ${unitLabel(_from)} = ${_fmtNum(_converted)} ${unitLabel(_to)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildTopBar(palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TaxSectionHeader(title: _s('换算种类', 'Category')),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (int i = 0; i < kUnitCategories.length; i++)
                          _chip(
                            palette,
                            key: ValueKey<String>('unit_category_${kUnitCategories[i].name}'),
                            label: unitLabel(kUnitCategories[i].name),
                            selected: _categoryIndex == i,
                            onTap: () => _switchCategory(i),
                          ),
                      ],
                    ),
                    TaxSectionHeader(title: _s('数值与单位', 'Value and units')),
                    TaxCard(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _row(palette, 'unit_field_value', _s('数值', 'Value'), _s('要换算的数字', 'The number to convert'), _valueCtrl),
                          _divider(palette),
                          _unitRow(palette, 'unit_from', _s('从', 'From'), _from, (String v) {
                            setState(() => _from = v);
                          }),
                          _divider(palette),
                          _unitRow(palette, 'unit_to', _s('换成', 'To'), _to, (String v) {
                            setState(() => _to = v);
                          }),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey<String>('unit_swap'),
                          onPressed: () {
                            setState(() {
                              final String tmp = _from;
                              _from = _to;
                              _to = tmp;
                            });
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: palette.brandBlueDark,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: Text(_s('交换单位', 'Swap units'), style: const TextStyle(fontSize: 13)),
                        ),
                      ),
                    ),
                    TaxSectionHeader(title: _s('换算结果', 'Result')),
                    TaxResultCard(
                      key: const ValueKey<String>('unit_result'),
                      result: _calcResult,
                      onCopy: () {
                        _copy('${_fmtNum(_value)} ${unitLabel(_from)} = ${_fmtNum(_converted)} ${unitLabel(_to)}');
                      },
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
        children: <Widget>[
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
              children: <Widget>[
                Text(
                  _s('单位换算', 'Unit converter'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('长度 · 面积 · 重量 · 体积 · 温度 · 速度 · 存储', 'Length · area · weight · volume · temperature · speed · storage'),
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

  Widget _row(AppPalette palette, String fieldKey, String label, String hint, TextEditingController controller) {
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
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _unitRow(AppPalette palette, String fieldKey, String label, String current, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: palette.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.cardStroke),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: ValueKey<String>(fieldKey),
                  value: current,
                  isExpanded: true,
                  isDense: true,
                  icon: Icon(Icons.expand_more_rounded, size: 18, color: palette.textTertiary),
                  style: TextStyle(fontSize: 14, color: palette.textPrimary),
                  dropdownColor: palette.surface,
                  items: <DropdownMenuItem<String>>[
                    for (final UnitDef u in _category.units)
                      DropdownMenuItem<String>(
                        value: u.label,
                        child: Text(
                          unitLabel(u.label),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: palette.textPrimary),
                        ),
                      ),
                  ],
                  onChanged: (String? v) {
                    if (v != null) onChanged(v);
                  },
                ),
              ),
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
