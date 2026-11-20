import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../engine/memo_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 月历面板：有记录的日期标一个点，点某一天直接筛到那一天
///
/// 面板自己管「当前显示哪个月」，与列表的筛选区间解耦：列表在看 2026 年时，
/// 面板默认也从那个月开始，但可以翻到别的月份去找记录。
Future<MemoRange?> showMemoCalendar(
  BuildContext context, {
  required MemoRange current,
  required Set<String> daysWithRecords,
}) {
  final DateTime initial = current.anchor ?? DateTime.now();
  return showModalBottomSheet<MemoRange>(
    context: context,
    backgroundColor: paletteOf(context).sheetBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      DateTime month = DateTime(initial.year, initial.month);
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final AppPalette palette = paletteOf(context);
          final DateTime today = MemoEngine.dateOnly(DateTime.now());
          final List<DateTime?> cells = _monthCells(month);
          return SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.textTertiary.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        tooltip: _s('上个月', 'Previous month'),
                        icon: const Icon(Icons.chevron_left_rounded),
                        color: palette.textPrimary,
                        onPressed: () => setState(
                          () => month = DateTime(month.year, month.month - 1),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _en
                              ? '${MemoEngine.monthName(month.month)} ${month.year}'
                              : '${month.year} 年 ${month.month} 月',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _s('下个月', 'Next month'),
                        icon: const Icon(Icons.chevron_right_rounded),
                        color: palette.textPrimary,
                        onPressed: () => setState(
                          () => month = DateTime(month.year, month.month + 1),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: <Widget>[
                      for (final String w in (_en
                          ? const <String>[
                              'Mo',
                              'Tu',
                              'We',
                              'Th',
                              'Fr',
                              'Sa',
                              'Su',
                            ]
                          : const <String>['一', '二', '三', '四', '五', '六', '日']))
                        Expanded(
                          child: Center(
                            child: Text(
                              w,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.textTertiary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 7,
                    childAspectRatio: 0.92,
                    children: <Widget>[
                      for (final DateTime? day in cells)
                        if (day == null)
                          const SizedBox.shrink()
                        else
                          _CalendarCell(
                            day: day,
                            isToday: day == today,
                            hasRecord: daysWithRecords.contains(
                              MemoEngine.dateText(day),
                            ),
                            onTap: () =>
                                Navigator.of(sheetContext)
                                    .pop(MemoRange.day(day)),
                          ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: Row(
                    children: <Widget>[
                      TextButton(
                        onPressed: () =>
                            Navigator.of(sheetContext)
                                .pop(const MemoRange.all()),
                        child: Text(_s('全部时间', 'All time')),
                      ),
                      const Spacer(),
                      FilledButton.tonal(
                        key: const ValueKey<String>('memo_cal_month'),
                        onPressed: () =>
                            Navigator.of(sheetContext)
                                .pop(MemoRange.month(month)),
                        child: Text(_s('看这个月', 'View this month')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// 6 行 × 7 列，行首用 null 占位对齐星期
List<DateTime?> _monthCells(DateTime month) {
  final DateTime first = DateTime(month.year, month.month);
  final int leading = first.weekday - 1; // 周一 = 0
  final int days = DateTime(month.year, month.month + 1, 0).day;
  final List<DateTime?> cells = List<DateTime?>.filled(42, null);
  for (int i = 0; i < days; i++) {
    cells[leading + i] = DateTime(month.year, month.month, i + 1);
  }
  return cells;
}

class _CalendarCell extends StatelessWidget {
  const _CalendarCell({
    required this.day,
    required this.isToday,
    required this.hasRecord,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool hasRecord;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      key: ValueKey<String>('memo_cal_${MemoEngine.dateText(day)}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isToday ? palette.brandBlue.withValues(alpha: 0.14) : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                color: isToday ? palette.brandBlueDark : palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hasRecord ? palette.brandBlue : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}
