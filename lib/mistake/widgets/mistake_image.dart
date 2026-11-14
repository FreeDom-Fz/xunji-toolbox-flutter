import 'dart:io';

import 'package:flutter/material.dart';

import '../services/mistake_native.dart';
import '../../theme/app_theme.dart';

/// 错题图缩略：文件名 → 私有目录里的绝对路径
///
/// 图片没落盘、目录拿不到、文件被清理时统一显示「图片缺失」，不抛异常。
class MistakeImage extends StatelessWidget {
  const MistakeImage({
    super.key,
    required this.name,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 10,
  });

  final String name;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Widget placeholder = Container(
      width: width,
      height: height,
      color: palette.surfaceContainer,
      alignment: Alignment.center,
      child: Icon(Icons.image_not_supported_outlined, size: 20, color: palette.textTertiary),
    );
    if (name.isEmpty) {
      return ClipRRect(borderRadius: BorderRadius.circular(radius), child: placeholder);
    }
    return FutureBuilder<String?>(
      future: MistakeNative.pathOf(name),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        final String? path = snap.data;
        Widget child = placeholder;
        if (path != null && File(path).existsSync()) {
          final double dpr = MediaQuery.devicePixelRatioOf(context);
          final int? cacheWidth = width == null || width!.isInfinite ? null : (width! * dpr).round();
          child = Image.file(
            File(path),
            width: width,
            height: height,
            fit: fit,
            cacheWidth: cacheWidth,
            errorBuilder: (_, _, _) => placeholder,
          );
        }
        return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
      },
    );
  }
}
