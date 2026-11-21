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
/// 之上做窄带折射、分通道色散、细白边和顶部纵向冷光，图标文字叠在最上面。
///
/// 几何必须实测：`FlutterFragCoord()` 给的是全局屏幕坐标，`u_size` 是整屏
/// backdrop 的快照尺寸，都不是玻璃自己的矩形。所以这里用 renderObject 的
/// 全局位置和尺寸算出物理像素矩形，再传给着色器。
class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    required this.fill,
    required this.radiusDp,
    required this.dark,
    required this.child,
  });

  /// 玻璃体染色（含 alpha），深浅两套由调用方按主题给
  final Color fill;

  /// 圆角半径（dp）
  final double radiusDp;

  /// 深色模式：着色器据此切换底色公式与白线颜色
  final bool dark;

  final Widget child;

  /// 折射带宽（dp）：这一段里背景会被弯折，再往里就是纯磨砂。
  /// 底栏只有 64dp 高，带宽取 24 时中间仍留一段平直区。
  static const double bandDp = 24;

  /// 最大折射位移（dp）：背景是「离散卡片和文字」而非连续渐变时，位移一大
  /// 就会把邻行的亮块整块拉进玻璃，表现为一块脏斑，所以只取条高的 1/6
  static const double strengthDp = 10;

  /// 色散位移（dp）：只在最外一两像素起作用，越大越容易在内容硬边上出彩雾
  static const double chromaDp = 4;

  /// 白线宽度（dp）：等距细线才有「锐」的边缘，光束画粗就变回光晕
  static const double edgeWidthDp = 1.5;

  /// 白线不透明度
  static const double edgeOpacity = 0.85;

  /// 虚拟光源，左上 45°
  static const double lightAngle = -0.785398;

  /// 残余磨砂：清透型取向，σ3 把文字的笔画化开、留下方块和行的位置感。
  /// σ2 时笔画还完整，透上来会跟标签抢注意力；σ8 以上就只剩均值，没有内容感
  static const double blurSigma = 3;

  /// 深色下的磨砂：σ8。深色底上白字与近黑底的对比是 12:1 量级，压暗之后
  /// 笔画仍然认得出，「关于我们」这类标题会从标签底下透出来跟「主页」打架。
  /// 深色因此多糊一档，只留行块的位置感，不留字形
  static const double darkBlurSigma = 8;

  /// 光学参数按 `min(设备像素比, 2)` 换算：3 倍屏不封顶会明显加重 GPU 负担
  static const double pixelRatioCap = 2;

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

  /// 当前设备像素比
  double _dpr = 1;

  /// 所在路由的次级动画：有页面压到上面时它会开始动
  Animation<double>? _routeSecondary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 换肤页是 push 上来的：Cupertino 转场会把当前页整体左推三分之一屏，
    // 而那时候「我的」页正好在重建（主题变了），这一帧量到的全局坐标是
    // 转场途中的临时值。转场结束后没有别的重建，滤镜就一直用那个临时
    // 坐标画 —— 玻璃只画在左三分之二，右边原样还回背景，底栏看着像断了。
    // 所以挂到路由的次级动画上：转场期间逐帧补量，落定那一帧正好量到真位置。
    final Animation<double>? secondary =
        ModalRoute.of(context)?.secondaryAnimation;
    if (secondary != _routeSecondary) {
      _routeSecondary?.removeListener(_remeasure);
      _routeSecondary = secondary;
      _routeSecondary?.addListener(_remeasure);
    }
  }

  /// 转场期间补一次测量：位置没变的话 `_measure` 自己会跳过
  void _remeasure() {
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  @override
  void didUpdateWidget(covariant GlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 换肤会改 fill 与 dark：uniform 跟着改，滤镜对象也重建一次，避免缓存住旧色
    if (oldWidget.fill != widget.fill ||
        oldWidget.radiusDp != widget.radiusDp ||
        oldWidget.dark != widget.dark) {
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

    // 几何量必须用真实像素比：圆角要与外层 ClipRRect 的裁剪严丝合缝
    final double radiusPx = widget.radiusDp * _dpr;
    // 光学量封顶 2 倍，3 倍屏上按 2 倍算
    final double optical = _dpr > GlassSurface.pixelRatioCap
        ? GlassSurface.pixelRatioCap
        : _dpr;
    final double bandPx = GlassSurface.bandDp * optical;
    final double strengthPx = GlassSurface.strengthDp * optical;
    final double chromaPx = GlassSurface.chromaDp * optical;
    final double edgeWidthPx = GlassSurface.edgeWidthDp * optical;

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
      ..setFloat(10, bandPx)
      ..setFloat(11, strengthPx)
      ..setFloat(12, chromaPx)
      ..setFloat(13, radiusPx);
    shader
      ..setFloat(14, edgeWidthPx)
      ..setFloat(15, GlassSurface.edgeOpacity)
      ..setFloat(16, GlassSurface.lightAngle)
      ..setFloat(17, widget.dark ? 1 : 0);

    _filter = ui.ImageFilter.shader(shader);
  }

  @override
  void dispose() {
    _routeSecondary?.removeListener(_remeasure);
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
    // 外层着色器在「已糊过」的画面上做折射、色散和边缘处理。
    final double sigma = widget.dark
        ? GlassSurface.darkBlurSigma
        : GlassSurface.blurSigma;
    return BackdropFilter(
      filter: filter,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: widget.child,
      ),
    );
  }
}
