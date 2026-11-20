import 'package:flutter/material.dart';

import '../checkin/checkin_router.dart';
import '../countdown/countdown_router.dart';
import '../fit/fit_router.dart';
import '../focus/focus_router.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../mistake/mistake_router.dart';
import '../theme/app_theme.dart';
import '../i18n/tr.dart';
import '../widgets/module_ui.dart';
import '../work/work_router.dart';
import 'cognition_tree_page.dart';

/// 全部记录模块：首页只放高频入口，其余模块从这里进。
class AllRecordsPage extends StatelessWidget {
  const AllRecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<_RecordEntry> entries = <_RecordEntry>[
      _RecordEntry(
        keyName: 'cognition',
        title: tr(context, '认知树'),
        icon: Icons.account_tree_rounded,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/cognition'),
            builder: (_) => const CognitionTreePage(),
          ),
        ),
      ),
      _RecordEntry(
        keyName: 'ledger',
        title: tr(context, '记账'),
        icon: Icons.receipt_long_rounded,
        onTap: () => LedgerRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'work',
        title: tr(context, '工时与工资'),
        icon: Icons.engineering_rounded,
        onTap: () => WorkRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'focus',
        title: tr(context, '学习专注'),
        icon: Icons.timer_rounded,
        onTap: () => FocusRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'fit',
        title: tr(context, '体重与训练'),
        icon: Icons.monitor_weight_rounded,
        onTap: () => FitRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'mistake',
        title: tr(context, '错题本'),
        icon: Icons.menu_book_rounded,
        onTap: () => MistakeBookRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'countdown',
        title: tr(context, '倒计时与纪念日'),
        icon: Icons.event_note_rounded,
        onTap: () => CountdownRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'memo',
        title: tr(context, '极简便签'),
        icon: Icons.edit_note_rounded,
        onTap: () => MemoRouter.open(context),
      ),
      _RecordEntry(
        keyName: 'checkin',
        title: tr(context, '打卡'),
        icon: Icons.task_alt_rounded,
        onTap: () => CheckInRouter.open(context),
      ),
    ];

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: tr(context, '全部记录')),
            Expanded(
              child: GridView.builder(
                key: const ValueKey<String>('all_records_grid'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: 82,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: entries.length,
                itemBuilder: (BuildContext context, int index) {
                  final _RecordEntry entry = entries[index];
                  return _RecordTile(
                    key: ValueKey<String>('all_record_${entry.keyName}'),
                    palette: palette,
                    icon: entry.icon,
                    title: entry.title,
                    onTap: entry.onTap,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordEntry {
  const _RecordEntry({
    required this.keyName,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String keyName;
  final String title;
  final IconData icon;
  final VoidCallback onTap;
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.cardStroke),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 22, color: palette.brandBlueDark),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
