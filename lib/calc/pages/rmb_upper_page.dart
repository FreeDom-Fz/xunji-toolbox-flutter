import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../tax/models/tax_models.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../engine/rmb_upper.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 人民币大写：数字 ⇄ 大写，填单、开票、写收据时互相核对
class RmbUpperPage extends StatefulWidget {
  const RmbUpperPage({super.key});

  @override
  State<RmbUpperPage> createState() => _RmbUpperPageState();
}

class _RmbUpperPageState extends State<RmbUpperPage> {
  static const List<double> _quickAmounts = <double>[1000, 5000, 10000, 50000];

  bool _toUpper = true;
  final TextEditingController _numberCtrl = TextEditingController(text: '1234.56');
  final TextEditingController _textCtrl = TextEditingController();

  String _upper = '';
  String? _upperError;
  double? _parsed;
  String? _parseError;

  @override
  void initState() {
    super.initState();
    _convertNumber();
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _convertNumber() {
    final String raw = _numberCtrl.text.replaceAll('¥', '').replaceAll('￥', '').replaceAll(',', '').replaceAll(' ', '');
    if (raw.isEmpty || raw == '-') {
      setState(() {
        _upper = '';
        _upperError = null;
      });
      return;
    }
    final double? value = double.tryParse(raw);
    if (value == null) {
      setState(() {
        _upper = '';
        _upperError = _s('只能输入数字，可带小数点', 'Numbers only; a decimal point is allowed');
      });
      return;
    }
    try {
      setState(() {
        _upper = _en ? toRmbWords(value) : toRmbUpper(value);
        _upperError = null;
      });
    } on ArgumentError catch (e) {
      setState(() {
        _upper = '';
        _upperError = _en
            ? (e.message.toString().contains('不是有效') ? 'Not a valid number' : 'Amount is out of range')
            : e.message.toString();
      });
    }
  }

  void _convertText() {
    final RmbParseResult result = parseRmbUpper(_textCtrl.text);
    double? value = result.value;
    if (value == null && _en) {
      value = parseRmbWordsEn(_textCtrl.text);
    }
    setState(() {
      if (value != null) {
        _parsed = value;
        _parseError = null;
      } else {
        _parsed = null;
        _parseError = _en
            ? _s('这串金额读不出来，可填数字、英文读法或中文大写', 'Cannot read this amount; enter a number, English words or Chinese uppercase')
            : result.error;
      }
    });
  }

  void _copy(String text, String toast) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    AppToast.show(context,
      SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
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
                    if (_toUpper) ..._buildForward(palette) else ..._buildReverse(palette),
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
                  _s('人民币大写', 'RMB in words'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text(
                  _s('数字 ⇄ 大写 · 填单、开票、写收据', 'Number ⇄ words · forms, invoices, receipts'),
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
          _modeChip(
            palette,
            key: const ValueKey<String>('rmb_mode_upper'),
            label: _s('数字 → 大写', 'Number → words'),
            selected: _toUpper,
            onTap: () => setState(() => _toUpper = true),
          ),
          const SizedBox(width: 8),
          _modeChip(
            palette,
            key: const ValueKey<String>('rmb_mode_number'),
            label: _s('大写 → 数字', 'Words → number'),
            selected: !_toUpper,
            onTap: () => setState(() => _toUpper = false),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildForward(AppPalette palette) {
    return <Widget>[
      TaxSectionHeader(
        title: _s('金额', 'Amount'),
        subtitle: _s('输入数字，自动转成标准大写', 'Enter a number to get the standard wording'),
      ),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '¥',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: palette.textSecondary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey<String>('rmb_field_amount'),
                controller: _numberCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                cursorColor: palette.brandBlue,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: palette.textPrimary,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '0.00',
                  hintStyle: TextStyle(fontSize: 24, color: palette.textTertiary),
                ),
                onChanged: (_) => _convertNumber(),
              ),
            ),
            if (_numberCtrl.text.isNotEmpty)
              IconButton(
                onPressed: () {
                  _numberCtrl.text = '';
                  _convertNumber();
                },
                tooltip: _s('清空', 'Clear'),
                icon: Icon(Icons.close_rounded, size: 18, color: palette.textTertiary),
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                padding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final double v in _quickAmounts)
              InkWell(
                key: ValueKey<String>('rmb_quick_${v.toInt()}'),
                onTap: () {
                  _numberCtrl.text = v.toStringAsFixed(0);
                  _convertNumber();
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.cardStroke),
                  ),
                  child: Text(
                    '¥${Fmt.number(v, decimals: 0)}',
                    style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                  ),
                ),
              ),
          ],
        ),
      ),
      TaxSectionHeader(title: _s('大写金额', 'Amount in words')),
      _resultCard(palette),
      if (_upperError == null && _upper.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _en
                ? 'Digits ¥${Fmt.number(_parsedAmount(), decimals: 2)}${_hasMoreThanTwoDecimals() ? ' · rounded to cents' : ''}'
                : '小写 ¥${Fmt.number(_parsedAmount(), decimals: 2)}'
                    '${_hasMoreThanTwoDecimals() ? ' · 已按分四舍五入' : ''}',
            style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
          ),
        ),
    ];
  }

  double _parsedAmount() {
    final String raw = _numberCtrl.text.replaceAll(RegExp(r'[¥￥,\s]'), '');
    return double.tryParse(raw) ?? 0;
  }

  bool _hasMoreThanTwoDecimals() {
    final String raw = _numberCtrl.text.replaceAll(RegExp(r'[¥￥,\s]'), '');
    final int dot = raw.indexOf('.');
    return dot >= 0 && raw.length - dot - 1 > 2;
  }

  List<Widget> _buildReverse(AppPalette palette) {
    return <Widget>[
      TaxSectionHeader(
        title: _s('大写金额', 'Amount in words'),
        subtitle: _s('粘进来或照着敲，自动读回数字', 'Paste or type it, and the number is read back'),
      ),
      TaxCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: TextField(
          key: const ValueKey<String>('rmb_field_text'),
          controller: _textCtrl,
          keyboardType: TextInputType.text,
          cursorColor: palette.brandBlue,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.5, color: palette.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: _s('如 壹佰贰拾叁元肆角伍分', 'e.g. 壹佰贰拾叁元肆角伍分 or 1234.56'),
            hintStyle: TextStyle(fontSize: 16, color: palette.textTertiary),
          ),
          onChanged: (_) => _convertText(),
        ),
      ),
      TaxSectionHeader(title: _s('数字金额', 'Amount in digits')),
      _parseResultCard(palette),
    ];
  }

  Widget _resultCard(AppPalette palette) {
    final String text = _upperError ?? (_upper.isEmpty ? _s('输入金额后这里显示大写', 'The wording appears here once you enter an amount') : _upper);
    final bool isError = _upperError != null;
    return TaxCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isError ? _s('无法转换', 'Cannot convert') : _s('大写', 'In words'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  key: const ValueKey<String>('rmb_result'),
                  style: TextStyle(
                    fontSize: isError ? 14 : 20,
                    height: 1.55,
                    fontWeight: isError ? FontWeight.w500 : FontWeight.w700,
                    letterSpacing: 0.4,
                    color: isError ? palette.danger : palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (!isError && _upper.isNotEmpty)
            IconButton(
              onPressed: () => _copy(_upper, _s('大写已复制', 'Wording copied')),
              tooltip: _s('复制大写', 'Copy wording'),
              icon: Icon(Icons.copy_rounded, size: 18, color: palette.textSecondary),
              constraints: const BoxConstraints.tightFor(width: 38, height: 38),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }

  Widget _parseResultCard(AppPalette palette) {
    final String? error = _parseError;
    final double? value = _parsed;
    final String display = error ?? (value == null ? _s('输入大写后这里显示数字', 'The number appears here once you enter the wording') : Fmt.money(value));
    return TaxCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error != null ? _s('无法识别', 'Not recognised') : _s('小写', 'In digits'),
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
                const SizedBox(height: 3),
                Text(
                  display,
                  key: const ValueKey<String>('rmb_parse_result'),
                  style: TextStyle(
                    fontSize: error != null ? 14 : 26,
                    height: 1.5,
                    fontWeight: error != null ? FontWeight.w500 : FontWeight.w700,
                    letterSpacing: error != null ? 0 : -0.3,
                    color: error != null ? palette.danger : palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (error == null && value != null)
            IconButton(
              onPressed: () => _copy(value.toStringAsFixed(2), _s('数字已复制', 'Number copied')),
              tooltip: _s('复制数字', 'Copy number'),
              icon: Icon(Icons.copy_rounded, size: 18, color: palette.textSecondary),
              constraints: const BoxConstraints.tightFor(width: 38, height: 38),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }

  Widget _modeChip(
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
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.brandBlueDark : palette.textSecondary,
          ),
        ),
      ),
    );
  }
}
