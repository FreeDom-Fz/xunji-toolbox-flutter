import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../data/focus_store.dart';
import '../engine/focus_engine.dart';
import '../models/focus_models.dart';
import '../services/focus_native.dart';

/// 专注设置：整页分组，改哪一项就存哪一项
///
/// 原来是底部抽屉，五项设置一股脑塞进去，要往下滚才看得到「试一下结束提醒」；
/// 而且抽屉盖住了提示条，点完像没反应（那一处已在二十五轮修好）。整页分组之后
/// 每项都露在明面上，也不再需要「取消 / 保存」——随手改随手就生效。
class FocusSettingsPage extends StatefulWidget {
  const FocusSettingsPage({super.key, required this.initial});

  final FocusSettings initial;

  @override
  State<FocusSettingsPage> createState() => _FocusSettingsPageState();
}

class _FocusSettingsPageState extends State<FocusSettingsPage> {
  /// 每天目标四档，排成 2×2
  static const List<int> _goalSteps = <int>[60, 120, 180, 240];

  late FocusSettings _settings = widget.initial;

  Future<void> _apply(FocusSettings next) async {
    setState(() => _settings = next);
    await FocusStore.instance.updateSettings(next);
  }

  /// 自检：立刻发一条和「到点」时一模一样的通知，用来确认渠道与权限真的通了
  Future<void> _testReminder() async {
    final bool granted =
        await FocusNative.hasNotificationPermission() ||
        await FocusNative.requestNotificationPermission();
    if (!granted) {
      if (mounted) {
        AppToast.show(context, const SnackBar(content: Text('通知没打开，先允许「寻烬工具箱」的通知')));
      }
      await FocusNative.openNotificationSettings();
      return;
    }
    final bool sent = await FocusNativeBridge.testReminder(
      title: '这一轮专注到点了',
      body:
          '编程 · ${_settings.defaultMinutes} 分钟已经跑完，'
          '回来把它记下（这是测试提醒，不是真到点）',
      vibrateOnly: _settings.vibrateOnly,
    );
    if (mounted) {
      AppToast.show(context,
        SnackBar(content: Text(sent ? '已发一条测试提醒，下拉通知栏看看' : '测试提醒没发出去，检查通知权限')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const ModuleTopBar(title: '专注设置', subtitle: '改了就生效，不用点保存'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                child: Column(
                  children: <Widget>[
                  _SettingGroup(
                    title: '这一轮',
                    hint: '点开始默认用这套',
                    child: Column(
                      children: <Widget>[
                        _FieldBlock(
                          label: '一轮多长',
                          child: Column(
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  _ChipCell(
                                    child: ModuleChip(
                                      key: const ValueKey<String>(
                                        'focus_set_minutes_15',
                                      ),
                                      label: '15 分钟',
                                      selected: _settings.defaultMinutes == 15,
                                      onTap: () => _apply(
                                        _settings.copyWith(defaultMinutes: 15),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _ChipCell(
                                    child: ModuleChip(
                                      key: const ValueKey<String>(
                                        'focus_set_minutes_25',
                                      ),
                                      label: '25 分钟',
                                      selected: _settings.defaultMinutes == 25,
                                      onTap: () => _apply(
                                        _settings.copyWith(defaultMinutes: 25),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  _ChipCell(
                                    child: ModuleChip(
                                      key: const ValueKey<String>(
                                        'focus_set_minutes_45',
                                      ),
                                      label: '45 分钟',
                                      selected: _settings.defaultMinutes == 45,
                                      onTap: () => _apply(
                                        _settings.copyWith(defaultMinutes: 45),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _ChipCell(
                                    child: ModuleChip(
                                      key: const ValueKey<String>(
                                        'focus_set_minutes_60',
                                      ),
                                      label: '60 分钟',
                                      selected: _settings.defaultMinutes == 60,
                                      onTap: () => _apply(
                                        _settings.copyWith(defaultMinutes: 60),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _GroupDivider(palette: palette),
                        _FieldBlock(
                          label: '休息多久',
                          note: '只在一轮跑满后自动进入',
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final int b in <int>[5, 10, 15])
                                ModuleChip(
                                  key: ValueKey<String>('focus_set_break_$b'),
                                  label: '$b 分钟',
                                  selected: _settings.breakMinutes == b,
                                  onTap: () => _apply(
                                    _settings.copyWith(breakMinutes: b),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  _SettingGroup(
                    title: '每天目标',
                    hint: '首页今日进度按它算',
                    child: _FieldBlock(
                      label: '一天想专注多久',
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < 4; i += 2) ...<Widget>[
                            if (i > 0) const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                _ChipCell(
                                  child: ModuleChip(
                                    key: ValueKey<String>(
                                      'focus_set_goal_${_goalSteps[i]}',
                                    ),
                                    label: FocusEngine.durationText(
                                      _goalSteps[i],
                                    ),
                                    selected:
                                        _settings.dailyGoalMinutes ==
                                        _goalSteps[i],
                                    onTap: () => _apply(
                                      _settings.copyWith(
                                        dailyGoalMinutes: _goalSteps[i],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _ChipCell(
                                  child: ModuleChip(
                                    key: ValueKey<String>(
                                      'focus_set_goal_${_goalSteps[i + 1]}',
                                    ),
                                    label: FocusEngine.durationText(
                                      _goalSteps[i + 1],
                                    ),
                                    selected:
                                        _settings.dailyGoalMinutes ==
                                        _goalSteps[i + 1],
                                    onTap: () => _apply(
                                      _settings.copyWith(
                                        dailyGoalMinutes: _goalSteps[i + 1],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _SettingGroup(
                    title: '跑完怎么走',
                    child: Column(
                      children: <Widget>[
                        _SwitchRow(
                          switchKey: 'focus_set_auto_break',
                          title: '跑满自动进入休息',
                          subtitle: '跑满一整轮就切到休息倒计时；提前「结束并记下」不进入',
                          value: _settings.autoBreak,
                          onChanged: (bool v) =>
                              _apply(_settings.copyWith(autoBreak: v)),
                        ),
                        _GroupDivider(palette: palette),
                        _SwitchRow(
                          switchKey: 'focus_set_vibrate_only',
                          title: '提醒只震动、不响铃',
                          subtitle: '到点通知换用静默渠道，锁屏也照常有震动提示',
                          value: _settings.vibrateOnly,
                          onChanged: (bool v) =>
                              _apply(_settings.copyWith(vibrateOnly: v)),
                        ),
                      ],
                    ),
                  ),
                  _SettingGroup(
                    title: '结束提醒',
                    child: Column(
                      children: <Widget>[
                        _ActionRow(
                          rowKey: 'focus_test_notify',
                          title: '试一下结束提醒',
                          subtitle: '一轮到点时就是这样一条通知，切后台或锁屏也照常响',
                          onTap: _testReminder,
                        ),
                        _GroupDivider(palette: palette),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 10, 0, 2),
                          child: Text(
                            '发不出来的话先看通知权限：点上面那一行会带你去系统设置里开',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.45,
                              color: palette.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      '换设备、恢复备份后这些设置会一起带过去',
                      style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                    ),
                  ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一组设置：小标题 + 一张卡，卡里再分段
class _SettingGroup extends StatelessWidget {
  const _SettingGroup({required this.title, this.hint, required this.child});

  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Row(
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              if (hint != null) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hint!,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                ),
              ] else
                const Spacer(),
            ],
          ),
        ),
        ModuleCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: child,
        ),
      ],
    );
  }
}

/// 两列网格里的一格，胶囊靠左摆，四档排成 2×2 不落单
class _ChipCell extends StatelessWidget {
  const _ChipCell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 108,
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
}

/// 卡里的一段：小标签 + 内容
class _FieldBlock extends StatelessWidget {
  const _FieldBlock({required this.label, this.note, required this.child});

  final String label;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              label,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
            if (note != null) ...<Widget>[
              const SizedBox(width: 6),
              Text(
                note!,
                style: TextStyle(fontSize: 11, color: palette.textTertiary),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

class _GroupDivider extends StatelessWidget {
  const _GroupDivider({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 14),
      color: palette.cardStroke,
    );
  }
}

/// 一行开关：左边标题 + 说明，右边 Switch
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.switchKey,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String switchKey;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Switch(
          key: ValueKey<String>(switchKey),
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// 一行动作：标题 + 说明 + 右箭头
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.rowKey,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String rowKey;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      key: ValueKey<String>(rowKey),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: palette.textTertiary,
          ),
        ],
      ),
    );
  }
}
