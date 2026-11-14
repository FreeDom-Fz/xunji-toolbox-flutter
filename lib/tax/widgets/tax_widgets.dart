import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 计算器 / 模板的图标映射：集中在这里，图标仍是 const，MaterialIcons 才能正常树摇
IconData taxIcon(String key) {
  switch (key) {
    case 'receipt':
      return Icons.receipt_long_rounded;
    case 'vat':
      return Icons.percent_rounded;
    case 'surtax':
      return Icons.account_balance_rounded;
    case 'cit':
      return Icons.business_center_rounded;
    case 'biz':
      return Icons.storefront_rounded;
    case 'salary':
      return Icons.badge_rounded;
    case 'labor':
      return Icons.handshake_rounded;
    case 'stamp':
      return Icons.description_rounded;
    case 'profit':
      return Icons.trending_up_rounded;
    case 'breakeven':
      return Icons.balance_rounded;
    case 'compare':
      return Icons.compare_arrows_rounded;
    case 'reverseProfit':
      return Icons.sync_alt_rounded;
    case 'reverseQuote':
      return Icons.request_quote_rounded;
    case 'reverseBurden':
      return Icons.tune_rounded;
    case 'shop':
      return Icons.store_mall_directory_rounded;
    case 'ecom':
      return Icons.local_shipping_rounded;
    case 'company':
      return Icons.apartment_rounded;
    case 'freelance':
      return Icons.laptop_mac_rounded;
    default:
      return Icons.calculate_rounded;
  }
}

/// 统一的卡片容器：圆角 16、细描边、无重阴影（与全站入口卡同一套语言）
class TaxCard extends StatelessWidget {
  const TaxCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Widget content = Padding(padding: padding, child: child);
    return Material(
      color: color ?? palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.cardStroke),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// 分组标题
class TaxSectionHeader extends StatelessWidget {
  const TaxSectionHeader({super.key, required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                  ),
              ],
            ),
          ),
          if (trailing case final Widget t) t,
        ],
      ),
    );
  }
}

/// 计算器列表里的一行
class TaxCalcTile extends StatelessWidget {
  const TaxCalcTile({
    super.key,
    required this.iconKey,
    required this.name,
    required this.subtitle,
    this.favorite = false,
    this.onTap,
    this.onToggleFavorite,
    this.showDivider = true,
  });

  final String iconKey;
  final String name;
  final String subtitle;
  final bool favorite;
  final VoidCallback? onTap;
  final VoidCallback? onToggleFavorite;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(11)),
                  child: Icon(taxIcon(iconKey), size: 20, color: palette.brandBlueDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (onToggleFavorite != null)
                  IconButton(
                    onPressed: onToggleFavorite,
                    tooltip: favorite ? '取消常用' : '设为常用',
                    icon: Icon(
                      favorite ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 20,
                      color: favorite ? palette.brandBlue : palette.textTertiary,
                    ),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
                Icon(Icons.chevron_right, size: 18, color: palette.textTertiary),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
        if (showDivider) Container(height: 1, margin: const EdgeInsets.only(left: 64), color: palette.cardStroke),
      ],
    );
  }
}

/// 时间显示：今天 / 昨天 / 月-日 时:分
String taxTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime day = DateTime(t.year, t.month, t.day);
  final int diff = today.difference(day).inDays;
  final String hm = '${two(t.hour)}:${two(t.minute)}';
  if (diff == 0) return '今天 $hm';
  if (diff == 1) return '昨天 $hm';
  if (t.year == now.year) return '${two(t.month)}-${two(t.day)} $hm';
  return '${t.year}-${two(t.month)}-${two(t.day)}';
}

/// 数字键盘输入框（金额 / 数量共用）
class TaxNumberField extends StatelessWidget {
  const TaxNumberField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = '0',
    this.suffix,
    this.focusNode,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;
  final String? suffix;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.right,
      cursorColor: palette.brandBlue,
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.textPrimary),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        hintText: hint,
        hintStyle: TextStyle(fontSize: 15, color: palette.textTertiary),
        suffixText: suffix,
        suffixStyle: TextStyle(fontSize: 12, color: palette.textTertiary),
      ),
      onChanged: onChanged,
    );
  }
}
