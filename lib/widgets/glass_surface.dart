import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// 液态玻璃底栏的着色器入口。
///
/// `ImageFilter.shader` 只有 Impeller 支持，Skia 上调用会直接抛
/// `UnsupportedError`。所以这里先问 `isShaderFilterSupported`：拿不到程序
/// 就让底栏退回模糊版，绝不在启动路径上崩。
class GlassShaderStore {
  GlassShaderStore._();

  static ui.FragmentProgram? _program;
  static bool _tried = false;

  /// 折射是否真的能跑（Impeller 且着色器编译通过）
  static bool get available => _program != null;

  static ui.FragmentProgram? get program => _program;

  /// 在 `runApp` 之前 await 一次，避免首帧先画模糊版再跳到玻璃版。
  static Future<void> warmUp() async {
    if (_tried) return;
    _tried = true;
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset(
        'shaders/liquid_glass.frag',
      );
    } catch (error, stack) {
      debugPrint('液态玻璃着色器加载失败，底栏使用模糊降级：$error\n$stack');
      _program = null;
    }
  }
}

/// 玻璃本体：先用一层 `BackdropFilter` 把背后内容糊掉，再让着色器在这一层
/// 之上做折射、分通道色散、背景亮度染色和边缘高光，图标文字叠在最上面。
///
/// 几何必须实测：`FlutterFragCoord()` 给的是全局屏幕坐标，`u_size` 是整屏
/// backdrop 的快照尺寸，都不是玻璃自己的矩形。所以这里用 renderObject 的
/// 全局位置和尺寸算出物理像素矩形，再传给着色器。
class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    required this.fill,
    required this.radiusDp,
    required this.thicknessDp,
    required this.child,
  });

  /// 玻璃体染色（含 alpha），深浅两套由调用方按主题给
  final Color fill;

  /// 圆角半径（dp）
  final double radiusDp;

  /// 边缘折射带厚度（dp）：这一段里背景会被弯折，再往里就是纯磨砂
  final double thicknessDp;

  final Widget child;

  /// 折射率：玻璃/空气
  static const double refractiveIndex = 1.5;

  /// 虚拟光源，左上 45°
  static const double lightAngle = -0.785398;

  /// 残余磨砂：玻璃后面仍是被糊过的，只是比纯模糊版轻
  static const double blurSigma = 18;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  ui.FragmentShader? _shader;
  ui.ImageFilter? _filter;

  /// 玻璃左上角的全局物理像素坐标
  Offset _originPx = Offset.zero;

  /// 玻璃的物理像素尺寸
  Size _boxPx = Size.zero;

  /// 当前设备的像素比，dp 参数按它换成物理像素
  double _dpr = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  @override
  void didUpdateWidget(covariant GlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 换肤会改 fill：uniform 跟着改，滤镜对象也重建一次，避免缓存住旧色
    if (oldWidget.fill != widget.fill ||
        oldWidget.radiusDp != widget.radiusDp ||
        oldWidget.thicknessDp != widget.thicknessDp) {
      _buildFilter();
    }
  }

  /// 首帧之后量一次位置与尺寸。位置只在窗口变化时才会变，比对后再重建。
  void _measure(Duration _) {
    if (!mounted) return;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final Offset origin = box.localToGlobal(Offset.zero) * dpr;
    final Size size = box.size * dpr;
    if (origin == _originPx && size == _boxPx && dpr == _dpr) return;
    _originPx = origin;
    _boxPx = size;
    _dpr = dpr;
    _buildFilter();
    setState(() {});
  }

  void _buildFilter() {
    final ui.FragmentProgram? program = GlassShaderStore.program;
    if (program == null || _boxPx.isEmpty) return;
    final ui.FragmentShader shader = _shader ??= program.fragmentShader();

    final double thicknessPx = widget.thicknessDp * _dpr;
    final double radiusPx = widget.radiusDp * _dpr;

    // 引擎占住前两个 float 槽（u_size）和第一个 sampler（backdrop），
    // 自定义参数从索引 2 起依次向后排。
    shader
      ..setFloat(2, _originPx.dx)
      ..setFloat(3, _originPx.dy)
      ..setFloat(4, _boxPx.width)
      ..setFloat(5, _boxPx.height);
    shader
      ..setFloat(6, widget.fill.r)
      ..setFloat(7, widget.fill.g)
      ..setFloat(8, widget.fill.b)
      ..setFloat(9, widget.fill.a);
    shader
      ..setFloat(10, thicknessPx)
      ..setFloat(11, GlassSurface.refractiveIndex)
      ..setFloat(12, GlassSurface.lightAngle)
      ..setFloat(13, radiusPx);

    _filter = ui.ImageFilter.shader(shader);
  }

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
    _filter = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final ui.ImageFilter? filter = _filter;
    if (filter == null) {
      // 几何还没测出来（首帧）：先不铺玻璃，别画一块错位的色块
      return widget.child;
    }
    // 两层：内层用原生高斯把背景糊掉（质量好、不会出现稀疏取样的重影），
    // 外层着色器在「已糊过」的画面上做轻微折射、染色和边缘高光。
    return BackdropFilter(
      filter: filter,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: GlassSurface.blurSigma,
          sigmaY: GlassSurface.blurSigma,
        ),
        child: widget.child,
      ),
    );
  }
}
