import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/note_doc.dart';
import '../i18n/app_language.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/note_export_card.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 「以图片形式分享」的预览页：把便签渲染成一张长图，用户确认后再交给系统分享面板。
/// 真正的截图在点「分享图片」时从 RepaintBoundary 里取，所以预览看到什么样，发出去就是什么样。
class NoteSharePreviewPage extends StatefulWidget {
  const NoteSharePreviewPage({super.key, required this.title, required this.updatedAt, required this.doc});

  final String title;
  final int updatedAt;
  final NoteDoc doc;

  @override
  State<NoteSharePreviewPage> createState() => _NoteSharePreviewPageState();
}

class _NoteSharePreviewPageState extends State<NoteSharePreviewPage> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _cardKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        _snack(_s('生成分享图片失败了', 'Could not create the image'));
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = data?.buffer.asUint8List();
      if (bytes == null || bytes.isEmpty) {
        _snack(_s('生成分享图片失败了', 'Could not create the image'));
        return;
      }
      final ok = await ShareService.shareImage(
        title: widget.title.trim().isEmpty ? _s('未命名', 'Untitled') : widget.title,
        bytes: bytes,
      );
      if (!ok) {
        _snack(_s('当前设备没有可用的分享面板', 'No share sheet available on this device'));
      }
    } on PlatformException catch (error) {
      _snack(error.message ?? _s('分享失败了', 'Sharing failed'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _snack(String message) {
    if (!mounted) {
      return;
    }
    AppToast.show(context,
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final title = widget.title.trim().isEmpty ? _s('未命名', 'Untitled') : widget.title;
    return Scaffold(
      backgroundColor: palette.brandBlueDark,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.brandBlueDark, palette.brandBlue],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      tooltip: _s('返回', 'Back'),
                      icon: const Icon(Icons.arrow_back, size: 22, color: Colors.white),
                      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                      padding: EdgeInsets.zero,
                    ),
                    const Spacer(),
                    Text(
                      _s('分享笔记', 'Share note'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _busy ? null : _share,
                      tooltip: _s('分享图片', 'Share image'),
                      icon: const Icon(Icons.share_outlined, size: 22, color: Colors.white),
                      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: RepaintBoundary(
                          key: _cardKey,
                          child: NoteExportCard(
                            title: title,
                            updatedAt: widget.updatedAt,
                            doc: widget.doc,
                            palette: palette,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _share,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: palette.brandBlueDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    icon: _busy
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: palette.brandBlueDark),
                          )
                        : const Icon(Icons.share_outlined, size: 18),
                    label: Text(_busy ? _s('正在生成图片…', 'Creating image…') : _s('分享图片', 'Share image')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
