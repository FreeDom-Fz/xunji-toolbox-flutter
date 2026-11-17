import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../services/transfer_service.dart';
import 'review_models.dart';

/// 年度回顾卡片页：把一年的汇总压成一张能保存 / 发出去的图。
///
/// 卡片本身固定深色，不跟随应用主题——出图要的是稳定的观感，
/// 换皮肤不应该换掉已经发出去的那张图。页面只读 [YearReview]，
/// 不改任何数据；PNG 由 RepaintBoundary 现场渲染，不引第三方截图包。
class YearCardPage extends StatefulWidget {
  const YearCardPage({super.key, required this.review});

  final YearReview review;

  @override
  State<YearCardPage> createState() => _YearCardPageState();
}

class _YearCardPageState extends State<YearCardPage> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// 把卡片渲染成 PNG 字节。pixelRatio 取 3：卡片逻辑宽 340，
  /// 出图约 1020 像素宽，发出去不会被压糊。
  Future<Uint8List?> _snapshot() async {
    final RenderObject? object = _cardKey.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary) return null;
    final ui.Image image = await object.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data?.buffer.asUint8List();
  }

  String get _fileName => '寻烬工具箱-年度回顾-${widget.review.year}.png';

  Future<void> _run({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? path;
    String? saved;
    try {
      final Uint8List? bytes = await _snapshot();
      if (bytes == null) {
        _snack('这一页还没渲染完，等一下再试');
        return;
      }
      path = await TransferService.writeCacheBytes(
        bytes: bytes,
        fileName: _fileName,
      );
      if (path == null) {
        _snack('图片没落盘，先检查存储空间');
        return;
      }
      if (share) {
        final bool ok = await TransferService.shareFile(
          path: path,
          mime: 'image/png',
          title: _fileName,
        );
        if (ok) _snack('已经拉起分享面板');
      } else {
        saved = await TransferService.saveToDownloads(
          path: path,
          name: _fileName,
          mime: 'image/png',
        );
        if (saved == null || saved.isEmpty) {
          _snack('没写进下载目录，可以改用分享');
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (saved != null) _snack('已保存到 $saved');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0B),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: '返回',
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 22,
                      color: Color(0xFFB0B0B0),
                    ),
                  ),
                  const Text(
                    '年度卡片',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF2F2F2),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${widget.review.year}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF7A7A7A),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: _YearCard(review: widget.review),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _run(share: false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE8E8E8),
                        side: const BorderSide(color: Color(0xFF3A3A3A)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: const Text('保存图片'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _run(share: true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF4A7DFF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(_busy ? '正在出图…' : '分享'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// —— 卡片本体：全是硬编码的深色，不读主题 ——

const Color _cardInk = Color(0xFFF2F2F2);
const Color _cardInkSoft = Color(0xFFB0B0B0);
const Color _cardInkFaint = Color(0xFF737373);
const Color _cardLine = Color(0xFF272727);
const Color _cardTile = Color(0xFF1E1E1E);
const Color _cardGood = Color(0xFF57D98A);
const Color _cardBad = Color(0xFFE5675F);

class _YearCard extends StatelessWidget {
  const _YearCard({required this.review});

  final YearReview review;

  static const double width = 340;

  @override
  Widget build(BuildContext context) {
    final int balance = review.incomeCents - review.expenseCents;
    return Container(
      width: width,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF161616), Color(0xFF0A0A0A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF262626)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '寻烬工具箱',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 2,
                  color: _cardInkFaint,
                ),
              ),
              const Spacer(),
              Text(
                '年度回顾',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 2,
                  color: _cardInkFaint.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Text(
            '${review.year}',
            style: const TextStyle(
              fontSize: 52,
              height: 1.05,
              fontWeight: FontWeight.w800,
              letterSpacing: -2,
              color: _cardInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            review.activeDays <= 0
                ? '这一年还没有记录'
                : '${review.activeDays} 天在记录 · 共 ${review.records} 条',
            style: const TextStyle(fontSize: 12.5, color: _cardInkSoft),
          ),
          const SizedBox(height: 24),
          Row(
            children: <Widget>[
              Expanded(
                child: _CardTile(
                  label: '条目',
                  value: '${review.records}',
                  unit: '条',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CardTile(
                  label: '专注',
                  value: _splitDuration(review.focusMinutes).$1,
                  unit: _splitDuration(review.focusMinutes).$2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _CardTile(
                  label: '结余',
                  value:
                      '${balance < 0 ? '−' : '+'}${reviewMoney(balance.abs())}',
                  unit: '',
                  tone: balance >= 0 ? _cardGood : _cardBad,
                  compact: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CardTile(
                  label: '打卡',
                  value: '${review.checkins}',
                  unit: '次',
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const Text(
            '每月记录',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.5,
              color: _cardInkFaint,
            ),
          ),
          const SizedBox(height: 10),
          _MonthBars(months: review.months),
          const SizedBox(height: 22),
          Container(height: 1, color: _cardLine),
          const SizedBox(height: 16),
          _FootLine(review: review),
          const SizedBox(height: 18),
          const Text(
            '记录你走过的每一天',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              color: Color(0xFF5C5C5C),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「1860 分钟」在卡片上要压成一个数和一个小单位，所以单独拆开，
/// 和年视图里那句「31 小时」保持同一进位规则。
(String, String) _splitDuration(int minutes) {
  final String text = reviewDuration(minutes);
  final int space = text.indexOf(' ');
  if (space <= 0) return (text, '');
  return (text.substring(0, space), text.substring(space + 1));
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.label,
    required this.value,
    required this.unit,
    this.tone,
    this.compact = false,
  });

  final String label;
  final String value;
  final String unit;
  final Color? tone;

  /// 结余那格带 ¥ 符号、字更长，字号降一档免得挤成两行。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cardTile,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: _cardInkFaint),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  value,
                  style: TextStyle(
                    fontSize: compact ? 17 : 21,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: tone ?? _cardInk,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                if (unit.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 3),
                  Text(
                    unit,
                    style: const TextStyle(fontSize: 10, color: _cardInkSoft),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 12 个月各一根柱子，高度只按当月记录条数的相对值给，不折算评分。
class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.months});

  final List<MonthReview> months;

  @override
  Widget build(BuildContext context) {
    final int maxRecords = months.isEmpty
        ? 0
        : months.map((MonthReview m) => m.records).reduce(math.max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        for (int i = 1; i <= 12; i++) ...<Widget>[
          if (i > 1) const SizedBox(width: 4),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _barFor(i, maxRecords),
                const SizedBox(height: 5),
                Text(
                  '$i',
                  style: TextStyle(
                    fontSize: 8,
                    color: _cardInkFaint.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  MonthReview? _monthOf(int month) {
    for (final MonthReview item in months) {
      if (item.month == month) return item;
    }
    return null;
  }

  Widget _barFor(int month, int maxRecords) {
    final MonthReview? item = _monthOf(month);
    final int records = item?.records ?? 0;
    // 空月份压到 3px 的一条细线：之前 5px 看着像一排小胶囊，
    // 反而抢走真正有记录那几根柱子的注意力。
    const double floor = 3;
    const double ceiling = 42;
    final double ratio = maxRecords <= 0
        ? 0
        : (records / maxRecords).clamp(0, 1).toDouble();
    final double height = records <= 0 ? floor : 8 + (ceiling - 8) * ratio;
    // 有记录就亮起来，没有就只留一条底线——空月份不该和满月份看起来一样。
    final Color color = records <= 0
        ? const Color(0xFF1F1F1F)
        : Color.lerp(const Color(0xFF7A7A7A), const Color(0xFFF2F2F2), ratio)!;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

/// 卡片最下面那行零散数字：只在有值的时候出现，避免一排名目全挂着 0。
class _FootLine extends StatelessWidget {
  const _FootLine({required this.review});

  final YearReview review;

  @override
  Widget build(BuildContext context) {
    final List<String> parts = <String>[
      if (review.workMinutes > 0) '工作 ${reviewDuration(review.workMinutes)}',
      if (review.notes > 0) '笔记 ${review.notes} 篇',
      if (review.workoutSets > 0) '健身 ${review.workoutSets} 组',
      if (review.mistakes > 0) '错题 ${review.mistakes} 道',
    ];
    if (parts.isEmpty) {
      return const Text(
        '这一年还没有别的记录',
        style: TextStyle(fontSize: 11.5, color: _cardInkFaint),
      );
    }
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: <Widget>[
        for (final String text in parts)
          Text(
            text,
            style: const TextStyle(fontSize: 11.5, color: _cardInkSoft),
          ),
      ],
    );
  }
}
