import 'package:flutter/material.dart';

import '../i18n/tr.dart';
import '../theme/app_theme.dart';
import '../theme/seed_store.dart';
import '../theme/theme_store.dart';
import '../widgets/module_ui.dart';

/// 换配色、换档的过渡时长，与「我的」页一致
const Duration _kTransition = Duration(milliseconds: 320);

/// 显示与字体：界面配色 + 页面主题
///
/// 两段都直接作用在 `SeedStore` / `ThemeStore`，本页不放本地状态；
/// 配色卡按 [SeedStore.options] 渲染，后续补配色只加表项，不动这里。
class DisplayFontPage extends StatelessWidget {
  const DisplayFontPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: tr(context, '显示与字体')),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  SeedStore.instance.seed,
                  ThemeStore.instance.mode,
                ]),
                builder: (BuildContext context, Widget? _) {
                  final Color seed = SeedStore.instance.seed.value;
                  final ThemeMode mode = ThemeStore.instance.mode.value;

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _GroupTitle(tr(context, '界面配色')),
                        const SizedBox(height: 10),
                        _ColorGrid(seed: seed),
                        const SizedBox(height: 26),
                        _GroupTitle(tr(context, '页面主题')),
                        const SizedBox(height: 10),
                        _ModeSegments(mode: mode),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
    );
  }
}

/// 两列网格。单数时最后一格留空，不把最后一张拉满整行。
class _ColorGrid extends StatelessWidget {
  const _ColorGrid({required this.seed});

  final Color seed;

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < SeedStore.options.length; i += 2) {
      final SeedOption left = SeedStore.options[i];
      final SeedOption? right =
          i + 1 < SeedStore.options.length ? SeedStore.options[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: _ColorCard(
                option: left,
                selected: left.color.toARGB32() == seed.toARGB32(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: right == null
                  ? const SizedBox.shrink()
                  : _ColorCard(
                      option: right,
                      selected: right.color.toARGB32() == seed.toARGB32(),
                    ),
            ),
          ],
        ),
      );
      if (i + 2 < SeedStore.options.length) {
        rows.add(const SizedBox(height: 12));
      }
    }
    return Column(children: rows);
  }
}

/// 一张配色卡：圆点行 + 名称，选中时整卡描边并在右上角给勾
class _ColorCard extends StatelessWidget {
  const _ColorCard({required this.option, required this.selected});

  final SeedOption option;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<Color> dots = previewDots(option);
    final double dotSize = dots.length <= 3 ? 24 : (dots.length == 4 ? 20 : 17);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => SeedStore.instance.setSeed(option.color),
      child: AnimatedContainer(
        duration: _kTransition,
        curve: Curves.easeOut,
        height: 90,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: palette.iconTileBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? palette.textPrimary : Colors.transparent,
            width: 1.6,
          ),
        ),
        child: Stack(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    for (final Color c in dots)
                      Container(
                        width: dotSize,
                        height: dotSize,
                        margin: const EdgeInsets.only(right: 7),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.textTertiary.withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  tr(context, option.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
            if (selected)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: palette.textPrimary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: palette.surface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 配色卡里的圆点：取这套配色实际用到的面与墨，去重后一个色一个点。
///
/// 固定按浅色模式预览，深色下也显示这套配色本来的长相；顺序由深到浅。
List<Color> previewDots(SeedOption option) {
  final AppPalette p = AppPalette.fromSeed(
    option.color,
    Brightness.light,
    mono: option.mono,
  );
  final List<Color> out = <Color>[];
  for (final Color c in <Color>[
    p.brandBlue,
    p.textSecondary,
    p.iconTileBg,
    p.surfaceContainer,
    p.surface,
  ]) {
    if (out.any((Color e) => _near(e, c))) {
      continue;
    }
    out.add(c);
  }
  return out;
}

/// 两色的通道差在 35/255 以内视为同色，避免一个卡上出现两团几乎一样的灰
bool _near(Color a, Color b) {
  final double dr = (a.r - b.r) * 255;
  final double dg = (a.g - b.g) * 255;
  final double db = (a.b - b.b) * 255;
  return dr * dr + dg * dg + db * db < 1225;
}

/// 页面主题三档：图标在上、文字在下，选中是反色胶囊
class _ModeSegments extends StatelessWidget {
  const _ModeSegments({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Map<ThemeMode, (IconData, String)> entries = <ThemeMode, (IconData, String)>{
      ThemeMode.light: (Icons.light_mode_outlined, tr(context, '浅色')),
      ThemeMode.dark: (Icons.dark_mode_outlined, tr(context, '深色')),
      ThemeMode.system: (Icons.desktop_windows_outlined, tr(context, '跟随系统')),
    };

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          for (final MapEntry<ThemeMode, (IconData, String)> entry in entries.entries)
            Expanded(
              child: _ModeCell(
                icon: entry.value.$1,
                label: entry.value.$2,
                selected: mode == entry.key,
                onTap: () => ThemeStore.instance.setMode(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeCell extends StatelessWidget {
  const _ModeCell({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Color fg = selected ? palette.surface : palette.textSecondary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: _kTransition,
        curve: Curves.easeOut,
        height: 82,
        decoration: BoxDecoration(
          color: selected ? palette.textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 21, color: fg),
            const SizedBox(height: 9),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

