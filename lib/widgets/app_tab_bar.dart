import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'glass_surface.dart';

class AppTabItem {
  const AppTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// 底部导航：浮在内容之上的液态玻璃条。
///
/// 玻璃由 `GlassSurface` 里的一次 `BackdropFilter(ImageFilter.shader)` 画出：
/// 背景先模糊，再按圆角 SDF 的法线做折射位移、分通道色散、背景亮度染色
/// 和菲涅尔边缘高光。拿不到着色器（非 Impeller）时退回「模糊 + 半透明填充
/// + 细边」的降级版，外观一致但边缘不会被压弯。
///
/// 选中指示器是一块可以横向拖动的白色胶囊，它和三个标签分属两层：
/// 胶囊只受 `_pos` 驱动，标签的高亮只受「胶囊与它的重叠」驱动。因此
/// 拖到两个标签中间时两个都会亮，跟页面当前停在哪一页无关。
/// 页面切换的时机由交互方式决定：点按立刻切，拖动要等胶囊落定才切。
class AppTabBar extends StatefulWidget {
  const AppTabBar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.palette,
    required this.items,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final AppPalette palette;
  final List<AppTabItem> items;

  static const double height = 64;

  /// 胶囊：半径等于条高的一半。iOS 26 的底栏是纯胶囊，不是圆角矩形
  static const double radius = 32;

  /// 选中胶囊相对条边的留白：选中底不贴边，四周各缩 4
  static const double itemInset = 4;

  /// 选中胶囊的白色抬高浓度：清透档下背景会明显透上来，选中项必须最实，
  /// 否则文字要跟透过来的内容抢注意力。
  ///
  /// 深色只给 0.10（曾 0.14）：栏体压暗以后，0.14 的胶囊在一层近黑玻璃上
  /// 是一块亮度齐平的浅灰垫子，端上看着像贴了块塑料片。降到 0.10 之后再
  /// 叠一道自上而下衰减的高光（见 build 里的 sheen），胶囊上亮下暗，
  /// 才像光从玻璃里透出来，而不是颜色涂上去的
  static const double selectedWhiteAlphaLight = 0.85;
  static const double selectedWhiteAlphaDark = 0.10;

  /// 玻璃体染色浓度：深色模式靠它补「体亮度」（纯黑背景下乘法提亮无效，
  /// 必须做加法项），浅色模式只当降级分支的半透明底
  static const double darkFillAlpha = 0.54;
  static const double lightFillAlpha = 0.62;

  /// 染色层的 key：换肤测试靠它取「底栏这一刻的实际底色」
  static const ValueKey<String> fillKey = ValueKey<String>('tab_bar_fill');

  /// 指示器容器的 key：换肤测试靠它取「选中胶囊这一刻的实际底色」
  static const ValueKey<String> indicatorKey =
      ValueKey<String>('tab_bar_indicator');

  /// 标签图标尺寸：HIG 给方形 glyph 的目标尺寸（常规标签栏视觉为 25pt）
  static const double iconSize = 23;

  /// 拖动松手后的吸附：k500 / ζ0.78。手腕已经表达过目的地，落得准比落得软重要，
  /// 约 200ms 到位、几乎不过冲
  static const SpringDescription settleSpring = SpringDescription(
    mass: 1,
    stiffness: 500,
    damping: 34.8,
  );

  /// 点按后的滑行：k300 / ζ0.62，约 400ms，末尾带一点过冲。
  /// 这是主动操作，允许有动作感；页面此时已经切完，不会显得拖延
  static const SpringDescription tapSpring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 21.5,
  );

  @override
  State<AppTabBar> createState() => _AppTabBarState();
}

