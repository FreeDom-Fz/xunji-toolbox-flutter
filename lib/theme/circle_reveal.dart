import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 换肤参数：扩散与图标旋转共用一个 900ms 的控制器，各自套各自的曲线，
/// 所以两者必然同一帧起跑、同一帧收尾。
class RevealSpec {
  RevealSpec._();

  /// 圆形扩散总时长（图标半圈旋转用同一个控制器，因此同为 900ms）
  static const Duration duration = Duration(milliseconds: 900);

  /// 扩散缓动：平滑缓入缓出
  static const Curve curve = Cubic(0.4, 0.0, 0.2, 1.0);

  /// 图标半圈旋转的缓动（比扩散更“快起慢收”，转起来的段落更利落）
  static const Curve iconCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  /// 扩散半径：圆心到页面四个角的最远距离，保证铺满整屏
  static double reach(Offset center, Size size) {
    var maxDistance = 0.0;
    for (final corner in <Offset>[
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      maxDistance = math.max(maxDistance, (corner - center).distance);
    }
    return maxDistance;
  }
}

/// 只按圆心、半径裁一个圆；布局不动，可见区域在变
class CircleRevealClipper extends CustomClipper<Path> {
  const CircleRevealClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant CircleRevealClipper oldClipper) {
    return oldClipper.center != center || oldClipper.radius != radius;
  }
}
