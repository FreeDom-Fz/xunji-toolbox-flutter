import 'package:flutter/material.dart';

import '../backup/backup_page.dart';
import '../export/data_export_page.dart';
import '../theme/seed_store.dart';
import '../theme/theme_store.dart';

/// 「我的」页：外观与主题配色板
///
/// 取色链路：种子色 → `ColorScheme.fromSeed(seedColor:, brightness:)` → 组件只引用
/// 角色名（surface / surfaceContainer / onSurface / primary …），页面里不出现写死的颜色。
/// 所以换种子只换一套 token，整页所有模块同时跟着变。
///
/// 深浅不是两套颜色：同一颗种子、同一色相，只换 tone（brightness）。
/// 换色/换档统一走 `AnimatedTheme` 320ms，`ColorScheme` 在这里被逐色插值，不会硬切。
class MinePage extends StatelessWidget {
  const MinePage({super.key});

  /// 颜色过渡时长（提示词要求 320ms）
  static const Duration colorTransition = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([SeedStore.instance.seed, ThemeStore.instance.mode]),
      builder: (context, _) {
        final Color seed = SeedStore.instance.seed.value;
        final ThemeMode mode = ThemeStore.instance.mode.value;
        // 「系统默认」是真的跟随系统：这里读平台亮度，系统切换时本页自己跟着变
        final Brightness brightness = switch (mode) {
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
          ThemeMode.system => MediaQuery.platformBrightnessOf(context),
        };

        // Flutter 端直接用 Material 3 的 HCT 推导；Web/RN 那边用「种子 → HSL → 按角色分配 tone」
        // 近似同一套角色名（浓度 65% 是那套近似算法的参数），这里交给 fromSeed 处理。
        final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);

        return AnimatedTheme(
          data: ThemeData(
            useMaterial3: true,
            brightness: brightness,
            colorScheme: scheme,
            fontFamilyFallback: const ['PingFang SC', 'Microsoft YaHei', 'Noto Sans CJK SC'],
          ),
          duration: colorTransition,
          child: _Board(mode: mode, seed: seed),
        );
      },
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({required this.mode, required this.seed});

  final ThemeMode mode;
  final Color seed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
          children: [
            Text(
              '我的工作台',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: scheme.onSurface),
            ),
            const SizedBox(height: 18),
            _SectionLabel('外观与主题'),
            const SizedBox(height: 8),
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AppearanceSegments(mode: mode),
                  _Divider(color: scheme.outline),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '选择你喜欢的主题色',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text('点一下，整页跟着换', style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      _SeedRow(seed: seed),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SectionLabel('数据与迁移'),
            const SizedBox(height: 8),
            _Card(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackupPage())),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                          child: Icon(Icons.lock_outline_rounded, size: 19, color: scheme.onPrimaryContainer),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '备份与迁移',
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '九个模块 · 口令加密 · 换机一键恢复',
                                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 20, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _Card(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DataExportPage())),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(color: scheme.secondaryContainer, shape: BoxShape.circle),
                          child: Icon(Icons.file_download_outlined, size: 19, color: scheme.onSecondaryContainer),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '导出数据',
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '记账 / 便签 / 倒计时 / 错题本 · CSV 与 JSON',
                                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 20, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SectionLabel('通知与同步'),
            const SizedBox(height: 8),
            const _NotifyCard(),
            const SizedBox(height: 12),
            _PrimaryButton(
              label: '应用这套配色',
              onTap: () {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: scheme.surfaceContainerHigh,
                      content: Text('配色与外观档位已生效，也记在本机了', style: TextStyle(fontSize: 12.5, color: scheme.onSurface)),
                    ),
                  );
              },
            ),
            const SizedBox(height: 8),
            Center(
              child: Text('配色和外观档位都会存到本机，下次打开仍然是这一套', style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 彩色小标题（颜色取 primary）
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

/// 大圆角卡：底色 surfaceContainer、圆角 18、内边距 12
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(18)),
      child: child,
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(height: 1, color: color),
    );
  }
}