class _AppTabBarState extends State<AppTabBar>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  /// 胶囊左边相对条内原点的位置（已含 itemInset），单位 dp
  double _pos = 0;

  /// 手指未夹取边界前的原始位置：卡在左右边界时仍保留超出量，
  /// 这样往回拖能立刻响应，而不是先抵消掉一段死区
  double _raw = 0;

  double _from = 0;
  double _to = 0;

  /// 单个标签格宽（条内宽 / 项数）。首帧前为 0
  double _cell = 0;

  bool _dragging = false;
  bool _pendingSelect = false;
  int _animIndex = -1;

  SpringSimulation? _sim;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部切换（不是本次手势触发的）：直接落位，避免胶囊停在旧位置。
    // 手势触发的切换已经在 _animateTo 里登记了 _animIndex，这里跳过
    if (oldWidget.selected != widget.selected &&
        !_dragging &&
        _animIndex != widget.selected &&
        _cell > 0) {
      _pos = _targetOf(widget.selected);
      _raw = _pos;
      _to = _pos;
    }
  }

  double _targetOf(int index) => AppTabBar.itemInset + index * _cell;

  int _nearest(double pos) {
    if (_cell <= 0) return 0;
    final int i = ((pos - AppTabBar.itemInset) / _cell).round();
    return i.clamp(0, widget.items.length - 1);
  }

  int _indexAt(double dx) {
    if (_cell <= 0) return -1;
    return (dx / _cell).floor().clamp(0, widget.items.length - 1);
  }

  /// 弹簧动画：在真实像素空间跑，便于控制到位精度
  void _animateTo(
    int index,
    SpringDescription spring, {
    double velocity = 0,
  }) {
    final double target = _targetOf(index);
    _animIndex = index;
    _to = target;
    if ((target - _pos).abs() < 0.5) {
      _pos = target;
      _raw = target;
      _finishSettle();
      return;
    }
    _from = _pos;
    _sim = SpringSimulation(spring, _from, _to, velocity);
    _ticker.stop();
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final SpringSimulation? sim = _sim;
    if (sim == null) {
      _ticker.stop();
      return;
    }
    final double t = elapsed.inMicroseconds / 1e6;
    final double x = sim.x(t);
    setState(() {
      _pos = x;
      _raw = x;
    });
    // 自带 tolerance 是 0.001px，在这个尺度上永远等不到，按视觉静止判定收尾
    if ((x - _to).abs() < 0.6 || t > 1.5) {
      _ticker.stop();
      setState(() {
        _pos = _to;
        _raw = _to;
      });
      _finishSettle();
    }
  }

  void _finishSettle() {
    final int i = _animIndex;
    if (_pendingSelect && i >= 0 && i != widget.selected) {
      widget.onSelect(i);
    }
    _pendingSelect = false;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = widget.palette;
    final bool dark = Theme.of(context).brightness == Brightness.dark;

    // 染色：深色压暗取容器色、浅色偏白，才能在两种背景下都读成玻璃
    final Color fill = dark
        ? p.surfaceContainer.withValues(alpha: AppTabBar.darkFillAlpha)
        : Colors.white.withValues(alpha: AppTabBar.lightFillAlpha);
    final Color hairline = dark
        ? const Color(0x1FFFFFFF)
        : const Color(0x22000000);

    final Widget body = LayoutBuilder(
      builder: (BuildContext ctx, BoxConstraints cs) {
        final double cell = cs.maxWidth / widget.items.length;
        if (_cell != cell && cell > 0) {
          final bool first = _cell == 0;
          _cell = cell;
          if (first) {
            // 首帧：安放到当前选中项，不做动画
            _pos = AppTabBar.itemInset + widget.selected * cell;
            _raw = _pos;
            _to = _pos;
          } else {
            _pos = _pos.clamp(
              AppTabBar.itemInset,
              AppTabBar.itemInset + (widget.items.length - 1) * cell,
            );
            _raw = _pos;
            _to = _pos;
          }
        }

        final double capsuleWidth = math.max(cell - AppTabBar.itemInset * 2, 0);

        return Stack(
          children: <Widget>[
            // 指示器在下：一块可以横向移动的白胶囊
            if (cell > 1)
              Positioned(
                left: _pos,
                top: AppTabBar.itemInset,
                width: capsuleWidth,
                height: AppTabBar.height - AppTabBar.itemInset * 2,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: AppTabBar.indicatorKey,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: dark
                            ? AppTabBar.selectedWhiteAlphaDark
                            : AppTabBar.selectedWhiteAlphaLight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      // 浅色下胶囊本身就是白 0.85、已经顶到亮度上限，想让它从
                      // 同样接近白的栏体里立起来，只能靠边缘定义而不是继续加白。
                      // 这道 0.8px 的极淡暗边是 iOS 26 选中胶囊的做法：不改变
                      // 胶囊亮度，只给它一条轮廓线，滚到纯白内容上也不会消失。
                      // 深色只留 5% 的极淡白边：玻璃里一块受光的区域没有硬边，
                      // 轮廓是靠自身渐亮区分出来的，描一圈亮线就成贴纸边了
                      border: Border.all(
                        color: dark
                            ? const Color(0x0DFFFFFF)
                            : const Color(0x14000000),
                        width: 0.8,
                      ),
                    ),
                    // 深色胶囊的受光：一团从左上方打进来的柔光，往下、往右收掉。
                    // 用径向而不是线性渐变，是因为光在胶囊里是聚成一块的：线性
                    // 渐变会把它铺成上下两条同宽的色带，仍然像贴片
                    child: dark
                        ? const DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.all(
                                Radius.circular(28),
                              ),
                              gradient: RadialGradient(
                                center: Alignment(-0.45, -0.95),
                                radius: 1.05,
                                stops: <double>[0, 0.55, 1],
                                colors: <Color>[
                                  Color(0x1EFFFFFF),
                                  Color(0x0CFFFFFF),
                                  Color(0x00FFFFFF),
                                ],
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            // 标签在上：高亮只看「胶囊是否压到自己身上」
            Row(
              children: <Widget>[
                for (int i = 0; i < widget.items.length; i++)
                  Expanded(
                    child: _TabItem(
                      key: ValueKey<String>(
                        'tab_${i}_${widget.items[i].label}',
                      ),
                      item: widget.items[i],
                      highlighted: _overlaps(i, cell),
                      dark: dark,
                      palette: p,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        // 左右外边距：iOS 26 浮动胶囊在 393pt 屏上是 21，折算到 360dp 约 19
        padding: const EdgeInsets.symmetric(horizontal: 19),
        child: SizedBox(
          height: AppTabBar.height,
          // 不画外投影：底栏靠玻璃自身的细白线与亮度差和内容分离，
          // 加了投影反而会显脏（见 LiquidGlass-Pack v2 参数表「阴影」一栏）
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTabBar.radius),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (TapUpDetails d) {
                if (_dragging) return;
                final int i = _indexAt(d.localPosition.dx);
                if (i < 0) return;
                // 点按：页面立刻切，胶囊随后滑过去。先起动画再通知外部，
                // 这样父组件若在同一帧重建，didUpdateWidget 已经能读到 _animIndex
                _pendingSelect = false;
                _animateTo(i, AppTabBar.tapSpring);
                if (i != widget.selected) widget.onSelect(i);
              },
              onHorizontalDragStart: (DragStartDetails d) {
                _dragging = true;
                _pendingSelect = false;
                _ticker.stop();
                _sim = null;
              },
              onHorizontalDragUpdate: (DragUpdateDetails d) {
                if (!_dragging) return;
                final double minX = AppTabBar.itemInset;
                final double maxX = AppTabBar.itemInset +
                    (widget.items.length - 1) * _cell;
                _raw += d.delta.dx;
                setState(() => _pos = _raw.clamp(minX, maxX));
              },
              onHorizontalDragCancel: () {
                if (!_dragging) return;
                _dragging = false;
                _pendingSelect = true;
                _animateTo(_nearest(_pos), AppTabBar.settleSpring);
              },
              onHorizontalDragEnd: (DragEndDetails d) {
                if (!_dragging) return;
                _dragging = false;
                // 拖动：胶囊先落，落定那一刻才切页面。
                // 松手这一下给一次轻触觉：iOS 标签栏在吸附落位时就有这一下，
                // 它比视觉更早告诉用户「这一格接住了」
                HapticFeedback.lightImpact();
                _pendingSelect = true;
                _animateTo(
                  _nearest(_pos),
                  AppTabBar.settleSpring,
                  velocity: d.primaryVelocity ?? 0,
                );
              },
              child: GlassShaderStore.available
                  ? GlassSurface(
                      key: AppTabBar.fillKey,
                      fill: fill,
                      radiusDp: AppTabBar.radius,
                      dark: dark,
                      child: body,
                    )
                  : BackdropFilter(
                      // 降级：没有 Impeller 就没有折射，只做磨砂 + 填充 + 细边
                      filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: DecoratedBox(
                        key: AppTabBar.fillKey,
                        decoration: BoxDecoration(
                          color: fill,
                          border: Border.all(color: hairline),
                        ),
                        child: body,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// 胶囊是否压在了第 i 格的图标上。
  ///
  /// 判定区不是整格（整格宽约 107dp），而是图标本体那 23dp：图标居中在格子
  /// 正中，离格边还有四十来个 dp，按整格算会出现「胶囊刚蹭到一个格的边、
  /// 离图标还很远，图标就先亮了」。按图标算才是「压上去才亮」。
  ///
  /// 判定用的位置不是胶囊的瞬时坐标：拖动时跟手指，其余时候用动画目标。
  /// 弹簧的过冲会让胶囊滑到位后往外探出约 9dp（tapSpring 的 ζ=0.62 对应
  /// 8.4% 过冲），若按瞬时坐标判定，探出那一下会压进隔壁图标，
  /// 让第三个标签闪一下 —— 过冲只该是胶囊自己的质感，不该顺手点亮别人。
  bool _overlaps(int i, double cell) {
    final double anchor = _dragging ? _pos : _to;
    final double capsuleLeft = anchor;
    final double capsuleRight =
        anchor + math.max(cell - AppTabBar.itemInset * 2, 0);
    final double iconCenter = (i + 0.5) * cell;
    final double iconHalf = AppTabBar.iconSize / 2;
    final double overlap =
        math.min(capsuleRight, iconCenter + iconHalf) -
            math.max(capsuleLeft, iconCenter - iconHalf);
    // 0.5dp 容差：贴边时浮点误差会让高亮在边界上闪
    return overlap > 0.5;
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    super.key,
    required this.item,
    required this.highlighted,
    required this.dark,
    required this.palette,
  });

  final AppTabItem item;
  final bool highlighted;
  final bool dark;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final Color active = palette.brandBlueDark;
    final Color inactive = palette.textSecondary;

    return Semantics(
      button: true,
      selected: highlighted,
      label: item.label,
      child: Padding(
        padding: const EdgeInsets.all(AppTabBar.itemInset),
        child: Center(
          child: TweenAnimationBuilder<double>(
            // 颜色补间，图标形态本身是硬切（outlined / filled 两套 IconData
            // 无法插值）。拖动时这个值每帧都在变，颜色因此总慢半拍，正好
            // 形成「胶囊先到、字形后亮」的缓冲，不会比胶囊更早抢注意力
            tween: Tween<double>(end: highlighted ? 1 : 0),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            builder: (BuildContext ctx, double t, Widget? _) {
              final Color color = Color.lerp(inactive, active, t) ?? inactive;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // 图标 23：HIG 给方形 glyph 的目标尺寸，常规标签栏视觉为 25。
                  // 高亮的判定区间也正好是这个宽度，见 _overlaps
                  Icon(
                    highlighted ? item.activeIcon : item.icon,
                    size: AppTabBar.iconSize,
                    color: color,
                    // 测试靠这个 key 取「某一格这一刻的实际颜色」，
                    // 用来验证过冲不会把隔壁点亮
                    key: ValueKey<String>('tab_icon_${item.label}'),
                  ),
                  const SizedBox(height: 2),
                  // 字号 10、字重统一 Medium：iOS 标签栏就是这个口径，
                  // 选中只靠颜色和胶囊底区分，不额外加粗
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
