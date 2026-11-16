import 'package:flutter/material.dart';

import '../calc/pages/calc_hub_page.dart';
import '../checkin/checkin_router.dart';
import '../countdown/countdown_router.dart';
import '../fit/fit_router.dart';
import '../focus/focus_router.dart';
import '../hash_tool/pages/hash_page.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../mistake/mistake_router.dart';
import '../vault/pages/vault_page.dart';
import '../work/work_router.dart';
import 'cognition_tree_page.dart';

enum ModuleGroup { daily, tools }

/// 首页快捷栏与「更多」共用的模块目录。
///
/// 只描述入口和展示文案，不碰各模块自己的存储；打开动作仍交给原路由，
/// 保证冷启动加载、通知深链这些既有口径不被首页重写。
class AppModule {
  const AppModule({
    required this.keyName,
    required this.title,
    required this.shortLabel,
    required this.icon,
    required this.group,
    required this.open,
  });

  final String keyName;
  final String title;
  final String shortLabel;
  final IconData icon;
  final ModuleGroup group;
  final Future<void> Function(BuildContext context) open;
}

Future<void> _push(BuildContext context, Widget page, String routeName) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: routeName),
      builder: (_) => page,
    ),
  );
}

final List<AppModule> kAppModules = <AppModule>[
  AppModule(
    keyName: 'cognition',
    title: '认知树',
    shortLabel: '认知树',
    icon: Icons.account_tree_rounded,
    group: ModuleGroup.daily,
    open: (BuildContext context) =>
        _push(context, const CognitionTreePage(), '/cognition'),
  ),
  AppModule(
    keyName: 'ledger',
    title: '记账',
    shortLabel: '记账',
    icon: Icons.receipt_long_rounded,
    group: ModuleGroup.daily,
    open: LedgerRouter.open,
  ),
  AppModule(
    keyName: 'checkin',
    title: '打卡',
    shortLabel: '打卡',
    icon: Icons.task_alt_rounded,
    group: ModuleGroup.daily,
    open: CheckInRouter.open,
  ),
  AppModule(
    keyName: 'focus',
    title: '学习专注',
    shortLabel: '专注',
    icon: Icons.timer_rounded,
    group: ModuleGroup.daily,
    open: FocusRouter.open,
  ),
  AppModule(
    keyName: 'memo',
    title: '极简便签',
    shortLabel: '便签',
    icon: Icons.edit_note_rounded,
    group: ModuleGroup.daily,
    open: MemoRouter.open,
  ),
  AppModule(
    keyName: 'work',
    title: '工时与工资',
    shortLabel: '工时',
    icon: Icons.engineering_rounded,
    group: ModuleGroup.daily,
    open: WorkRouter.open,
  ),
  AppModule(
    keyName: 'fit',
    title: '体重与训练',
    shortLabel: '体重',
    icon: Icons.monitor_weight_rounded,
    group: ModuleGroup.daily,
    open: FitRouter.open,
  ),
  AppModule(
    keyName: 'mistake',
    title: '错题本',
    shortLabel: '错题',
    icon: Icons.menu_book_rounded,
    group: ModuleGroup.daily,
    open: MistakeBookRouter.open,
  ),
  AppModule(
    keyName: 'countdown',
    title: '倒计时与纪念日',
    shortLabel: '倒数',
    icon: Icons.event_note_rounded,
    group: ModuleGroup.daily,
    open: CountdownRouter.open,
  ),
  AppModule(
    keyName: 'calc',
    title: '计算器',
    shortLabel: '计算',
    icon: Icons.calculate_rounded,
    group: ModuleGroup.tools,
    open: (BuildContext context) =>
        _push(context, const CalcHubPage(), '/calc'),
  ),
  AppModule(
    keyName: 'vault',
    title: '密码保险箱',
    shortLabel: '保险箱',
    icon: Icons.lock_rounded,
    group: ModuleGroup.tools,
    open: (BuildContext context) => _push(context, const VaultPage(), '/vault'),
  ),
  AppModule(
    keyName: 'hash',
    title: '哈希计算',
    shortLabel: '哈希',
    icon: Icons.tag_rounded,
    group: ModuleGroup.tools,
    open: (BuildContext context) => _push(context, const HashPage(), '/hash'),
  ),
];

AppModule? moduleByKey(String key) {
  for (final AppModule module in kAppModules) {
    if (module.keyName == key) return module;
  }
  return null;
}

List<AppModule> modulesInGroup(ModuleGroup group) {
  return kAppModules
      .where((AppModule module) => module.group == group)
      .toList();
}