/// 三档外观分段控件
class _AppearanceSegments extends StatelessWidget {
  const _AppearanceSegments({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const labels = <ThemeMode, String>{ThemeMode.system: '系统默认', ThemeMode.light: '浅色', ThemeMode.dark: '深色'};

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.outline, width: 1),
      ),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Expanded(
              child: _Segment(
                label: entry.value,
                selected: mode == entry.key,
                onTap: () => ThemeStore.instance.setMode(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MinePage.colorTransition,
        curve: Curves.easeOut,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? scheme.outline : Colors.transparent, width: 1),
          boxShadow: selected
              ? [BoxShadow(color: scheme.shadow.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))]
              : null,
        ),
        child: AnimatedDefaultTextStyle(
          duration: MinePage.colorTransition,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// 一行色块：直径 42、两端对齐、下方带名称
class _SeedRow extends StatelessWidget {
  const _SeedRow({required this.seed});

  final Color seed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final option in SeedStore.options)
          _Swatch(option: option, selected: option.color.toARGB32() == seed.toARGB32()),
      ],
    );
  }
}

class _Swatch extends StatefulWidget {
  const _Swatch({required this.option, required this.selected});

  final SeedOption option;
  final bool selected;

  @override
  State<_Swatch> createState() => _SwatchState();
}

class _SwatchState extends State<_Swatch> {
  static const double _diameter = 42;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 下半圆用这颗种子派生出的浅色 primaryContainer（同一色相、更淡的 tone）
    final bottom = ColorScheme.fromSeed(seedColor: widget.option.color, brightness: Brightness.light).primaryContainer;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () => SeedStore.instance.setSeed(widget.option.color),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          width: _diameter + 6,
          child: Column(
            children: [
              AnimatedContainer(
                duration: MinePage.colorTransition,
                curve: Curves.easeOut,
                width: _diameter + 6,
                height: _diameter + 6,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // 选中的亮环：2px primary，外面留 1px 空隙
                  border: Border.all(color: widget.selected ? scheme.primary : Colors.transparent, width: 2),
                ),
                child: AnimatedContainer(
                  duration: MinePage.colorTransition,
                  curve: Curves.easeOut,
                  width: _diameter,
                  height: _diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.outline, width: 1),
                  ),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // 上深下浅，硬边（不是渐变）
                        CustomPaint(
                          painter: _TwoTonePainter(top: widget.option.color, bottom: bottom),
                        ),
                        AnimatedOpacity(
                          duration: MinePage.colorTransition,
                          opacity: widget.selected ? 1 : 0,
                          child: const Center(child: Icon(Icons.check_rounded, size: 16, color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              AnimatedDefaultTextStyle(
                duration: MinePage.colorTransition,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                  color: widget.selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                child: Text(widget.option.name, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 双色圆点：上半种子色、下半 primaryContainer，中间是硬边
class _TwoTonePainter extends CustomPainter {
  const _TwoTonePainter({required this.top, required this.bottom});

  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.height / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
    paint.color = top;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, half), paint);
    paint.color = bottom;
    canvas.drawRect(Rect.fromLTWH(0, half, size.width, half), paint);
  }

  @override
  bool shouldRepaint(covariant _TwoTonePainter old) => old.top != top || old.bottom != bottom;
}

/// 通知与同步：3 行列表，首行默认打开
class _NotifyCard extends StatefulWidget {
  const _NotifyCard();

  @override
  State<_NotifyCard> createState() => _NotifyCardState();
}

class _NotifyCardState extends State<_NotifyCard> {
  final List<bool> _values = [true, false, false];

  static const List<String> _titles = ['通知提醒', '后台同步', '仅在 Wi-Fi 下同步'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return _Card(
      child: Column(
        children: [
          for (var i = 0; i < _titles.length; i++) ...[
            if (i > 0) Container(height: 1, color: scheme.outline),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_titles[i], style: TextStyle(fontSize: 14.5, color: scheme.onSurface)),
                  ),
                  SwitchTheme(
                    data: SwitchThemeData(
                      thumbColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected) ? scheme.onPrimary : scheme.onSurfaceVariant,
                      ),
                      trackColor: WidgetStateProperty.resolveWith(
                        (states) =>
                            states.contains(WidgetState.selected) ? scheme.primary : scheme.surfaceContainerHigh,
                      ),
                      trackOutlineColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected) ? scheme.primary : scheme.outline,
                      ),
                    ),
                    child: Switch(value: _values[i], onChanged: (value) => setState(() => _values[i] = value)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 46,
      child: Material(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Center(
            child: Text(
              label,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
