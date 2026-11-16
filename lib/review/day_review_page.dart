import 'package:flutter/material.dart';

import '../search/today_page.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';

/// 年视图里点开某一天后看到的当天回放。
///
/// 复用今日页的汇总与流水，不复制一套统计口径；只是把顶部标题换成
/// 具体日期，并把底部导航的留白收掉。
class DayReviewPage extends StatelessWidget {
  const DayReviewPage({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime date = DateTime(day.year, day.month, day.day);
    final String weekday = <String>[
      '周一',
      '周二',
      '周三',
      '周四',
      '周五',
      '周六',
      '周日',
    ][date.weekday - 1];

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: '${date.year} 年 ${date.month} 月 ${date.day} 日',
              subtitle: '$weekday · 当天记录 · 全部账本',
            ),
            Expanded(
              child: TodayPage(
                day: date,
                showHeader: false,
                showYearCard: false,
                bottomPadding: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
