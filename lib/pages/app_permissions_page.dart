import 'package:flutter/material.dart';

import '../i18n/tr.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';

/// 应用权限：把 App 声明过的系统授权逐条列出来，就像系统里那张「个人信息收集」页。
///
/// 只列真会变、真会挡功能的四项（通知 / 精确闹钟 / 省电白名单 / 生物识别），
/// 剩下声明过但系统不给查询口的（震动、开机自启）收进「其他权限」，
/// 点进去落到应用详情页，由系统自己列，避免这里编造一个查不到的状态。
class AppPermissionsPage extends StatefulWidget {
  const AppPermissionsPage({super.key});

  @override
  State<AppPermissionsPage> createState() => _AppPermissionsPageState();
}

class _AppPermissionsPageState extends State<AppPermissionsPage>
    with WidgetsBindingObserver {
  PermissionSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从系统设置页回来：状态可能已经变了，重新读一次
    if (state == AppLifecycleState.resumed && mounted) _reload();
  }

  Future<void> _reload() async {
    final PermissionSnapshot? snapshot = await PermissionService.load();
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
  }

  Future<void> _open(String target) async {
    await PermissionService.open(target);
    // 系统页盖在 App 上时不会触发 resumed，落回来那一下已经重读过，这里再兜一次
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: tr(context, '应用权限')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: <Widget>[
                  _PermCard(
                    children: <Widget>[
                      _PermRow(
                        key: const ValueKey<String>('perm_notifications'),
                        title: tr(context, '发送通知'),
                        allowed: _snapshot?.notifications,
                        onTap: () => _open('notifications'),
                      ),
                      _PermRow(
                        key: const ValueKey<String>('perm_exact_alarm'),
                        title: tr(context, '闹钟与提醒'),
                        allowed: _snapshot?.exactAlarm,
                        onTap: () => _open('exactAlarm'),
                      ),
                      _PermRow(
                        key: const ValueKey<String>('perm_battery'),
                        title: tr(context, '忽略电池优化'),
                        allowed: _snapshot?.batteryUnrestricted,
                        onTap: () => _open('battery'),
                      ),
                      _PermRow(
                        key: const ValueKey<String>('perm_biometric'),
                        title: tr(context, '生物识别'),
                        allowed: _snapshot?.biometric,
                        onTap: () => _open('biometric'),
                      ),
                      _PermRow(
                        key: const ValueKey<String>('perm_other'),
                        title: tr(context, '其他权限'),
                        allowed: null,
                        onTap: () => _open('other'),
                      ),
                    ],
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

/// 一张卡装完所有行，行间不画线——与系统那张页一致
class _PermCard extends StatelessWidget {
  const _PermCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// 一行：左边权限名，右边「已开启 / 去设置」+ 箭头。
///
/// [allowed] 为 null 是两种意思：这一行不给查（其他权限），或还没读到状态。
/// 两种都写「去设置」——她能做的事一样，都是进系统页。
class _PermRow extends StatelessWidget {
  const _PermRow({
    super.key,
    required this.title,
    required this.allowed,
    required this.onTap,
  });

  final String title;
  final bool? allowed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool on = allowed == true;
    final Color statusColor = on ? palette.textSecondary : palette.brandBlueDark;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                on ? tr(context, '已开启') : tr(context, '去设置'),
                style: TextStyle(fontSize: 13, color: statusColor),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
