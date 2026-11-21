import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../theme/app_theme.dart';

/// 新模块（工时 / 专注 / 健身）共用的轻量 UI 组件
///
/// 与倒计时、记账保持同一套视觉：56 高返回栏、18 圆角卡、12 灰描边、
/// 选中态是品牌色 12% 底 + 55% 边。这里只放三个模块都要用的东西，避免
/// 每个模块各抄一份后各自漂移。

class ModuleTopBar extends StatelessWidget {
  const ModuleTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return SizedBox(
      height: 56,
      child: Row(
        children: <Widget>[
          IconButton(
            key: const ValueKey<String>('module_back'),
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: LanguageStore.instance.isEnglish ? 'Back' : '返回',
            icon: Icon(
              Icons.arrow_back_rounded,
              size: 22,
              color: palette.textPrimary,
            ),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
              ],
            ),
          ),
          ...actions,
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class ModuleCard extends StatelessWidget {
  const ModuleCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardStroke),
      ),
      child: child,
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F111827),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: onTap == null
          ? body
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: body,
              ),
            ),
    );
  }
}

class ModuleChip extends StatelessWidget {
  const ModuleChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Material(
      color: selected
          ? palette.brandBlue.withValues(alpha: 0.12)
          : palette.surfaceContainer,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? palette.brandBlue.withValues(alpha: 0.55)
                  : palette.cardStroke,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? palette.brandBlueDark : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class ModuleEmpty extends StatelessWidget {
  const ModuleEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    this.action,
  });

  final IconData icon;
  final String title;
  final String hint;

  /// 空态里的主按钮。
  ///
  /// 指示性文案（「点右上角［+］」）在横屏、分屏、平板上都会失效，而且把动作
  /// 指到拇指够不到的角落；空态本身就该给出下一步，有动作时直接放进来。
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        children: <Widget>[
          Icon(
            icon,
            size: 44,
            color: palette.textTertiary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          if (hint.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
          if (action != null) ...<Widget>[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

/// 空态与主操作共用的渐变胶囊按钮。
///
/// 打卡页原来自己有一份 [_GradientButton]，四个模块的空态各自缺按钮，
/// 统一收到这里，避免又抄出四份。
class ModuleActionButton extends StatelessWidget {
  const ModuleActionButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.brandBlue.withValues(alpha: 0.20),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 28),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                colors: <Color>[palette.brandBlue, palette.brandBlueDark],
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                // 黑白深色下渐变全是近白，白字会糊在底上，按底色亮度反取墨色
                color: AppPalette.inkOn(palette.brandBlue),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
