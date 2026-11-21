import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../models/tax_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 结果卡：大号数字 + 明细 + 可展开的算式 + 政策提示 + 警示
class TaxResultCard extends StatefulWidget {
  const TaxResultCard({
    super.key,
    required this.result,
    this.onCopy,
    this.onSave,
    this.saved = false,
    this.compact = false,
  });

  final CalcResult result;
  final VoidCallback? onCopy;
  final VoidCallback? onSave;
  final bool saved;
  final bool compact;

  @override
  State<TaxResultCard> createState() => _TaxResultCardState();
}

class _TaxResultCardState extends State<TaxResultCard> {
  bool _showAll = false;
  bool _showSteps = false;

  static const int _visibleLines = 7;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final CalcResult r = widget.result;
    final bool hasMore = r.lines.length > _visibleLines;
    final List<CalcLine> lines = _showAll || !hasMore ? r.lines : r.lines.take(_visibleLines).toList();

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardStroke),
        boxShadow: const [BoxShadow(color: Color(0x0F111827), blurRadius: 8, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.headline, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  r.headlineText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: widget.compact ? 24 : 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (widget.onCopy != null)
                IconButton(
                  onPressed: widget.onCopy,
                  tooltip: _s('复制结果', 'Copy result'),
                  icon: Icon(Icons.copy_rounded, size: 18, color: palette.textSecondary),
                  constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
          if (r.warning != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: palette.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(r.warning!, style: TextStyle(fontSize: 12, height: 1.5, color: palette.danger)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(height: 1, color: palette.cardStroke),
          const SizedBox(height: 8),
          for (final CalcLine line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      line.label,
                      style: TextStyle(
                        fontSize: line.emphasis ? 14 : 13,
                        fontWeight: line.emphasis ? FontWeight.w600 : FontWeight.w400,
                        color: line.emphasis ? palette.textPrimary : palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    line.text,
                    style: TextStyle(
                      fontSize: line.emphasis ? 15 : 13,
                      fontWeight: line.emphasis ? FontWeight.w700 : FontWeight.w500,
                      color: line.emphasis ? palette.textPrimary : palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          if (hasMore)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: palette.brandBlueDark,
                ),
                child: Text(
                  _showAll ? _s('收起明细', 'Hide details') : _s('展开全部 ${r.lines.length} 项明细', 'Show all ${r.lines.length} lines'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          if (r.steps.isNotEmpty) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () => setState(() => _showSteps = !_showSteps),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.functions_rounded, size: 15, color: palette.textTertiary),
                    const SizedBox(width: 6),
                    Text(
                      _showSteps ? _s('收起计算过程', 'Hide the working') : _s('查看计算过程', 'Show the working'),
                      style: TextStyle(fontSize: 12.5, color: palette.textTertiary),
                    ),
                    const Spacer(),
                    Icon(
                      _showSteps ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 18,
                      color: palette.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            if (_showSteps)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < r.steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${i + 1}. ${r.steps[i]}',
                          style: TextStyle(fontSize: 12, height: 1.55, color: palette.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          if (r.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final String note in r.notes)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('·', style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(note, style: TextStyle(fontSize: 12, height: 1.5, color: palette.textTertiary)),
                    ),
                  ],
                ),
              ),
          ],
          if (widget.onSave != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onSave,
                icon: Icon(
                  widget.saved ? Icons.check_rounded : Icons.bookmark_add_outlined,
                  size: 16,
                  color: widget.saved ? palette.textTertiary : palette.brandBlueDark,
                ),
                label: Text(
                  widget.saved ? _s('已存入历史', 'Saved to history') : _s('存入历史', 'Save to history'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: widget.saved ? palette.textTertiary : palette.brandBlueDark,
                  ),
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
