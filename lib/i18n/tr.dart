import 'package:flutter/widgets.dart';

import 'app_language.dart';

/// 中文原串 → 英文译文。
///
/// 查表失败时回落中文原串，所以文案可以按页分批补，不会出现空白。
/// 新增文案直接在这张表里加一条，代码侧只写中文。
const Map<String, String> _en = <String, String>{
  // 框架与底栏
  '寻烬工具箱': 'Xunji Toolbox',
  '主页': 'Home',
  '记录': 'Records',
  '我的': 'Me',
  '更多': 'More',
  '搜索': 'Search',
  '昨天': 'Yesterday',
  '条': 'entries',
  '次': 'check-ins',
  '天': 'days',
  '有记录': 'records logged',
  '再滑一次退出': 'Swipe again to exit',

  // 首页
  '最近记录': 'Recent',
  '全部': 'All',
  '今天还没有记录': 'Nothing recorded today',
  '随手记': 'Quick note',
  '日记': 'Diary',
  '笔记': 'Note',
  '待办': 'To-do',
  '还没有打卡项': 'No check-in items yet',
  '未开始': 'Not started',
  '待办都清空了': 'All to-dos cleared',
  '今日': 'Today',
  '完成': 'Done',
  '今天还没写日记': 'No diary entry today',
  '正在读取本机数据…': 'Reading local data…',
  '今年还没有记录，从今天开始记一条':
      'No records this year yet. Start today.',
  '年度回顾': 'Year in Review',

  // 更多页
  '日常': 'Daily',
  '工具': 'Tools',
  '快捷栏': 'Shortcuts',
  '编辑': 'Edit',
  '编辑快捷栏': 'Edit shortcuts',
  '快捷栏为空，点「编辑」添加': 'No shortcuts yet. Tap Edit to add.',
  '添加模块': 'Add module',
  '所有模块都已经在快捷栏里。': 'Every module is already in your shortcuts.',
  '恢复默认': 'Restore defaults',
  '固定': 'Pin',
  '取消固定': 'Unpin',
  '移出快捷栏': 'Remove from shortcuts',
  '添加到快捷栏': 'Add to shortcuts',
  '按优先级从高到低拖': 'Drag to reorder, top first',

  // 我的页
  '寻': 'X',
  '自用试用版': 'Trial build',
  '慢慢深耕自己，时间自会给你答案': 'Keep at it quietly. Time will answer.',
  '名片与今年的回顾，点一下互相翻面':
      'Business card and this year in review. Tap to flip.',
  '个性化': 'Personalization',
  '显示与字体': 'Display & Text',
  '语言': 'Language',
  '数据与迁移': 'Data & Migration',
  '备份与迁移': 'Backup & Migration',
  '导出数据': 'Export Data',
  '关于': 'About',
  '关于我们': 'About Us',
  '检查更新': 'Check for updates',
  '更新检查稍后接入': 'Update check coming soon',
  '项目开源': 'Open source',
  '源码地址待补': 'Repository link pending',

  // 显示与字体
  '界面配色': 'Interface color',
  '页面主题': 'Page theme',
  '浅色': 'Light',
  '深色': 'Dark',
  '跟随系统': 'System',
  '黑白': 'Mono',

  // 关于页
  '用户协议': 'Terms',
  '隐私政策': 'Privacy',
  '备案号': 'Filing no.',
  '暂未备案': 'Not filed',
  '支持与社区': 'Support & Community',
  '官网': 'Website',
  '发送邮件': 'Email',
  'QQ 群': 'QQ group',
  'QQ 群号已复制': 'QQ group number copied',
  '这台设备没有能打开网页的应用': 'No app on this device can open web pages',
  '这台设备没有能收发邮件的应用': 'No app on this device can send email',

  // 记录页
  '时间线': 'Timeline',
  '选择记录日期': 'Select record date',
  '取消': 'Cancel',
  '确定': 'OK',
  '这一天还没有记录': 'Nothing recorded on this day',
  '这一周还没有记录': 'Nothing recorded this week',
  '这个月还没有记录': 'Nothing recorded this month',
  '这一天': 'this day',
  '今天': 'today',
  '这一周': 'this week',
  '这个月': 'this month',
  '本周': 'This week',
  '本月': 'This month',
  '文字记录': 'Text records',
  '工时、打卡等不在这一档，点「全部」才看得到':
      'Timesheet and check-ins are under All, not this tab.',
  '选择日期': 'Pick a date',
  '条目': 'Entries',
  '待办完成': 'To-dos done',
  '结余': 'Balance',
  '暂无收支': 'Nothing yet',
  '打开日记': 'Open diary',
  '打开这一条': 'Open this entry',
  '打开打卡': 'Open check-in',
  '打开笔记': 'Open note',
  '打开学习专注': 'Open focus',
  '打开体重与训练': 'Open fitness',
  '打开工时与工资': 'Open timesheet',
  '打开倒计时': 'Open countdown',
  '打开错题本': 'Open mistakes',
  '打开计算器': 'Open calculators',
  '未标日期': 'No date',
  '全天': 'All day',
  '补一笔记录': 'Add a record',
  '时间线还短，随手补一笔今天的记录':
      'Timeline is short. Add a record for today.',
  '记支出': 'Expense',
  '写便签': 'Note',
  '去打卡': 'Check in',
  '在主页快捷栏记一笔，就会出现在这里':
      'Record from Home shortcuts and it shows up here.',
  '点右上角日历，换一天看看': 'Tap the calendar above to browse another day.',
  '全部记录': 'All records',
  '账单': 'Bills',

  // 模块名。首页快捷栏与「更多」共用同一串，英文取短名，长了会被截。
  '认知树': 'Tree',
  '记账': 'Ledger',
  '打卡': 'Check-in',
  '专注': 'Focus',
  '学习专注': 'Focus',
  '便签': 'Notes',
  '极简便签': 'Notes',
  '工时': 'Timesheet',
  '工时与工资': 'Timesheet',
  '体重': 'Fitness',
  '体重与训练': 'Fitness',
  '错题': 'Mistakes',
  '错题本': 'Mistakes',
  '倒数': 'Countdown',
  '倒计时与纪念日': 'Countdowns',
  '计算': 'Calc',
  '计算器': 'Calculators',
  '保险箱': 'Vault',
  '密码保险箱': 'Vault',
  '哈希': 'Hash',
  '哈希计算': 'Hash',
};

/// 把当前语言挂在树上：页面调用 [tr] 时依赖它，切语言即自动重建
class AppLanguageScope extends InheritedNotifier<ValueNotifier<AppLanguage>> {
  const AppLanguageScope({
    super.key,
    required super.notifier,
    required super.child,
  });

  static AppLanguage of(BuildContext context) {
    final AppLanguageScope? scope =
        context.dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    return scope?.notifier?.value ?? LanguageStore.instance.language.value;
  }
}

/// 取当前语言的文案。传入中文原串，英文时查表，未收录则回落中文
String tr(BuildContext context, String zh) {
  if (AppLanguageScope.of(context) == AppLanguage.zh) {
    return zh;
  }
  return _en[zh] ?? zh;
}
