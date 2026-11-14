import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlassTabItem {
  const GlassTabItem({required this.icon, required this.activeIcon, required this.label});

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// 底部液态玻璃导航栏：模糊底 + 上下渐变 + 描边高光 + 选中胶囊
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.palette,
    required this.items,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final AppPalette palette;
  final List<GlassTabItem> items;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final radius = BorderRadius.circular(26);

    final Widget body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.glassFillTop, p.glassFillBottom],
        ),
        border: Border.all(color: p.glassBorderTop),
      ),
      child: Stack(
        children: [
          // 顶部内高光
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 28,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.glassRim, p.glassRim.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          // 左上淡径向反光
          Positioned(
            left: -30,
            top: -40,
            width: 220,
            height: 140,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(colors: [p.glassSpecular, p.glassSpecular.withValues(alpha: 0)]),
              ),
            ),
          ),
          // 底部内阴影，给一点厚度
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 18,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [p.glassInnerShadow, p.glassInnerShadow.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SizedBox(
        height: 72,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cellWidth = constraints.maxWidth / items.length;
            return Stack(
              children: [
                // 玻璃本体：毛玻璃 → 上下渐变 → 上亮描边 → 顶部高光 → 底部内阴影
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: radius,
                    child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body),
                  ),
                ),
                // 选中胶囊（必须在 Stack 的直接子级里才能用 Positioned）
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack, // 回弹滑过去
                  left: selected * cellWidth + 6,
                  top: 7,
                  width: cellWidth - 12,
                  height: constraints.maxHeight - 14,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [p.glassCapsuleTop, p.glassCapsuleBottom],
                      ),
                      border: Border.all(color: p.glassCapsuleStroke),
                    ),
                  ),
                ),
                // Tab 项
                Positioned.fill(
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onSelect(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  i == selected ? items[i].activeIcon : items[i].icon,
                                  size: 24,
                                  color: i == selected ? p.glassTabActive : p.glassTabInactive,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  items[i].label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400,
                                    color: i == selected ? p.glassTabActive : p.glassTabInactive,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
