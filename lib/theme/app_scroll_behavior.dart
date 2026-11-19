import 'package:flutter/material.dart';

/// 去掉 Android 的滚动边缘辉光。物理走平台默认（Clamping：到边界即停，不回弹）。
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
