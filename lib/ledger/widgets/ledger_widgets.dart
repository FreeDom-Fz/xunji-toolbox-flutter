import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/ledger_models.dart';
import '../../theme/app_theme.dart' show AppPalette, paletteOf;
import '../../i18n/tr.dart';
import '../../i18n/app_language.dart';

/// 记账模块共用的小部件：数字键盘、饼图、趋势折线、金额文本

class LedgerKeypad extends StatelessWidget {
  const LedgerKeypad({
    super.key,
    required this.onKey,
    required this.onSaveContinue,
    required this.onSaveDone,
    required this.canSave,
    this.saving = false,
  });

  final void Function(String key) onKey;
  final VoidCallback onSaveContinue;
  final VoidCallback onSaveDone;
  final bool canSave;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    Widget key(String text, {Color? fg, VoidCallback? onTap, Widget? child, Key? keyId}) {
      return Expanded(
        child: SizedBox(
          height: 54,
          child: Material(
            color: palette.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: keyId,
              borderRadius: BorderRadius.circular(12),
              onTap: onTap ?? () => onKey(text),
              child: Center(
                child:
                    child ??
                    Text(
                      text,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: fg ?? palette.textPrimary),
                    ),
              ),
            ),
          ),
        ),
      );
    }

    Widget gap() => const SizedBox(width: 8);

    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom * 0.4),
      color: palette.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              key('7'),
              gap(),
              key('8'),
              gap(),
              key('9'),
              gap(),
              key(
                '⌫',
                keyId: const ValueKey<String>('kpad_del'),
                child: const Icon(Icons.backspace_outlined, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              key('4'),
              gap(),
              key('5'),
              gap(),
              key('6'),
              gap(),
              key('+', fg: palette.brandBlue),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              key('1'),
              gap(),
              key('2'),
              gap(),
              key('3'),
              gap(),
              key('-', fg: palette.brandBlue),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              key('.'),
              gap(),
              key('0'),
              gap(),
              key('00'),
              gap(),
              key('×', fg: palette.brandBlue),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    key: const ValueKey<String>('kpad_div'),
                    onPressed: () => onKey('÷'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.brandBlue,
                      side: BorderSide(color: palette.cardStroke),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('÷', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
              gap(),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    key: const ValueKey<String>('kpad_continue'),
                    onPressed: canSave && !saving ? onSaveContinue : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.brandBlue,
                      side: BorderSide(color: palette.cardStroke),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(tr(context, '保存并继续'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
              gap(),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: FilledButton(
                    key: const ValueKey<String>('kpad_save'),
                    onPressed: canSave && !saving ? onSaveDone : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.brandBlue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      saving ? tr(context, '保存中') : tr(context, '完成'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 收支构成饼图（自绘，不引图表库）
class LedgerPieChart extends StatelessWidget {
  const LedgerPieChart({super.key, required this.slices, this.size = 132});

  final List<PieSlice> slices;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int total = slices.fold(0, (int s, PieSlice e) => s + e.value);
    if (slices.isEmpty || total <= 0) {
      return SizedBox(
        height: size,
        child: Center(
          child: Text(tr(context, '本月还没有数据'), style: TextStyle(fontSize: 13, color: palette.textTertiary)),
        ),
      );
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _PiePainter(slices: slices, total: total, holeColor: palette.surface),
    );
  }
}

class PieSlice {
  const PieSlice({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;
}

class _PiePainter extends CustomPainter {
  _PiePainter({required this.slices, required this.total, required this.holeColor});

  final List<PieSlice> slices;
  final int total;
  final Color holeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double radius = size.shortestSide / 2;
    final Paint p = Paint()..style = PaintingStyle.fill;
    double start = -math.pi / 2;
    for (final PieSlice s in slices) {
      final double sweep = 2 * math.pi * (s.value / total);
      p.color = s.color;
      canvas.drawArc(rect, start, sweep, true, p);
      start += sweep;
    }
    // 中心掏空成环形，免得纯饼看着太重
    final Paint hole = Paint()..color = holeColor;
    canvas.drawCircle(rect.center, radius * 0.55, hole);
  }

  @override
  bool shouldRepaint(covariant _PiePainter old) =>
      old.total != total || old.slices.length != slices.length || old.holeColor != holeColor;
}

/// 近几个月收支趋势（双折线 + 基线）
class LedgerTrendChart extends StatelessWidget {
  const LedgerTrendChart({super.key, required this.months, this.height = 150});

  final List<LedgerMonthTotal> months;
  final double height;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    if (months.isEmpty) return const SizedBox.shrink();
    int maxV = 0;
    for (final LedgerMonthTotal m in months) {
      maxV = math.max(maxV, math.max(m.incomeCents, m.expenseCents));
    }
    return SizedBox(
      height: height,
      child: CustomPaint(
        size: Size.infinite,
        painter: _TrendPainter(
          months: months,
          maxValue: maxV == 0 ? 1 : maxV,
          gridColor: palette.cardStroke,
          incomeColor: const Color(kIncomeColor),
          expenseColor: const Color(kExpenseColor),
          textColor: palette.textTertiary,
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.months,
    required this.maxValue,
    required this.gridColor,
    required this.incomeColor,
    required this.expenseColor,
    required this.textColor,
  });

  final List<LedgerMonthTotal> months;
  final int maxValue;
  final Color gridColor;
  final Color incomeColor;
  final Color expenseColor;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double bottomPad = 20;
    const double topPad = 8;
    final double chartH = size.height - bottomPad - topPad;
    final Paint grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final double y = topPad + chartH * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final int n = months.length;
    final double step = n <= 1 ? 0 : size.width / (n - 1);

    void line(int Function(LedgerMonthTotal m) pick, Color color) {
      final Path path = Path();
      for (int i = 0; i < n; i++) {
        final double x = n <= 1 ? size.width / 2 : step * i;
        final double y = topPad + chartH - chartH * (pick(months[i]) / maxValue);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke,
      );
      final Paint dot = Paint()..color = color;
      for (int i = 0; i < n; i++) {
        final double x = n <= 1 ? size.width / 2 : step * i;
        final double y = topPad + chartH - chartH * (pick(months[i]) / maxValue);
        canvas.drawCircle(Offset(x, y), 3, dot);
      }
    }

    line((LedgerMonthTotal m) => m.incomeCents, incomeColor);
    line((LedgerMonthTotal m) => m.expenseCents, expenseColor);

    // 月份刻度。跨一年以上时只标「首个点 + 每个 1 月 + 末点」并带年份，
    // 否则 24 个月里会出现两个「3 月」，看不出是哪一年。
    void monthLabel(int i, {bool withYear = false}) {
      final double x = n <= 1 ? size.width / 2 : step * i;
      final bool en = LanguageStore.instance.isEnglish;
      final DateTime d = DateTime(months[i].year, months[i].month, 1);
      final String text = withYear
          ? (en ? "${L.monthShort(d)} '${months[i].year % 100}" : '${months[i].year % 100}年${months[i].month}月')
          : (en ? L.monthShort(d) : '${months[i].month}月');
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: 10, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      double dx = x - tp.width / 2;
      if (dx < 0) dx = 0;
      if (dx > size.width - tp.width) dx = size.width - tp.width;
      tp.paint(canvas, Offset(dx, size.height - bottomPad + 4));
    }

    if (n > 12) {
      final List<int> ticks = <int>[];
      // 起始点只在离第一个 1 月够远时才标，否则两个标签会叠在一起
      bool janNearStart = false;
      for (int i = 1; i <= 2 && i < n; i++) {
        if (months[i].month == 1) janNearStart = true;
      }
      if (!janNearStart) ticks.add(0);
      for (int i = 1; i < n - 1; i++) {
        if (months[i].month == 1 && n - 1 - i >= 2) ticks.add(i);
      }
      ticks.add(n - 1);
      for (final int i in ticks) {
        monthLabel(i, withYear: months[i].month == 1 || i == 0);
      }
    } else {
      // 从最后一个点往回隔几个标一个：保证末月一定有刻度、也不会和上一个挤在一起
      final int labelStep = n > 8 ? 3 : 1;
      for (int i = n - 1; i >= 0; i -= labelStep) {
        monthLabel(i);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) {
    if (old.months.length != months.length || old.maxValue != maxValue) return true;
    for (int i = 0; i < months.length; i++) {
      final LedgerMonthTotal a = old.months[i];
      final LedgerMonthTotal b = months[i];
      if (a.incomeCents != b.incomeCents ||
          a.expenseCents != b.expenseCents ||
          a.month != b.month ||
          a.year != b.year) {
        return true;
      }
    }
    return false;
  }
}

/// 金额文本：支出前面加「-」，收入加「+」，转账用中性色
class LedgerAmountText extends StatelessWidget {
  const LedgerAmountText({
    super.key,
    required this.entry,
    this.fontSize = 15,
    this.bold = true,
    this.strikeThrough = false,
  });

  final LedgerEntry entry;
  final double fontSize;
  final bool bold;

  /// 已退款的原始支出在时间轴上划掉，配合「已退款」角标
  final bool strikeThrough;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final String sign = entry.type == EntryType.expense ? '-' : (entry.type == EntryType.income ? '+' : '');
    final Color color = entry.type == EntryType.transfer ? palette.textSecondary : Color(typeColor(entry.type));
    return Text(
      '$sign${L.money(entry.amountCents)}',
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: strikeThrough ? palette.textTertiary : color,
        letterSpacing: -0.2,
        decoration: strikeThrough ? TextDecoration.lineThrough : null,
        decorationColor: palette.textTertiary,
      ),
    );
  }
}
