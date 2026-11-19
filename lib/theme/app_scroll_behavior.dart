import 'package:flutter/material.dart';

/// 只做一件事：去掉 Android 默认的滚动边缘辉光/拉伸。
///
/// 物理交给平台默认（Android 是 `ClampingScrollPhysics`）：滚到顶或到底直接
/// 停住，手指再推也不动、松手也不回弹。之前这里挂过
/// `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`（iOS 的
/// 橡皮筋），端上表现为滚到边界还能继续拽出一段空白、松手弹回去，用起来像
/// 「被吸附住、滑不动」，已按用户要求撤掉。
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
