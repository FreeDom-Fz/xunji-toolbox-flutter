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

  // 记账
  '支出': 'Expense',
  '收入': 'Income',
  '转账': 'Transfer',
  '记账设置': 'Ledger settings',
  '安全': 'Security',
  '账本锁': 'Book lock',
  '每次进入记账前验证指纹 / 面容（数据仍然只在本机）':
      'Verify fingerprint / face before opening the ledger. Data stays on this device.',
  '这台设备没有可用的指纹或面容，打开后进记账会提示关闭':
      'No fingerprint or face is enrolled on this device. Turning it on will prompt you to turn it off when opening the ledger.',
  '设备没有录入指纹，下次进记账会让你先关掉锁':
      'No fingerprint is enrolled. The next ledger visit will ask you to turn the lock off.',
  '账本': 'Books',
  '数据': 'Data',
  '新增账户': 'Add account',
  '只属于当前账本；现金、微信之外的自定义账户':
      'Belongs to this book only. Custom accounts beyond Cash and WeChat.',
  '月度总预算': 'Monthly budget',
  '未设置': 'Not set',
  '分类预算': 'Category budgets',
  '分类规则记忆': 'Category rule memory',
  '房租、话费这类固定支出，到点自动补一笔':
      'Fixed costs like rent or phone bills, added automatically on schedule.',
  '导入账单': 'Import bills',
  '导出 CSV': 'Export CSV',
  '备份到文件': 'Back up to file',
  '从备份恢复': 'Restore from backup',
  '清空本账本流水': 'Clear this book',
  '数据只存在本机（shared_preferences），不上传、不联网；卸载或清除应用数据会丢账，重要账目请定期导出备份。':
      'Data lives on this device only (shared_preferences). Nothing is uploaded. Uninstalling or clearing app data erases it, so export a backup regularly.',

  '统计': 'Stats',
  '设置': 'Settings',
  '备份': 'Backup',
  '新建': 'New',
  '新建账本': 'New book',
  '如「店里」「装修」「旅行」': 'e.g. Shop, Renovation, Trip',
  '保存': 'Save',
  '改账本名': 'Rename book',
  '账本名称': 'Book name',
  '删除': 'Delete',
  '改分类': 'Category',
  '改日期': 'Date',
  '改账户': 'Account',
  '批量选择': 'Select more',
  '改分类（顺手记住这家商户）': 'Change category, remember merchant',
  '当前筛选没有账单': 'Nothing matches this filter',
  '这个条件下没有账单': 'Nothing matches these filters',
  '还没有账单': 'No entries yet',
  '记收入': 'Income',
  '筛选 · 搜索': 'Filter · Search',
  '筛选': 'Filter',
  '时间': 'Time',
  '类型': 'Type',
  '分类': 'Category',
  '账户': 'Account',
  '不限': 'Any',
  '近 3 个月': 'Last 3 months',
  '今年': 'This year',
  '自定义区间': 'Custom range',
  '重置': 'Reset',
  '看结果': 'Show',
  '搜索账单': 'Search entries',
  '备注 / 标签 / 分类 / 账户': 'Note / tag / category / account',
  '清空': 'Clear',
  '删除后不能恢复；如果只是想排除统计，可以先用分类或账户筛选。':
      'Deletion cannot be undone. To exclude items from stats, filter by category or account instead.',
  '跳到某个月': 'Jump to a month',
  '选择起止日期（按整月取账）': 'Pick a range (whole months)',
  '用这个区间': 'Use this range',
  '统一改到哪一天': 'Move all to which day',
  '已改日期': 'Date updated',
  '改到哪个分类': 'Move to which category',
  '这笔改到哪个分类': 'Change to which category',
  '改到哪个账户': 'Move to which account',
  '已改账户': 'Account updated',
  '备份失败，看看系统分享面板是否被拦':
      'Backup failed. Check whether the share sheet is blocked.',
  '备份文件已生成，选个应用保存':
      'Backup ready. Pick an app to save it.',
  '备份文件已生成，选个应用保存或发送':
      'Backup ready. Pick an app to save or send it.',
  '已退款': 'Refunded',
  '未分类': 'Uncategorized',

  // 记账设置页：账本、账户、预算、分类规则、数据
  '切到这个账本': 'Switch to this book',
  '已经是当前账本': 'Already active',
  '改名字': 'Rename',
  '重新显示到主页': 'Show on Home again',
  '隐藏（主页不再显示）': 'Hide (removed from Home)',
  '当前账本不能隐藏，先切到别的账本': 'The active book cannot be hidden. Switch to another book first.',
  '本账本用哪些分类': 'Categories used in this book',
  '分类全局共享，这里只标记这个账本不用的': 'Categories are global. Turning one off only affects this book.',
  '删除这个账本': 'Delete this book',
  '当前账本不能删，先切到别的账本': 'The active book cannot be deleted. Switch to another book first.',
  '至少得留一个账本': 'Keep at least one book',
  '流水、账户、预算、规则一起删，不可恢复':
      'Entries, accounts, budgets and rules are deleted together. This cannot be undone.',
  '周期账单': 'Recurring bill',
  '新增周期账单': 'Add recurring bill',
  '编辑周期账单': 'Edit recurring bill',
  '编辑账户': 'Edit account',
  '账户名': 'Account name',
  '如「招行储蓄卡」': 'e.g. Savings card',
  '期初余额（元）': 'Opening balance (CNY)',
  '不填按 0 算': 'Leave blank for 0',
  '图标': 'Icon',
  '颜色': 'Color',
  '名称': 'Name',
  '频率': 'Frequency',
  '从哪天开始': 'Start date',
  '改': 'Change',
  '好': 'OK',
  '添加': 'Add',
  '调整顺序': 'Reorder',
  '备注': 'Note',
  '如「房租」': 'e.g. Rent',
  '金额（元）': 'Amount (CNY)',
  '这个账户还有流水，先把流水改到别的账户再删':
      'This account still has entries. Move them to another account first.',
  '如 6000，填 0 表示不设': 'e.g. 6000 · 0 = none',
  '先不动': 'Leave it',
  '替换': 'Replace',
  '未设': 'None',
  '还没有流水': 'No entries yet',
  '这个文件读不出内容': 'Cannot read this file',
  '用这个备份替换全部账本？': 'Replace all books with this backup?',
  '清空这个账本的流水？': 'Clear entries in this book?',
  '导出失败，看看系统分享面板是否被拦': 'Export failed. Check whether the share sheet is blocked.',
  '已导出 CSV（全部账本），选个应用保存或发送':
      'CSV exported (all books). Pick an app to save or send it.',
  '按规则重分历史流水': 'Re-apply rules to past entries',
  '历史已一致': 'Up to date',
  '清空分类规则': 'Clear category rules',
  '清空记忆': 'Clear memory',
  '已删除的分类': 'Deleted category',
  '点一行填上限，填 0 取消该分类预算': 'Tap a row to set a cap. Enter 0 to remove it.',
  '金额（元），0 = 取消': 'Amount (CNY), 0 = remove',
  '在流水里把某家店的分类改掉，这里就会记一条；以后导入账单遇到同一个商户，先按规则分，再走关键词。点一条可以删掉。':
      'Change the category of a merchant on an entry and a rule is remembered here. Later imports match that merchant by rule before keywords. Tap a row to remove it.',
  '还没记过规则。在流水里点开一笔，点「改分类」之后就会自动记住这家商户。':
      'No rules yet. Open an entry and change its category; this merchant is then remembered automatically.',
  '支出分类': 'Expense categories',
  '收入分类': 'Income categories',
  '关掉表示「这个账本不用它」，只影响这一个账本；分类本身仍属于全局，其他账本照旧。':
      'Turning a category off means this book does not use it. Only this book changes; the category stays global.',
  '已隐藏（全部账本都看不到）': 'Hidden in all books',
  '本账本不用（其他账本照旧）': 'Off in this book',
  '本账本可选': 'Available in this book',
  '新增分类': 'New category',
  '编辑分类': 'Edit category',
  '隐藏（选分类时不显示）': 'Hide from category picker',
  '金额、分类、账户都要填': 'Amount, category and account are required',

  // 默认分类与账户。用户自建的名称不在表里，照原样显示。
  '餐饮': 'Food',
  '交通': 'Transport',
  '购物': 'Shopping',
  '日用': 'Household',
  '娱乐': 'Fun',
  '医疗': 'Health',
  '教育': 'Education',
  '人情': 'Gifts',
  '通讯': 'Phone',
  '房租': 'Rent',
  '水电': 'Utilities',
  '其他': 'Other',
  '工资': 'Salary',
  '奖金': 'Bonus',
  '兼职': 'Part-time',
  '理财': 'Investing',
  '红包': 'Red packet',
  '现金': 'Cash',
  '微信': 'WeChat',
  '支付宝': 'Alipay',
  '银行卡': 'Bank card',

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
