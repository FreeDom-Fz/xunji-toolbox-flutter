import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_info.dart';
import '../i18n/tr.dart';
import '../services/link_service.dart';
import '../widgets/app_toast.dart';
import '../widgets/module_ui.dart';

/// 「关于我们」：App 身份 + 协议/备案占位 + 支持渠道。
///
/// 用户协议、隐私政策、备案号都还没有真实内容，这里只摆名字、点不动——
/// 点进去是空白页比没有入口更糟。官网与邮箱走 [LinkService]（项目里已有的
/// `com.example.studyapp/link` 原生通道，不新增依赖）；QQ 群没有可直达的协议，
/// 点了复制群号。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  /// 用户给的是 `http:39.106.159.23`，少了 `//`、也漏了端口——系统会当成相对地址；
  /// 端口补 82 之后才是真页面（不带端口走 80，服务端直接回 403）。
  static const String siteUrl = 'http://39.106.159.23:82';
  static const String siteText = '39.106.159.23:82';
  static const String mailAddress = 'xunjin_studio@126.com';
  static const String qqGroup = '1134205050';

  Future<void> _openLink(
    BuildContext context,
    String url,
    String fallback,
  ) async {
    final bool opened = await LinkService.openUrl(url);
    if (opened || !context.mounted) return;
    _toast(context, fallback);
  }

  void _copyGroup(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: qqGroup));
    _toast(context, tr(context, 'QQ 群号已复制'));
  }

  void _toast(BuildContext context, String text) {
    AppToast.show(context,
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: tr(context, '关于我们')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                children: <Widget>[
                  const SizedBox(height: 8),
                  Center(child: _AppMark()),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      tr(context, kAppName),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        kVersionLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  _BlockLabel(tr(context, '关于')),
                  const SizedBox(height: 8),
                  _Block(
                    children: <Widget>[
                      _Row(title: tr(context, '用户协议')),
                      _Row(title: tr(context, '隐私政策')),
                      _Row(title: tr(context, '备案号'), value: tr(context, '暂未备案')),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _BlockLabel(tr(context, '支持与社区')),
                  const SizedBox(height: 8),
                  _Block(
                    children: <Widget>[
                      _Row(
                        title: tr(context, '官网'),
                        value: siteText,
                        arrow: true,
                        onTap: () => _openLink(
                          context,
                          siteUrl,
                          tr(context, '这台设备没有能打开网页的应用'),
                        ),
                      ),
                      _Row(
                        title: tr(context, '发送邮件'),
                        value: mailAddress,
                        arrow: true,
                        onTap: () => _openLink(
                          context,
                          'mailto:$mailAddress',
                          tr(context, '这台设备没有能收发邮件的应用'),
                        ),
                      ),
                      _Row(
                        title: tr(context, 'QQ 群'),
                        value: qqGroup,
                        arrow: true,
                        onTap: () => _copyGroup(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Center(
                    child: Text(
                      'Copyright © 2026 ${tr(context, kAppName)}',
                      style: TextStyle(fontSize: 11, color: scheme.outline),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 页头图标。还没有美术图标资源，先用字标；有图了把这一处换成 `Image.asset` 即可。
class _AppMark extends StatelessWidget {
  const _AppMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 72,
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        tr(context, '寻'),
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _BlockLabel extends StatelessWidget {
  const _BlockLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

/// 一块卡：圆角 18、底色 surfaceContainer，行与行靠留白分开，不画分隔线。
class _Block extends StatelessWidget {
  const _Block({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// 一行：左标题，右取值（可空），[arrow] 为真时再加一个 chevron。
/// 没有 [onTap] 的行就是纯展示，不挂水波，免得看着能点又点不动。
class _Row extends StatelessWidget {
  const _Row({required this.title, this.value, this.arrow = false, this.onTap});

  final String title;
  final String? value;
  final bool arrow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Widget body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: value == null
                ? const SizedBox.shrink()
                : Text(
                    value!,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
          ),
          if (arrow) ...[
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return body;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: body,
      ),
    );
  }
}
