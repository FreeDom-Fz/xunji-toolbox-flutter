import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppTabItem {
  const AppTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// 底部导航：轻底浮条 + 细边 + 选中图标底色。
///
/// 不再叠液态玻璃的多层高光和全宽胶囊；选中态只包图标，
/// 让底栏回到导航层级，而不是页面里最重的一块装饰。
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.palette,
    required this.items,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final AppPalette palette;
  final List<AppTabItem> items;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = palette;
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: p.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.cardStroke),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: dark ? const Color(0x33000000) : const Color(0x0F0A0E16),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: _TabItem(
                    key: ValueKey<String>('tab_${i}_${items[i].label}'),
                    item: items[i],
                    selected: i == selected,
                    dark: dark,
                    palette: p,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    super.key,
    required this.item,
    required this.selected,
    required this.dark,
    required this.palette,
    required this.onTap,
  });

  final AppTabItem item;
  final bool selected;
  final bool dark;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color active = palette.brandBlueDark;
    final Color inactive = palette.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              // 选中态本身要 180ms 过渡；但换肤是瞬间换一整套配色，不能让它慢慢补间，
              // 否则扩散铺满之后底栏还会自己再淡一遍（看着像闪）。配色一变就换 key，
              // 动画组件重建后直接落在目标色。
              key: ValueKey<String>(
                'tab_disc_${dark}_${palette.brandBlue.toARGB32()}',
              ),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected
                    ? palette.brandBlue.withValues(alpha: dark ? 0.18 : 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                size: 21,
                color: selected ? active : inactive,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? active : inactive,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
