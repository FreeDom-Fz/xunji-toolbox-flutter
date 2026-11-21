import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../search/today_page.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';
import 'review_models.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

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
      _s('周一', 'Monday'),
      _s('周二', 'Tuesday'),
      _s('周三', 'Wednesday'),
      _s('周四', 'Thursday'),
      _s('周五', 'Friday'),
      _s('周六', 'Saturday'),
      _s('周日', 'Sunday'),
    ][date.weekday - 1];

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _en
                  ? '${reviewMonthShort[date.month - 1]} ${date.day}, ${date.year}'
                  : '${date.year} 年 ${date.month} 月 ${date.day} 日',
              subtitle: '$weekday · ${_s('当天记录 · 全部账本', 'Day in review · all ledgers')}',
            ),
            Expanded(
              child: TodayPage(day: date, showHeader: false, bottomPadding: 24),
            ),
          ],
        ),
      ),
    );
  }
}
