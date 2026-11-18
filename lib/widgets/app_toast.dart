import 'dart:async';

import 'package:flutter/material.dart';

/// 全站统一的轻提示。
///
/// 替掉直接交给 `ScaffoldMessenger` 的 SnackBar，两个原因：
///
/// 1. **形态**。默认 fixed 的 SnackBar 贴死屏幕最底、左右 0 边距，14 的圆角只有
///    上面两个角看得见，下半个角被屏幕边缘裁掉。这里改成内容宽度胶囊：水平居中、
///    左右内边距各 18、上下各 11，宽度跟着文字走。
/// 2. **层级**。`ScaffoldMessenger` 是 MaterialApp 级的单例，提示渲染在底下那页的
///    Scaffold 里。设置抽屉、确认对话框都是叠在上面的另一层，提示会被它们盖住——
///    用户以为点了没反应，要把抽屉往下滑才看见。这里走 rootOverlay 插到整棵树最上层。
///
/// 位置：距屏幕底 = 有底栏 104 / 无底栏 80，再让开安全区和键盘。主界面（首页、
/// 记录、我的）浮在底栏上方，模块页（打卡、专注这些）抬到同一视觉高度，不再贴边。
///
/// 调用方式与原来一致，只是把 `ScaffoldMessenger.of(context).showSnackBar(x)`
/// 换成 `AppToast.show(context, x)`——参数仍是一个 SnackBar，所以带「撤销」的
/// 那几处不用改结构，直接生效。
class AppToast {
  AppToast._();

  /// 兜底时长：轻提示统一两秒，不跟随 SnackBar 默认的 4 秒。
  static const Duration _duration = Duration(seconds: 2);

  /// 有底栏时浮在底栏上方的高度（首页那条「再滑一次退出」就是这个位置）。
  static const double _lifted = 104;

  /// 没有底栏的模块页用的高度，比有底栏时低 24。
  static const double _plain = 80;

  static OverlayEntry? _entry;
  static final _MetricsObserver _observer = _MetricsObserver();

  /// 最近一次能判断出的「宿主有没有底栏」。抽屉、对话框里拿不到 Scaffold，
  /// 就沿用进入它们之前那页的判断，通常正好是对的。
  static bool _lastHasBottomBar = false;

  static void show(BuildContext context, SnackBar bar) {
    final OverlayState overlay = Overlay.of(context, rootOverlay: true);

    final ScaffoldState? scaffold = context
        .findAncestorStateOfType<ScaffoldState>();
    if (scaffold != null) {
      _lastHasBottomBar = scaffold.widget.bottomNavigationBar != null;
    }
    final double base = _lastHasBottomBar ? _lifted : _plain;

    // 后一条顶掉前一条：原来 SnackBar 是排队，连点两下要等第一条走完才看到第二条。
    hideCurrent();

    _entry = OverlayEntry(
      builder: (BuildContext ctx) {
        final MediaQueryData m = MediaQuery.of(ctx);
        return Positioned(
          left: 0,
          right: 0,
          // 键盘弹起时整体抬起，输入框里触发的提示不会被键盘挡在后面。
          bottom: base + m.padding.bottom + m.viewInsets.bottom,
          child: IgnorePointer(
            ignoring: bar.action == null,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _ToastView(bar: bar, onExpire: hideCurrent),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_entry!);
    _observer.start();
  }

  static void hideCurrent() {
    _entry?.remove();
    _entry = null;
    _observer.stop();
  }
}

/// 计时归这个 widget 自己管。
///
/// 早先把两秒的 Timer 放在 AppToast 的静态字段上，widget 测试里树被 dispose
/// 之后 Timer 还挂着，直接报 "A Timer is still pending"。放进 State 的
/// initState/dispose，树一收就跟着收，测试与真机都不会漏。
class _ToastView extends StatefulWidget {
  const _ToastView({required this.bar, required this.onExpire});

  final SnackBar bar;
  final VoidCallback onExpire;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppToast._duration, widget.onExpire);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 进场用一次很短的位移加淡入（180ms），退场由计时直接收走，和图 3 那条
    //「再滑一次退出」的节奏一致。
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (BuildContext ctx, double t, Widget? child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 6),
            child: child,
          ),
        );
      },
      child: _ToastPill(bar: widget.bar),
    );
  }
}

class _ToastPill extends StatelessWidget {
  const _ToastPill({required this.bar});

  final SnackBar bar;

  @override
  Widget build(BuildContext context) {
    final SnackBarThemeData snack = Theme.of(context).snackBarTheme;
    final ShapeBorder? shape = snack.shape;
    final BorderRadiusGeometry radius = shape is RoundedRectangleBorder
        ? shape.borderRadius
        : BorderRadius.circular(14);
    final BorderSide side = shape is RoundedRectangleBorder
        ? shape.side
        : BorderSide.none;
    final SnackBarAction? action = bar.action;
    return Material(
      type: MaterialType.transparency,
      child: Container(
        // 测试与验收时定位胶囊本身用
        key: const ValueKey<String>('app_toast'),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: snack.backgroundColor ?? const Color(0xFF24272E),
          borderRadius: radius,
          border: side.width > 0 ? Border.fromBorderSide(side) : null,
          boxShadow: (snack.elevation ?? 0) > 0
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: DefaultTextStyle.merge(
                style: snack.contentTextStyle,
                child: bar.content,
              ),
            ),
            if (action != null) ...<Widget>[
              const SizedBox(width: 14),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  AppToast.hideCurrent();
                  action.onPressed();
                },
                child: Text(
                  action.label,
                  style: TextStyle(
                    color: snack.actionTextColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 键盘弹起、横竖屏切换时让提示重新按新的 insets 定位。
class _MetricsObserver with WidgetsBindingObserver {
  bool _on = false;

  void start() {
    if (_on) return;
    _on = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() {
    if (!_on) return;
    _on = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeMetrics() {
    AppToast._entry?.markNeedsBuild();
  }
}
