import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/app_toast.dart';
import '../data/calc_defs.dart';
import '../tax_i18n.dart';
import '../data/tax_store.dart';
import '../models/tax_models.dart';
import '../widgets/tax_result_card.dart';
import '../widgets/tax_widgets.dart';
import 'tax_history_page.dart';
import '../../theme/app_theme.dart';
import '../../widgets/simple_sheet.dart';

/// 通用计算页：一套表单驱动 14 个计算器，改动即重算，退页自动存历史
class TaxCalcPage extends StatefulWidget {
  const TaxCalcPage({super.key, required this.calcId, this.initialValues, this.presetNote});

  final String calcId;

  /// 从模板 / 历史回填的参数
  final Map<String, double>? initialValues;

  /// 模板说明，进页顶部提示一次
  final String? presetNote;

  @override
  State<TaxCalcPage> createState() => _TaxCalcPageState();
}

class _TaxCalcPageState extends State<TaxCalcPage> {
  late final CalculatorDef _def;
  late Map<String, double> _values;
  final Map<String, TextEditingController> _controllers = {};

  CalcResult? _result;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _def = calculatorById(widget.calcId);
    _values = Map<String, double>.from(_def.initialValues);
    if (widget.initialValues != null) {
      _values.addAll(widget.initialValues!);
    }
    for (final CalcField f in _def.fields) {
      _controllers[f.key] = TextEditingController(text: _textFor(f, _values[f.key] ?? 0));
    }
    _recompute();
    if (widget.presetNote != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppToast.show(context,
          SnackBar(
            content: Text(widget.presetNote!),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _textFor(CalcField f, double v) {
    if (f.kind == CalcFieldKind.percent) {
      if (v == 0) return '';
      final double pct = v * 100;
      final String s = pct.toStringAsFixed(2);
      return s.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    if (f.kind == CalcFieldKind.count) {
      return v == 0 ? '' : Fmt.count(v);
    }
    if (f.kind == CalcFieldKind.money) {
      if (v == 0) return '';
      final String s = v.toStringAsFixed(2);
      return s.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return '';
  }

  void _recompute() {
    try {
      _result = _def.compute(CalcInput(Map<String, double>.from(_values)));
    } catch (error) {
      debugPrint('[tax] ${_def.id} 计算失败：$error');
      _result = CalcResult(headline: taxTr('无法计算'), headlineValue: 0, notes: [taxIsEn ? 'Inputs are outside the calculable range; check them.' : '参数超出可计算范围，请检查输入。'], summary: '');
    }
  }

  bool get _hasInput {
    for (final CalcField f in _def.fields) {
      if (f.kind == CalcFieldKind.money || f.kind == CalcFieldKind.percent) {
        if ((_values[f.key] ?? 0) != 0) return true;
      }
    }
    return false;
  }

  Future<void> _save({bool toast = true}) async {
    final CalcResult? r = _result;
    if (r == null || !_hasInput) {
      if (toast) _toast(taxTr('还没有填参数，先填一个数再存'));
      return;
    }
    final TaxRecord record = TaxRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      calcId: _def.id,
      calcName: _def.name,
      values: Map<String, double>.from(_values),
      headline: r.headline,
      headlineText: r.headlineText,
      summary: r.summary,
      createdAt: DateTime.now(),
    );
    await TaxStore.instance.addRecord(record);
    if (!mounted) return;
    setState(() => _saved = true);
    if (toast) _toast(taxTr('已存入历史'));
  }

  void _toast(String text) {
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  void _copy() {
    final CalcResult? r = _result;
    if (r == null) return;
    final StringBuffer buf = StringBuffer('${r.headline}${taxIsEn ? ': ' : '：'}${r.headlineText}');
    for (final CalcLine line in r.lines) {
      buf.write('\n${taxTr(line.label)}${taxIsEn ? ': ' : '：'}${line.text}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    _toast(taxTr('结果已复制'));
  }

  void _reset() {
    setState(() {
      _values = Map<String, double>.from(_def.initialValues);
      for (final CalcField f in _def.fields) {
        _controllers[f.key]?.text = _textFor(f, _values[f.key] ?? 0);
      }
      _saved = false;
      _recompute();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool favorite = TaxStore.instance.favoriteCalcs.value.contains(_def.id);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop && !_saved && _hasInput) {
          _save(toast: false);
        }
      },
      child: Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(palette, favorite),
              _buildSummary(palette),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TaxSectionHeader(
                        title: taxTr('输入参数'),
                        subtitle: taxTr('改动即重算，不用点计算按钮'),
                        trailing: TextButton(
                          onPressed: _reset,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: palette.textSecondary,
                          ),
                          child: Text(taxTr('重置'), style: const TextStyle(fontSize: 12.5)),
                        ),
                      ),
                      ..._buildFieldGroups(palette),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶部固定摘要条：输入时始终能看到当前结果，明细点开再看
  Widget _buildSummary(AppPalette palette) {
    final CalcResult? r = _result;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.cardStroke)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(taxTr(r?.headline ?? '结果'), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                    const SizedBox(height: 1),
                    Text(
                      r?.headlineText ?? '¥0.00',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _copy,
                tooltip: taxTr('复制结果'),
                icon: Icon(Icons.copy_rounded, size: 18, color: palette.textSecondary),
                constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                padding: EdgeInsets.zero,
              ),
              TextButton.icon(
                onPressed: _openDetails,
                icon: Icon(Icons.receipt_long_rounded, size: 16, color: palette.brandBlueDark),
                label: Text(
                  taxTr('明细'),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: palette.brandBlueDark),
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          if (r?.warning != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: Text(
                r!.warning!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: palette.danger),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openDetails() async {
    final CalcResult? r = _result;
    if (r == null) return;
    await showAppSheet<void>(
      context,
      title: taxTr('计算明细'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: TaxResultCard(
            result: r,
            onCopy: _copy,
            onSave: _saved
                ? null
                : () async {
                    await _save();
                    if (mounted) Navigator.of(context).maybePop();
                  },
            saved: _saved,
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(AppPalette palette, bool favorite) {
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
              taxTr(_def.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
          ),
          IconButton(
            onPressed: () async {
              await TaxStore.instance.toggleFavoriteCalc(_def.id);
              setState(() {});
            },
            tooltip: favorite ? taxTr('取消常用') : taxTr('设为常用'),
            icon: Icon(
              favorite ? Icons.star_rounded : Icons.star_border_rounded,
              size: 22,
              color: favorite ? palette.brandBlue : palette.textTertiary,
            ),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/tax/history'),
                builder: (_) => const TaxHistoryPage(),
              ),
            ),
            tooltip: taxTr('历史记录'),
            icon: Icon(Icons.history_rounded, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  List<Widget> _buildFieldGroups(AppPalette palette) {
    final Map<String, List<CalcField>> groups = {};
    for (final CalcField f in _def.fields) {
      final bool visible = f.visibleWhen?.call(_values) ?? true;
      if (!visible) continue;
      groups.putIfAbsent(f.group, () => []).add(f);
    }
    final List<Widget> out = [];
    groups.forEach((String group, List<CalcField> fields) {
      out.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TaxCard(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Text(taxTr(group), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                ),
                for (int i = 0; i < fields.length; i++) ...[
                  _buildField(palette, fields[i]),
                  if (i != fields.length - 1) Container(height: 1, color: palette.cardStroke),
                ],
              ],
            ),
          ),
        ),
      );
    });
    return out;
  }

  Widget _buildField(AppPalette palette, CalcField f) {
    switch (f.kind) {
      case CalcFieldKind.choice:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                taxTr(f.label),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final CalcChoice c in f.choices ?? const <CalcChoice>[]) _buildChoiceChip(palette, f, c),
                ],
              ),
            ],
          ),
        );
      case CalcFieldKind.toggle:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(taxTr(f.label), style: TextStyle(fontSize: 14, color: palette.textPrimary)),
              ),
              Switch.adaptive(
                value: (_values[f.key] ?? 0) != 0,
                activeTrackColor: palette.brandBlue,
                onChanged: (bool v) {
                  setState(() {
                    _values[f.key] = v ? 1 : 0;
                    _saved = false;
                    _recompute();
                  });
                },
              ),
            ],
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(taxTr(f.label), style: TextStyle(fontSize: 14, color: palette.textPrimary)),
                    if (f.hint != null && f.hint!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(taxTr(f.hint!), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: TaxNumberField(
                  key: ValueKey<String>('tax_field_${f.key}'),
                  controller: _controllers[f.key]!,
                  suffix: f.kind == CalcFieldKind.percent ? '%' : (f.unit == null ? null : taxTr(f.unit!)),
                  onChanged: (String text) {
                    final double parsed = Fmt.parse(text);
                    setState(() {
                      _values[f.key] = f.kind == CalcFieldKind.percent ? parsed / 100 : parsed;
                      _saved = false;
                      _recompute();
                    });
                  },
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildChoiceChip(AppPalette palette, CalcField f, CalcChoice c) {
    final bool selected = (_values[f.key] ?? 0) == c.value;
    return InkWell(
      onTap: () {
        setState(() {
          _values[f.key] = c.value;
          _saved = false;
          _recompute();
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? palette.brandBlue.withValues(alpha: 0.55) : palette.cardStroke),
        ),
        child: Text(
          taxTr(c.label),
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
