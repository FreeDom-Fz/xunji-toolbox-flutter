import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../services/mistake_native.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 裁剪页：拖动四角/整体，只用框内的部分
///
/// 只做一件事：给用户一个能看得清的裁剪框，确认后交给原生「按比例裁 + 压到
/// 长边 1600 / JPEG 80」。不在这里做旋转、滤镜，避免把简单事做复杂。
class MistakeCropPage extends StatefulWidget {
  const MistakeCropPage({super.key, required this.rawPath, required this.outName, this.label = '题干'});

  /// 刚拍/刚选出来的原图绝对路径
  final String rawPath;

  /// 落盘文件名（不含扩展名），由录入页按题目 id 生成
  final String outName;
  final String label;

  @override
  State<MistakeCropPage> createState() => _MistakeCropPageState();
}

enum _DragMode { none, move, topLeft, topRight, bottomLeft, bottomRight }

class _MistakeCropPageState extends State<MistakeCropPage> {
  double? _aspect;
  Rect _crop = const Rect.fromLTRB(0.06, 0.06, 0.94, 0.94);
  _DragMode _mode = _DragMode.none;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _readAspect();
  }

  Future<void> _readAspect() async {
    try {
      final Uint8List bytes = await File(widget.rawPath).readAsBytes();
      final ui.Codec codec = await ui.instantiateImageCodec(bytes, targetWidth: 720);
      final ui.FrameInfo frame = await codec.getNextFrame();
      final double aspect = frame.image.width / frame.image.height;
      frame.image.dispose();
      codec.dispose();
      if (mounted) setState(() => _aspect = aspect);
    } catch (_) {
      if (mounted) setState(() => _aspect = 0.75);
    }
  }

  void _startDrag(DragStartDetails details, Size area) {
    final Offset local = details.localPosition;
    final Rect px = Rect.fromLTRB(
      _crop.left * area.width,
      _crop.top * area.height,
      _crop.right * area.width,
      _crop.bottom * area.height,
    );
    const double hit = 34;
    if ((local - px.topLeft).distance <= hit) {
      _mode = _DragMode.topLeft;
    } else if ((local - px.topRight).distance <= hit) {
      _mode = _DragMode.topRight;
    } else if ((local - px.bottomLeft).distance <= hit) {
      _mode = _DragMode.bottomLeft;
    } else if ((local - px.bottomRight).distance <= hit) {
      _mode = _DragMode.bottomRight;
    } else if (px.contains(local)) {
      _mode = _DragMode.move;
    } else {
      _mode = _DragMode.none;
    }
  }

  void _onDrag(DragUpdateDetails details, Size area) {
    if (_mode == _DragMode.none || area.width <= 0 || area.height <= 0) return;
    final double dx = details.delta.dx / area.width;
    final double dy = details.delta.dy / area.height;
    const double minSize = 0.18;
    Rect next = _crop;
    switch (_mode) {
      case _DragMode.topLeft:
        next = Rect.fromLTRB(
          (_crop.left + dx).clamp(0.0, _crop.right - minSize),
          (_crop.top + dy).clamp(0.0, _crop.bottom - minSize),
          _crop.right,
          _crop.bottom,
        );
      case _DragMode.topRight:
        next = Rect.fromLTRB(
          _crop.left,
          (_crop.top + dy).clamp(0.0, _crop.bottom - minSize),
          (_crop.right + dx).clamp(_crop.left + minSize, 1.0),
          _crop.bottom,
        );
      case _DragMode.bottomLeft:
        next = Rect.fromLTRB(
          (_crop.left + dx).clamp(0.0, _crop.right - minSize),
          _crop.top,
          _crop.right,
          (_crop.bottom + dy).clamp(_crop.top + minSize, 1.0),
        );
      case _DragMode.bottomRight:
        next = Rect.fromLTRB(
          _crop.left,
          _crop.top,
          (_crop.right + dx).clamp(_crop.left + minSize, 1.0),
          (_crop.bottom + dy).clamp(_crop.top + minSize, 1.0),
        );
      case _DragMode.move:
        final double w = _crop.width;
        final double h = _crop.height;
        final double left = (_crop.left + dx).clamp(0.0, 1.0 - w);
        final double top = (_crop.top + dy).clamp(0.0, 1.0 - h);
        next = Rect.fromLTWH(left, top, w, h);
      case _DragMode.none:
        return;
    }
    setState(() => _crop = next);
  }

  void _reset() => setState(() => _crop = const Rect.fromLTRB(0.06, 0.06, 0.94, 0.94));

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String? name = await MistakeNative.processImage(
        sourcePath: widget.rawPath,
        outName: widget.outName,
        left: _crop.left,
        top: _crop.top,
        right: _crop.right,
        bottom: _crop.bottom,
      );
      if (!mounted) return;
      if (name == null) {
        setState(() => _busy = false);
        AppToast.show(context, SnackBar(content: Text(_s('这张图没能存下来，换一张试试', 'This image could not be saved; try another one'))));
        return;
      }
      Navigator.of(context).pop(name);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.show(context, SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 56,
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('crop_cancel'),
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    tooltip: _s('取消', 'Cancel'),
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                  ),
                  Expanded(
                    child: Text(
                      _s('裁剪${widget.label}', 'Crop ${widget.label}'),
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : _reset,
                    tooltip: _s('重置裁剪框', 'Reset the crop box'),
                    icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70, size: 21),
                  ),
                  TextButton(
                    key: const ValueKey<String>('crop_confirm'),
                    onPressed: _busy ? null : _confirm,
                    child: Text(
                      _busy ? _s('处理中…', 'Processing…') : _s('完成', 'Done'),
                      style: TextStyle(color: palette.brandBlue, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double aspect = _aspect ?? 0.75;
                  final Size area = _containSize(Size(constraints.maxWidth, constraints.maxHeight), aspect);
                  return Center(
                    child: SizedBox(
                      width: area.width,
                      height: area.height,
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: Image.file(
                              File(widget.rawPath),
                              fit: BoxFit.fill,
                              cacheWidth: (area.width * MediaQuery.devicePixelRatioOf(context)).round(),
                              errorBuilder: (_, _, _) => ColoredBox(
                                color: Colors.black26,
                                child: Center(
                                  child: Text(_s('这张图读不出来', 'This image cannot be read'), style: const TextStyle(color: Colors.white70)),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (DragStartDetails d) => _startDrag(d, area),
                              onPanUpdate: (DragUpdateDetails d) => _onDrag(d, area),
                              onPanEnd: (_) => _mode = _DragMode.none,
                              child: CustomPaint(
                                painter: _CropPainter(crop: _crop, accent: palette.brandBlue),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Text(
                _s(
                  '拖动四角框住题干，确认后自动压到长边 1600、JPEG 80。框外的部分不会保留。',
                  'Drag the corners around the question; on confirm it is resized to a 1600px long edge at JPEG 80. Anything outside the box is dropped.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.5, color: Colors.white.withValues(alpha: 0.6)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Size _containSize(Size box, double aspect) {
    if (box.width <= 0 || box.height <= 0) return Size.zero;
    double w = box.width;
    double h = w / aspect;
    if (h > box.height) {
      h = box.height;
      w = h * aspect;
    }
    return Size(w, h);
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter({required this.crop, required this.accent});

  final Rect crop;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    final Rect picked = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    final Path outside = Path.combine(PathOperation.difference, Path()..addRect(full), Path()..addRect(picked));
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.55));

    final Paint border = Paint()
      ..color = accent
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawRect(picked, border);

    final Paint grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1;
    for (int i = 1; i <= 2; i++) {
      final double x = picked.left + picked.width * i / 3;
      final double y = picked.top + picked.height * i / 3;
      canvas.drawLine(Offset(x, picked.top), Offset(x, picked.bottom), grid);
      canvas.drawLine(Offset(picked.left, y), Offset(picked.right, y), grid);
    }

    final Paint handle = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;
    const double r = 9;
    for (final Offset corner in <Offset>[picked.topLeft, picked.topRight, picked.bottomLeft, picked.bottomRight]) {
      canvas.drawCircle(corner, r, handle);
      canvas.drawCircle(
        corner,
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) => old.crop != crop || old.accent != accent;
}
