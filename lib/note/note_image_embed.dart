import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../data/note_quill_bridge.dart';
import '../i18n/app_language.dart';
import '../theme/app_theme.dart';

/// 本地图片块的渲染器：flutter_quill 只认 URL，本地文件路径要靠自定义 embed。
///
/// 宽度用页面正文宽度算死，缓存按设备像素比取，避免大图在滚动时反复解码。
class NoteImageEmbedBuilder extends q.EmbedBuilder {
  const NoteImageEmbedBuilder({
    required this.width,
    required this.palette,
    required this.onTap,
    required this.onLongPress,
  });

  final double width;
  final AppPalette palette;
  final ValueChanged<String> onTap;
  final ValueChanged<String> onLongPress;

  @override
  String get key => kNoteImageEmbedType;

  @override
  bool get expanded => true;

  @override
  Widget build(BuildContext context, q.EmbedContext embedContext) {
    final data = embedContext.node.value.data;
    final path = data is String ? data : '';
    final file = File(path);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (width * devicePixelRatio).round();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: GestureDetector(
        onTap: () => onTap(path),
        onLongPress: () => onLongPress(path),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: file.existsSync()
              ? Image.file(
                  file,
                  width: width,
                  fit: BoxFit.fitWidth,
                  cacheWidth: cacheWidth,
                  alignment: Alignment.centerLeft,
                )
              : Container(
                  width: width,
                  height: 120,
                  alignment: Alignment.center,
                  color: palette.surfaceContainer,
                  child: Text(
                    LanguageStore.instance.isEnglish ? 'Image missing' : '图片已丢失',
                    style: TextStyle(color: palette.textTertiary),
                  ),
                ),
        ),
      ),
    );
  }
}
