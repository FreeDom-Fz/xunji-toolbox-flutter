import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass_surface.dart';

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

/// 底部导航：浮在内容之上的液态玻璃条。
///
/// 玻璃由 `GlassSurface` 里的一次 `BackdropFilter(ImageFilter.shader)` 画出：
/// 背景先模糊，再按圆角 SDF 的法线做折射位移、分通道色散、背景亮度染色
/// 和菲涅尔边缘高光。拿不到着色器（非 Impeller）时退回「模糊 + 半透明填充
/// + 细边」的降级版，外观一致但边缘不会被压弯。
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

  static const double height = 64;

  /// 胶囊：半径等于条高的一半。iOS 26 的底栏是纯胶囊，不是圆角矩形
  static const double radius = 32;

  /// 选中胶囊相对条边的留白：选中底不贴边，四周各缩 4
  static const double itemInset = 4;

  /// 选中胶囊的白色抬高浓度：清透档下背景会明显透上来，选中项必须最实，
  /// 否则文字要跟透过来的内容抢注意力；深色只能提一层，给高了会像贴纸
  static const double selectedWhiteAlphaLight = 0.85;
  static const double selectedWhiteAlphaDark = 0.14;

  /// 玻璃体染色浓度：深色模式靠它补「体亮度」（纯黑背景下乘法提亮无效，
  /// 必须做加法项），浅色模式只当降级分支的半透明底
  static const double darkFillAlpha = 0.54;
  static const double lightFillAlpha = 0.62;

  /// 染色层的 key：换肤测试靠它取「底栏这一刻的实际底色」
  static const ValueKey<String> fillKey = ValueKey<String>('tab_bar_fill');

  @override
  Widget build(BuildContext context) {
    final AppPalette p = palette;
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    // 染色：深色压暗取容器色、浅色偏白，才能在两种背景下都读成玻璃
    final Color fill = dark
        ? p.surfaceContainer.withValues(alpha: darkFillAlpha)
        : Colors.white.withValues(alpha: lightFillAlpha);
    final Color hairline = dark
        ? const Color(0x1FFFFFFF)
        : const Color(0x22000000);

    final Widget row = Row(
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
    );

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        // 左右外边距：iOS 26 浮动胶囊在 393pt 屏上是 21，折算到 360dp 约 19
        padding: const EdgeInsets.symmetric(horizontal: 19),
        child: SizedBox(
          height: height,
          // 不画外投影：底栏靠玻璃自身的细白线与亮度差和内容分离，
          // 加了投影反而会显脏（见 LiquidGlass-Pack v2 参数表「阴影」一栏）
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: GlassShaderStore.available
                ? GlassSurface(
                    key: fillKey,
                    fill: fill,
                    radiusDp: radius,
                    dark: dark,
                    child: row,
                  )
                : BackdropFilter(
                    // 降级：没有 Impeller 就没有折射，只做磨砂 + 填充 + 细边
                    filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: DecoratedBox(
                      key: fillKey,
                      decoration: BoxDecoration(
                        color: fill,
                        border: Border.all(color: hairline),
                      ),
                      child: row,
                    ),
                  ),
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
        child: Padding(
          padding: const EdgeInsets.all(AppTabBar.itemInset),
          child: AnimatedContainer(
            // 选中态本身要 180ms 过渡；但换肤是瞬间换一整套配色，不能让它慢慢补间，
            // 否则扩散铺满之后底栏还会自己再淡一遍（看着像闪）。配色一变就换 key，
            // 动画组件重建后直接落在目标色。
            key: ValueKey<String>(
              'tab_disc_${dark}_${palette.brandBlue.toARGB32()}',
            ),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            // 有 alignment 才会撑满「项目宽 − 8、条高 − 8」这块，
            // 选中底因此是一个包住图标和文字的整项胶囊
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // 选中底不用品牌色染色，而是「更亮的一层玻璃」：iOS 26 的
              // 选中胶囊是白色抬高，tint 只落在图标和文字上。用品牌蓝当底
              // 会把整条切成三块灰板
              color: selected
                  ? Colors.white.withValues(
                      alpha: dark
                          ? AppTabBar.selectedWhiteAlphaDark
                          : AppTabBar.selectedWhiteAlphaLight,
                    )
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // 图标 23：HIG 给方形 glyph 的目标尺寸，常规标签栏视觉为 25
                Icon(
                  selected ? item.activeIcon : item.icon,
                  size: 23,
                  color: selected ? active : inactive,
                ),
                const SizedBox(height: 2),
                // 字号 10、字重统一 Medium：iOS 标签栏就是这个口径，
                // 选中只靠颜色和胶囊底区分，不额外加粗
                Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: selected ? active : inactive,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
