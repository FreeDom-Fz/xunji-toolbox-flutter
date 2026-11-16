import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 主页标题栏右侧的主题按钮
///
/// 按钮自身的形态（底色 / 太阳还是月亮 / 旋转到哪）由外层驱动：
/// `dark` 是按钮态（true = 深色主题态，黑底 + 金太阳），`progress` 是半圈旋转的进度（0 = 正立，1 = 转过 180°）。
/// 旋转由外面的 900ms 控制器算好，和圆形扩散同一帧起跑。
class ThemeButton extends StatefulWidget {
  const ThemeButton({
    super.key,
    required this.dark,
    required this.progress,
    required this.onTap,
    this.mono = false,
  });

  /// 按钮态：true = 深色主题（黑圆底 + 金太阳），false = 浅色主题（白圆底 + 蓝月亮）
  final bool dark;

  /// 黑白配色下按钮也收回中性墨色，避免整页只剩按钮一点蓝/金。
  final bool mono;

  /// 半圈旋转进度：0 = 正立，1 = 转过 180°。
  /// 日月切换、旋转方向都由它一个值决定，没有额外的透明度参数。
  final double progress;

  final VoidCallback onTap;

  @override
  State<ThemeButton> createState() => _ThemeButtonState();
}

class _ThemeButtonState extends State<ThemeButton> {
  /// 规格：热区 44，可见圆 30，图标 21，和搜索图标同尺寸。
  static const double _size = 44;
  static const double _disc = 30;
  static const double _iconBox = 21;

  static const Key _sunKey = Key('theme-icon-sun');
  static const Key _moonKey = Key('theme-icon-moon');

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.dark
        ? (widget.mono ? ToggleColors.monoButtonDark : ToggleColors.buttonDarkTheme)
        : ToggleColors.buttonLightTheme;
    final iconColor = widget.mono
        ? (widget.dark ? ToggleColors.monoIconDark : ToggleColors.monoIconLight)
        : null;

    // 纯旋转，不做任何淡入淡出：任何一帧只构建一个图元。
    // 切换点在 90°（progress 0.5）—— 此刻图标正好侧立，太阳八向对称、和原位看起来一致，
    // 硬切看不出来；两个图元不会同时在场，也就不会出现“月亮转的时候太阳还在”。
    final bool showSun = widget.progress >= 0.5;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: SizedBox(
        width: _size,
        height: _size,
        child: Center(
          child: AnimatedScale(
            scale: _pressed ? 0.93 : 1,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: SizedBox(
              key: const Key('theme-button-disc'),
              width: _disc,
              height: _disc,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.dark
                          ? const Color(0x14FFFFFF)
                          : const Color(0x14000000),
                      blurRadius: 10,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
                child: Center(
                  child: Transform.rotate(
                    key: const Key('theme-icon-rotor'),
                    angle: math.pi * widget.progress,
                    child: SizedBox(
                      width: _iconBox,
                      height: _iconBox,
                      child: Stack(
                        children: [
                          if (showSun)
                            Positioned.fill(
                              child: CustomPaint(
                                key: _sunKey,
                                painter: _SunPainter(
                                  color: iconColor ?? ToggleColors.sun,
                                ),
                              ),
                            ),
                          if (!showSun)
                            Positioned.fill(
                              child: CustomPaint(
                                key: _moonKey,
                                painter: _MoonPainter(
                                  buttonBg: bg,
                                  color: iconColor ?? ToggleColors.moon,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SunPainter extends CustomPainter {
  const _SunPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = size.width;
    final paint = Paint()..color = color;
    final center = Offset(box / 2, box / 2);

    // 中心实心圆：直径 0.42×图标框
    canvas.drawCircle(center, box * 0.21, paint);

    // 八条向外发散的短光芒：宽 0.1×box、长 0.15×box
    final rayW = box * 0.10;
    final rayH = box * 0.15;
    final rect = Rect.fromLTWH((box - rayW) / 2, 0, rayW, rayH);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(rayW / 2));
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * math.pi / 4);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawRRect(rrect, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => oldDelegate.color != color;
}

/// 月亮：实心圆被一个偏移的按钮底色小圆遮出月牙缺口
class _MoonPainter extends CustomPainter {
  const _MoonPainter({required this.buttonBg, required this.color});

  final Color buttonBg;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = size.width;
    final center = Offset(box / 2, box / 2);

    final disc = box * 0.8;
    canvas.drawCircle(center, disc / 2, Paint()..color = color);

    final mask = box * 0.62;
    final maskCenter = center + Offset(box * 0.16, -box * 0.12);
    canvas.drawCircle(maskCenter, mask / 2, Paint()..color = buttonBg);
  }

  @override
  bool shouldRepaint(_MoonPainter oldDelegate) =>
      oldDelegate.buttonBg != buttonBg || oldDelegate.color != color;
}
