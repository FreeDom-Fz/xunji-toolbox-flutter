import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/focus_store.dart';
import '../engine/focus_engine.dart';
import '../models/focus_models.dart';
import '../services/focus_native.dart';

/// 专注设置：整页分组，时长类点开滚轮选、开关类即时生效
///
/// 原来是底部抽屉，五项设置一股脑塞进去，要往下滚才看得到「试一下结束提醒」；
/// 而且抽屉盖住了提示条，点完像没反应（那一处已在二十五轮修好）。整页分组之后
/// 每项都露在明面上。
///
/// 二十七轮之后又改了一版：时长不再摆一排胶囊，改成「名字 + 当前值 + 箭头」的行，
/// 点开是滚轮选择器（取消 / 确定）。理由是胶囊只能摆四档，一眼看不出当前到底选的哪个，
/// 而滚轮能放开到任意分钟，也不会因为四档换行把末项挤到单独一行。
class FocusSettingsPage extends StatefulWidget {
  const FocusSettingsPage({super.key, required this.initial});

  final FocusSettings initial;

  @override
  State<FocusSettingsPage> createState() => _FocusSettingsPageState();
}

class _FocusSettingsPageState extends State<FocusSettingsPage> {
  late FocusSettings _settings = widget.initial;

  Future<void> _apply(FocusSettings next) async {
    setState(() => _settings = next);
    await FocusStore.instance.updateSettings(next);
  }

  /// 默认一轮时长：5–180 分钟，按 1 分钟走
  Future<void> _pickMinutes() async {
    final int? picked = await _showNumberPicker(
      context,
      title: '默认专注时长',
      min: 5,
      max: 180,
      step: 1,
      initial: _settings.defaultMinutes,
      resetTo: 25,
      format: (int v) => '$v 分钟',
    );
    if (picked != null && mounted) {
      await _apply(_settings.copyWith(defaultMinutes: picked));
    }
  }

  /// 默认休息时长：1–60 分钟，按 1 分钟走
  Future<void> _pickBreak() async {
    final int? picked = await _showNumberPicker(
      context,
      title: '默认休息时长',
      min: 1,
      max: 60,
      step: 1,
      initial: _settings.breakMinutes,
      resetTo: 5,
      format: (int v) => '$v 分钟',
    );
    if (picked != null && mounted) {
      await _apply(_settings.copyWith(breakMinutes: picked));
    }
  }

  /// 每天目标：30–600 分钟，按半小时走
  Future<void> _pickGoal() async {
    final int? picked = await _showNumberPicker(
      context,
      title: '每天目标',
      min: 30,
      max: 600,
      step: 30,
      initial: _settings.dailyGoalMinutes,
      resetTo: 120,
      format: FocusEngine.durationText,
    );
    if (picked != null && mounted) {
      await _apply(_settings.copyWith(dailyGoalMinutes: picked));
    }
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
            const ModuleTopBar(title: '专注设置', subtitle: '时长选完点确定，开关即时生效'),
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
                        _ValueRow(
                          rowKey: 'focus_set_minutes_row',
                          title: '默认专注时长',
                          value: '${_settings.defaultMinutes} 分钟',
                          onTap: _pickMinutes,
                        ),
                        _GroupDivider(palette: palette),
                        _ValueRow(
                          rowKey: 'focus_set_break_row',
                          title: '默认休息时长',
                          value: '${_settings.breakMinutes} 分钟',
                          onTap: _pickBreak,
                        ),
                      ],
                    ),
                  ),
                  _SettingGroup(
                    title: '每天目标',
                    hint: '首页今日进度按它算',
                    child: _ValueRow(
                      rowKey: 'focus_set_goal_row',
                      title: '一天想专注多久',
                      value: FocusEngine.durationText(_settings.dailyGoalMinutes),
                      onTap: _pickGoal,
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

/// 数字滚轮：标题 + 恢复默认 + 滚轮 + 取消 / 确定，返回 null 表示没改
Future<int?> _showNumberPicker(
  BuildContext context, {
  required String title,
  required int min,
  required int max,
  required int step,
  required int initial,
  required int resetTo,
  required String Function(int) format,
}) {
  final AppPalette palette = paletteOf(context);
  final int count = (max - min) ~/ step + 1;
  int indexOf(int v) => ((v - min) / step).round().clamp(0, count - 1);

  int selected = indexOf(initial);
  final FixedExtentScrollController controller =
      FixedExtentScrollController(initialItem: selected);

  return showAppSheet<int>(
    context,
    children: <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 12, 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => controller.animateToItem(
                indexOf(resetTo),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                '恢复默认',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 176,
        child: StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheet) {
            return ListWheelScrollView.useDelegate(
              key: const ValueKey<String>('focus_picker_wheel'),
              controller: controller,
              itemExtent: 44,
              perspective: 0.0032,
              diameterRatio: 1.45,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (int i) =>
                  setSheet(() => selected = i),
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: count,
                builder: (BuildContext _, int i) {
                  final int v = min + i * step;
                  final bool on = i == selected;
                  return Center(
                    child: Text(
                      format(v),
                      style: TextStyle(
                        fontSize: on ? 20 : 15,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                        color: on ? palette.textPrimary : palette.textTertiary,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      Container(height: 1, color: palette.cardStroke),
      SizedBox(
        height: 52,
        child: Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                key: const ValueKey<String>('focus_picker_cancel'),
                onTap: () => Navigator.of(context).pop(),
                child: Center(
                  child: Text(
                    '取消',
                    style: TextStyle(fontSize: 15, color: palette.textSecondary),
                  ),
                ),
              ),
            ),
            Container(width: 1, color: palette.cardStroke),
            Expanded(
              child: InkWell(
                key: const ValueKey<String>('focus_picker_ok'),
                onTap: () => Navigator.of(context).pop(min + selected * step),
                child: Center(
                  child: Text(
                    '确定',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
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

class _GroupDivider extends StatelessWidget {
  const _GroupDivider({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 12),
      color: palette.cardStroke,
    );
  }
}

/// 一行值：左边名字，右边当前值 + 箭头，点开滚轮
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.rowKey,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String rowKey;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return InkWell(
      key: ValueKey<String>(rowKey),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              value,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.textTertiary,
            ),
          ],
        ),
      ),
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
