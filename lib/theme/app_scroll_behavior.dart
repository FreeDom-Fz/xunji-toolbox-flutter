import 'package:flutter/material.dart';

/// 全站滚动统一走 iOS 的橡皮筋，并去掉 Android 默认的拉伸辉光。
///
/// 两件事：
/// 1. Android 默认的 `ClampingScrollPhysics` 滚到边界直接停住，手指推不动；
///    iOS 的 `BouncingScrollPhysics` 还能拽出一段再弹回。这个差异第一次滑动
///    就能感觉到，比配色和圆角更早暴露「不是 iOS」。
/// 2. `buildOverscrollIndicator` 默认在 Android 上画一道蓝色辉光（Material 3
///    是边缘拉伸），iOS 语汇里没有这个东西，直接返回 child 把它关掉。
///
/// 挂 `AlwaysScrollableScrollPhysics` 是有意的：iOS 里内容不满一屏的列表
/// 也能拉出橡皮筋（设置页就是这样），这是它的固有行为，不是缺陷。
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
