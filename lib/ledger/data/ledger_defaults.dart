import '../models/ledger_models.dart';

/// 默认分类：只保留最高频的 12 个支出 + 6 个收入，避免第一次打开就面对一屏选项
List<LedgerCategory> defaultCategories() {
  final List<(String, String, String, int)> expense = <(String, String, String, int)>[
    ('cat_food', '餐饮', 'food', 0xFFE0574E),
    ('cat_transport', '交通', 'bus', 0xFF3F8FD6),
    ('cat_shop', '购物', 'shop', 0xFFD65B9E),
    ('cat_daily', '日用', 'home', 0xFFF0883E),
    ('cat_fun', '娱乐', 'fun', 0xFF7B6BD6),
    ('cat_health', '医疗', 'health', 0xFF25A26B),
    ('cat_study', '教育', 'study', 0xFF2AA7A0),
    ('cat_social', '人情', 'gift', 0xFFB45BD6),
    ('cat_phone', '通讯', 'phone', 0xFF5B7FD6),
    ('cat_rent', '房租', 'rent', 0xFF8A6A5B),
    ('cat_utilities', '水电', 'utilities', 0xFFE5A93B),
    ('cat_other_ex', '其他', 'more', 0xFF8A6A5B),
  ];
  final List<(String, String, String, int)> income = <(String, String, String, int)>[
    ('cat_salary', '工资', 'salary', 0xFF25A26B),
    ('cat_bonus', '奖金', 'bonus', 0xFFE5A93B),
    ('cat_parttime', '兼职', 'parttime', 0xFF3F8FD6),
    ('cat_invest', '理财', 'invest', 0xFF2AA7A0),
    ('cat_redpacket', '红包', 'redpacket', 0xFFE0574E),
    ('cat_other_in', '其他', 'more', 0xFF8A6A5B),
  ];
  final List<LedgerCategory> out = <LedgerCategory>[];
  int order = 0;
  for (final (String id, String name, String icon, int color) in expense) {
    out.add(LedgerCategory(id: id, name: name, type: EntryType.expense, iconKey: icon, color: color, order: order++));
  }
  order = 0;
  for (final (String id, String name, String icon, int color) in income) {
    out.add(LedgerCategory(id: id, name: name, type: EntryType.income, iconKey: icon, color: color, order: order++));
  }
  return out;
}

/// 默认账户
List<LedgerAccount> defaultAccounts() => <LedgerAccount>[
  LedgerAccount(id: 'acc_cash', name: '现金', iconKey: 'wallet', order: 0),
  LedgerAccount(id: 'acc_wechat', name: '微信', iconKey: 'wechat', order: 1),
  LedgerAccount(id: 'acc_alipay', name: '支付宝', iconKey: 'alipay', order: 2),
  LedgerAccount(id: 'acc_bank', name: '银行卡', iconKey: 'bank', order: 3),
];
