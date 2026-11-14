import 'package:flutter/material.dart';

import '../../tax/pages/tax_page.dart';
import '../../tax/widgets/tax_widgets.dart';
import '../../theme/app_theme.dart';
import 'date_page.dart';
import 'discount_page.dart';
import 'interest_page.dart';
import 'loan_page.dart';
import 'rmb_upper_page.dart';
import 'salary_page.dart';
import 'unit_page.dart';

/// 计算器首页：分组入口。财税计算沿用原有那一套页面，贷款单独一页
class CalcHubPage extends StatelessWidget {
  const CalcHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(context, palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const TaxSectionHeader(title: '全部工具', subtitle: '都是本地计算，不联网'),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_tax'),
                      icon: Icons.calculate_rounded,
                      name: '财税计算',
                      subtitle: '增值税 · 所得税 · 利润 · 个税 · 反推测算',
                      note: '14 个计算器 · 场景模板 · 历史记录',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/tax'),
                          builder: (_) => const TaxPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_loan'),
                      icon: Icons.account_balance_rounded,
                      name: '贷款计算',
                      subtitle: '房贷 / 车贷 · 等额本息·本金 · 提前还款',
                      note: '逐月还款明细 · 省多少利息',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/loan'),
                          builder: (_) => const LoanPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_salary'),
                      icon: Icons.payments_rounded,
                      name: '工资到手',
                      subtitle: '五险一金拆分 · 个税 · 年终奖两种计税',
                      note: '按第几个月算累计预扣',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/salary'),
                          builder: (_) => const SalaryPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_rmb'),
                      icon: Icons.text_fields_rounded,
                      name: '人民币大写',
                      subtitle: '数字 ⇄ 中文大写金额，一键复制',
                      note: '正转 / 反转都支持',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/rmb'),
                          builder: (_) => const RmbUpperPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_discount'),
                      icon: Icons.local_offer_rounded,
                      name: '折扣比价',
                      subtitle: '折扣 · 满减 · 第二件半价 · 单位价',
                      note: '算实付、比每克单价',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/discount'),
                          builder: (_) => const DiscountPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_interest'),
                      icon: Icons.savings_rounded,
                      name: '存款 / 理财利息',
                      subtitle: '单利 · 复利 · 到期本息',
                      note: '按年/月/日复利都算',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/interest'),
                          builder: (_) => const InterestPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      icon: Icons.square_foot_rounded,
                      key: const ValueKey<String>('calc_entry_unit'),
                      name: '单位换算',
                      subtitle: '七类单位互转，带全单位对照',
                      note: '长度 面积 重量 体积 温度 速度 存储',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/unit'),
                          builder: (_) => const UnitPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CalcEntry(
                      palette: palette,
                      icon: Icons.event_rounded,
                      key: const ValueKey<String>('calc_entry_date'),
                      name: '日期计算',
                      subtitle: '相差几天 · 加减天月年 · 工作日',
                      note: '跳过周末，不含节假日',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/date'),
                          builder: (_) => const DatePage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '计算结果仅供参考，涉及合同、放款、报税的以银行与税务机关为准。',
                      style: TextStyle(fontSize: 11, height: 1.6, color: palette.textTertiary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, AppPalette palette) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '返回',
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '计算器',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                Text('财税 · 贷款 · 换算 · 比价', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _CalcEntry extends StatelessWidget {
  const _CalcEntry({
    super.key,
    required this.palette,
    required this.icon,
    required this.name,
    required this.subtitle,
    required this.note,
    this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String name;
  final String subtitle;
  final String note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return TaxCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: enabled ? palette.iconTileBg : palette.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: enabled ? palette.brandBlueDark : palette.textTertiary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: enabled ? palette.textPrimary : palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.textTertiary),
                ),
              ],
            ),
          ),
          Icon(enabled ? Icons.chevron_right : Icons.more_horiz_rounded, size: 18, color: palette.textTertiary),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}
