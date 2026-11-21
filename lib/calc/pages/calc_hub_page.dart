import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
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

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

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
                    const SizedBox(height: 6),
                    _CalcEntry(
                      palette: palette,
                      key: const ValueKey<String>('calc_entry_tax'),
                      icon: Icons.calculate_rounded,
                      name: _s('财税计算', 'Tax & finance'),
                      subtitle: _s(
                        '增值税 · 所得税 · 利润 · 个税 · 反推测算',
                        'VAT · income tax · profit · personal tax · reverse check',
                      ),
                      note: _s(
                        '14 个计算器 · 场景模板 · 历史记录',
                        '14 calculators · scenario presets · history',
                      ),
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
                      name: _s('贷款计算', 'Loans'),
                      subtitle: _s(
                        '房贷 / 车贷 · 等额本息·本金 · 提前还款',
                        'Mortgage / car loan · equal payment or equal principal · early payoff',
                      ),
                      note: _s(
                        '逐月还款明细 · 省多少利息',
                        'Monthly schedule · interest saved',
                      ),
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
                      name: _s('工资到手', 'Take-home pay'),
                      subtitle: _s(
                        '五险一金拆分 · 个税 · 年终奖两种计税',
                        'Insurance and fund breakdown · income tax · two bonus methods',
                      ),
                      note: _s(
                        '按第几个月算累计预扣',
                        'Cumulative withholding by month',
                      ),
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
                      name: _s('人民币大写', 'RMB in words'),
                      subtitle: _s(
                        '数字 ⇄ 中文大写金额，一键复制',
                        'Digits ⇄ formal Chinese amount, one tap to copy',
                      ),
                      note: _s('正转 / 反转都支持', 'Both directions supported'),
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
                      name: _s('折扣比价', 'Discounts'),
                      subtitle: _s(
                        '折扣 · 满减 · 第二件半价 · 单位价',
                        'Discount · spend-and-save · half-price second item · unit price',
                      ),
                      note: _s(
                        '算实付、比每克单价',
                        'Final price and price per gram',
                      ),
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
                      name: _s('存款 / 理财利息', 'Savings interest'),
                      subtitle: _s(
                        '单利 · 复利 · 到期本息',
                        'Simple · compound · value at maturity',
                      ),
                      note: _s(
                        '按年/月/日复利都算',
                        'Yearly, monthly and daily compounding',
                      ),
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
                      name: _s('单位换算', 'Unit converter'),
                      subtitle: _s(
                        '七类单位互转，带全单位对照',
                        'Seven categories, with a full unit table',
                      ),
                      note: _s(
                        '长度 面积 重量 体积 温度 速度 存储',
                        'Length area weight volume temperature speed storage',
                      ),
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
                      name: _s('日期计算', 'Date calculator'),
                      subtitle: _s(
                        '相差几天 · 加减天月年 · 工作日',
                        'Days between · add or subtract · workdays',
                      ),
                      note: _s(
                        '跳过周末，不含节假日',
                        'Skips weekends, no public holidays',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/calc/date'),
                          builder: (_) => const DatePage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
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
            tooltip: _s('返回', 'Back'),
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
                  _s('计算器', 'Calculators'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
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
