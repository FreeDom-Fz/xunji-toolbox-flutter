import 'dart:async';

import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../countdown/data/countdown_store.dart';
import '../data/tree_repository.dart';
import '../fit/data/fit_store.dart';
import '../focus/data/focus_store.dart';
import '../ledger/data/ledger_store.dart';
import '../memo/data/memo_store.dart';
import '../mistake/data/mistake_store.dart';
import '../i18n/app_language.dart';
import '../services/transfer_service.dart';
import '../tax/data/tax_store.dart';
import '../theme/seed_store.dart';
import '../theme/theme_store.dart';
import '../vault/data/vault_store.dart';
import '../widgets/app_toast.dart';
import '../widgets/module_backup.dart';
import '../work/data/work_store.dart';
import 'backup_crypto.dart';
import 'backup_service.dart';
import 'backup_snapshot.dart';
import 'backup_store.dart';
import 'restore_scope_dialog.dart';

/// 「我的 → 备份与迁移」。
///
/// 一条链路只做一件事：把全部模块的 prefs 与图片打成 zip，再用口令加密成
/// 一个 `.xbk`；恢复时先在内存里解密、解压、校验，确认并勾选范围后才写回。
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

enum _ExportAction { save, share, none }

enum _StoredAction { restore, save, share, lock, delete }

class _BackupPageState extends State<BackupPage> {
  bool get _en => LanguageStore.instance.isEnglish;

  String _s(String zh, String en) => _en ? en : zh;

  bool _busy = false;
  String _busyLabel = '';
  String _busyStage = '';
  int? _busyDone;
  int? _busyTotal;
  int _busySeconds = 0;
  Timer? _busyTicker;
  List<StoredBackup> _stored = const <StoredBackup>[];
  BackupRetention _retention = BackupRetention.defaults;

  @override
  void initState() {
    super.initState();
    _loadStored();
  }

  @override
  void dispose() {
    _busyTicker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _s('备份与迁移', 'Backup & migration'),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: <Widget>[
          ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 120),
            children: <Widget>[
              _hero(scheme),
              const SizedBox(height: 14),
              _section(
                _s('备份范围', 'What is included'),
                _s('全部模块的数据与图片，外加外观设置', 'Every module’s data and images, plus appearance settings'),
              ),
              const SizedBox(height: 8),
              _coverage(scheme),
              const SizedBox(height: 16),
              _section(
                _s('操作', 'Actions'),
                _s('导出与恢复都要先输入口令', 'Both export and restore ask for a password first'),
              ),
              const SizedBox(height: 8),
              _actionCard(scheme),
              const SizedBox(height: 16),
              _section(
                _s('单模块明文导出', 'Single-module plain export'),
                _s('只要一个模块的 JSON，可单独查看或搬到别的设备', 'A JSON file for one module only, to inspect or move to another device'),
              ),
              const SizedBox(height: 8),
              _moduleExportCard(scheme),
              const SizedBox(height: 16),
              _section(
                _s('本机备份', 'Backups on this device'),
                _s(
                  '手动备份留最近 ${_retention.manualKeep} 份，恢复前快照留最近 ${_retention.autoKeep} 份',
                  'Keeps the last ${_retention.manualKeep} manual backups and the last ${_retention.autoKeep} pre-restore snapshots',
                ),
              ),
              const SizedBox(height: 8),
              _localBackupsCard(scheme),
              const SizedBox(height: 16),
              _section(
                _s('三条必须知道的规则', 'Three rules worth knowing'),
                _s('这不是一句免责声明，是格式本身的约束', 'Not a disclaimer: these are constraints of the format itself'),
              ),
              const SizedBox(height: 8),
              _rulesCard(scheme),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  _s(
                    '备份文件后缀 .xbk，只在你自己选的位置保存；App 不上传。',
                    'Backup files end in .xbk and only go where you save them; the app never uploads them.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: Stack(
                children: <Widget>[
                  const ModalBarrier(
                    dismissible: false,
                    color: Color(0x33000000),
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _busyLabel.isEmpty
                                    ? _s('正在处理，先别离开这一页', 'Working — do not leave this page')
                                    : _en
                                        ? '$_busyLabel — do not leave this page${_busySeconds > 0 ? ' · $_busySeconds s elapsed' : ''}'
                                        : '$_busyLabel中，先别离开这一页${_busySeconds > 0 ? ' · 已等待 $_busySeconds 秒' : ''}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                          if (_busyStage.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              _busyDone != null &&
                                      _busyTotal != null &&
                                      _busyTotal! > 0
                                  ? '$_busyStage $_busyDone/$_busyTotal'
                                  : _busyStage,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (_busyDone != null &&
                              _busyTotal != null &&
                              _busyTotal! > 0) ...<Widget>[
                            const SizedBox(height: 6),
                            SizedBox(
                              width: 190,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: (_busyDone! / _busyTotal!)
                                      .clamp(0.0, 1.0)
                                      .toDouble(),
                                  minHeight: 3,
                                  color: scheme.primary,
                                  backgroundColor: scheme.primary.withValues(
                                    alpha: 0.18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _hero(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            scheme.primary.withValues(alpha: 0.16),
            scheme.primary.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.shield_outlined, size: 20, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _s('一份文件装下全部模块', 'One file holds every module'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _s(
                    '加密、离线、可校验；备份不会上传到任何服务器，口令也不会写进文件。',
                    'Encrypted, offline and verifiable; the backup never goes to a server, and the password is never written into the file.',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 10.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _coverage(ColorScheme scheme) {
    final List<(IconData, String)> modules = <(IconData, String)>[
      (Icons.menu_book_outlined, _s('错题本', 'Mistakes')),
      (Icons.account_balance_wallet_outlined, _s('账本', 'Ledger')),
      (Icons.schedule_outlined, _s('工时', 'Timesheet')),
      (Icons.timer_outlined, _s('专注', 'Focus')),
      (Icons.fitness_center_outlined, _s('体重训练', 'Fitness')),
      (Icons.sticky_note_2_outlined, _s('便签', 'Notes')),
      (Icons.account_tree_outlined, _s('认知树', 'Tree')),
      (Icons.hourglass_bottom_outlined, _s('倒计时', 'Countdown')),
      (Icons.calculate_outlined, _s('计算器', 'Calculators')),
      (Icons.password_outlined, _s('密码保险箱', 'Vault')),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = (constraints.maxWidth - 16) / 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final (IconData icon, String label) in modules)
              SizedBox(
                width: width,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: scheme.outline.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(icon, size: 16, color: scheme.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _actionCard(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _startExport,
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              label: Text(_s('导出加密备份', 'Export encrypted backup')),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _pickAndRestore,
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text(_s('从备份恢复', 'Restore from a backup')),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _s(
              '恢复按勾选覆盖，不是合并；未勾选的模块保持本机现状，覆盖前会自动留一份当前数据的快照。',
              'Restoring overwrites what you tick, it does not merge; unticked modules stay as they are, and a snapshot of the current data is saved first.',
            ),
            style: TextStyle(
              fontSize: 10.5,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// 单模块明文导出。
  ///
  /// 这四个模块原先各自在顶栏挂一个「数据备份」按钮：换手机才用一次的
  /// 动作占着最显眼的位置，还和这里的全量备份语义重叠。现在统一收进来，
  /// 模块页顶栏只留高频动作。组件仍是 [showModuleBackupSheet]，导出与
  /// 单模块恢复都保留，能力不减。
  Widget _moduleExportCard(ColorScheme scheme) {
    final List<(IconData, String, String, String)> rows =
        <(IconData, String, String, String)>[
          (
            Icons.check_circle_outline_rounded,
            _s('打卡', 'Check-in'),
            'checkin',
            _s('习惯、连续天数与本月的打点', 'Habits, streaks and this month’s marks'),
          ),
          (
            Icons.schedule_outlined,
            _s('工时与工资', 'Timesheet & pay'),
            'work',
            _s('班次、时薪与发薪日设置', 'Shifts, hourly rate and payday settings'),
          ),
          (
            Icons.timer_outlined,
            _s('学习专注', 'Study focus'),
            'focus',
            _s('每轮时长、科目与完成记录', 'Session length, subjects and completed runs'),
          ),
          (
            Icons.fitness_center_outlined,
            _s('体重与训练', 'Weight & workouts'),
            'fit',
            _s('称重记录与训练组数', 'Weigh-ins and workout sets'),
          ),
        ];
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.6,
                color: scheme.outline.withValues(alpha: 0.45),
              ),
            _moduleExportRow(scheme, rows[i]),
          ],
        ],
      ),
    );
  }

  Widget _moduleExportRow(
    ColorScheme scheme,
    (IconData, String, String, String) row,
  ) {
    final (IconData icon, String label, String kind, String hint) = row;
    return InkWell(
      onTap: _busy ? null : () => _openModuleBackup(kind),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openModuleBackup(String kind) async {
    switch (kind) {
      case 'checkin':
        await showModuleBackupSheet(
          context: context,
          kind: 'checkin',
          label: _s('打卡', 'Check-in'),
          backupJson: CheckInStore.instance.backupJson,
          summary: () => CheckInStore.instance.summary,
          restore: CheckInStore.instance.restoreFromJson,
        );
      case 'work':
        await showModuleBackupSheet(
          context: context,
          kind: 'work',
          label: _s('工时与工资', 'Timesheet & pay'),
          backupJson: WorkStore.instance.backupJson,
          summary: () {
            final int total = WorkStore.instance.shifts.length;
            return total == 0
                ? _s('还没有班次', 'No shifts yet')
                : _en
                    ? '$total shift${total == 1 ? '' : 's'}'
                    : '$total 个班次';
          },
          restore: WorkStore.instance.restoreFromJson,
        );
      case 'focus':
        await showModuleBackupSheet(
          context: context,
          kind: 'focus',
          label: _s('学习专注', 'Study focus'),
          backupJson: FocusStore.instance.backupJson,
          summary: () {
            final int total = FocusStore.instance.sessions.length;
            return total == 0
                ? _s('还没有专注记录', 'No focus sessions yet')
                : _en
                    ? '$total focus session${total == 1 ? '' : 's'}'
                    : '$total 条专注记录';
          },
          restore: FocusStore.instance.restoreFromJson,
        );
      case 'fit':
        await showModuleBackupSheet(
          context: context,
          kind: 'fit',
          label: _s('体重与训练', 'Weight & workouts'),
          backupJson: FitStore.instance.backupJson,
          summary: () {
            final int weights = FitStore.instance.weights.length;
            final int workouts = FitStore.instance.workouts.length;
            if (weights == 0 && workouts == 0) {
              return _s('还没有记录', 'No records yet');
            }
            return _en
                ? '$weights weigh-in${weights == 1 ? '' : 's'} · $workouts workout${workouts == 1 ? '' : 's'}'
                : '$weights 条称重 · $workouts 条训练';
          },
          restore: FitStore.instance.restoreFromJson,
        );
    }
  }

  Widget _localBackupsCard(ColorScheme scheme) {
    if (_stored.isEmpty) {
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _s('还没有本机备份', 'No backups on this device yet'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _s(
                '每次导出成功后会自动留一份加密包；覆盖恢复前也会自动留一份当前数据的快照。',
                'A copy of the encrypted file is kept after every export, and a snapshot of the current data is kept before any overwriting restore.',
              ),
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: _busy ? null : _openRetentionSettings,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: Text(
                _s('保留设置', 'Retention settings'),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ],
        ),
      );
    }

    final int totalBytes = _stored.fold<int>(
      0,
      (int sum, StoredBackup item) => sum + item.bytes,
    );
    final bool overLimit = totalBytes > _retention.totalLimitBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _en
                            ? '${_stored.length} file${_stored.length == 1 ? '' : 's'} · ${_sizeText(totalBytes)} / limit ${_retention.totalLimitMb} MB'
                            : '共 ${_stored.length} 份 · ${_sizeText(totalBytes)} / 上限 ${_retention.totalLimitMb} MB',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: overLimit
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      overLimit
                          ? _s('已超过上限', 'Over the limit')
                          : _s('点一行管理', 'Tap a row to manage'),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: overLimit
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (overLimit)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _s(
                      '总容量已超过上限；锁定项不会被自动清理。要腾空间，先删一份或调高上限。',
                      'The total size is over the limit; locked files are not cleaned up automatically. Free space by deleting one or raising the limit.',
                    ),
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.45,
                      color: scheme.error,
                    ),
                  ),
                ),
              for (var i = 0; i < _stored.length; i++) ...<Widget>[
                if (i > 0)
                  Container(
                    height: 1,
                    color: scheme.outline.withValues(alpha: 0.5),
                  ),
                _storedRow(scheme, _stored[i]),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: <Widget>[
              TextButton.icon(
                onPressed: _busy ? null : _openRetentionSettings,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.tune_rounded, size: 15),
                label: Text(
                  _s('保留设置', 'Retention settings'),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _busy ? null : _clearAllStored,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  foregroundColor: scheme.error,
                ),
                icon: const Icon(Icons.delete_sweep_outlined, size: 15),
                label: Text(
                  _s('清空全部', 'Clear all'),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _s(
            '本机备份随卸载清掉；重要备份仍要另存到手机下载目录。',
            'Backups on this device are lost when the app is uninstalled; keep important ones in your Downloads folder.',
          ),
          style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _storedRow(ColorScheme scheme, StoredBackup item) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _busy ? null : () => _openStoredActions(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                item.auto ? Icons.history_rounded : Icons.inventory_2_outlined,
                size: 19,
                color: scheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          item.kindLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                        if (item.auto) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _s('自动', 'Auto'),
                              style: TextStyle(
                                fontSize: 9.5,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ],
                        if (item.locked) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.tertiary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _s('已锁定', 'Locked'),
                              style: TextStyle(
                                fontSize: 9.5,
                                color: scheme.tertiary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_stamp(item.createdAt)} · ${_sizeText(item.bytes)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rulesCard(ColorScheme scheme) {
    final List<(IconData, String, String)> rules = <(IconData, String, String)>[
      (
        Icons.visibility_off_outlined,
        _s('没有口令就没有数据', 'No password, no data'),
        _s(
          '口令只用来派生密钥，不写进备份，也不上传；忘记后没有找回入口。',
          'The password only derives the key: it is not written into the backup and never uploaded. There is no recovery if you forget it.',
        ),
      ),
      (
        Icons.warning_amber_rounded,
        _s('只替换勾选的模块', 'Only ticked modules are replaced'),
        _s(
          '勾选的模块整体换成备份里的那一份，未勾选的保持本机现状；覆盖前会自动留一份当前数据的快照。',
          'A ticked module is replaced wholesale by the backup version, unticked ones stay as they are, and a snapshot of the current data is saved first.',
        ),
      ),
      (
        Icons.photo_library_outlined,
        _s('图片跟着走', 'Images come along'),
        _s(
          '便签插图与错题图都在包里；恢复到新手机后路径会自动改到当前目录。',
          'Note images and mistake photos are in the file; after restoring on a new phone the paths follow the current folders automatically.',
        ),
      ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < rules.length; i++) ...<Widget>[
            if (i > 0)
              Container(
                height: 1,
                color: scheme.outline.withValues(alpha: 0.5),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(rules[i].$1, size: 17, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          rules[i].$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          rules[i].$3,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _loadStored() async {
    try {
      final List<StoredBackup> items = await BackupStore.list();
      final BackupRetention retention = await BackupStore.readPolicy();
      if (!mounted) return;
      setState(() {
        _stored = items;
        _retention = retention;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stored = const <StoredBackup>[];
        _retention = BackupRetention.defaults;
      });
    }
  }

  Future<bool> _runBusy(String label, Future<void> Function() task) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _busyLabel = label;
      _busyStage = '';
      _busyDone = null;
      _busyTotal = null;
      _busySeconds = 0;
    });
    _busyTicker?.cancel();
    _busyTicker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (mounted && _busy) setState(() => _busySeconds++);
    });
    try {
      await task();
      return true;
    } catch (error) {
      if (mounted) {
        await _showError(
          _en ? '$label did not finish' : '$label没完成',
          _errorText(error),
        );
      }
      return false;
    } finally {
      _busyTicker?.cancel();
      _busyTicker = null;
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
          _busyStage = '';
          _busyDone = null;
          _busyTotal = null;
          _busySeconds = 0;
        });
      }
    }
  }

  void _onSnapshotProgress(BackupProgress progress) => _onBackupProgress(
    progress,
    prefix: _s('保存恢复前快照', 'Saving pre-restore snapshot'),
  );

  void _onBackupProgress(BackupProgress progress, {String? prefix}) {
    if (!mounted || !_busy) return;
    final String stage = _backupStageLabel(progress.stage);
    setState(() {
      _busyStage = prefix == null ? stage : '$prefix · $stage';
      _busyDone = progress.done;
      _busyTotal = progress.total;
    });
  }

  String _backupStageLabel(String stage) {
    switch (stage) {
      case 'reading':
        return _s('读取图片与设置', 'Reading images and settings');
      case 'packing':
        return _s('压缩打包', 'Packing');
      case 'encrypting':
        return _s('派生密钥并加密', 'Deriving the key and encrypting');
      case 'writing':
        return _s('写入备份文件', 'Writing the backup file');
      case 'storing':
        return _s('保存本机留档', 'Keeping a copy on this device');
      case 'decrypting':
        return _s('解密备份', 'Decrypting the backup');
      case 'unpacking':
        return _s('解包校验', 'Unpacking and checking');
      case 'restoringImages':
        return _s('写回图片', 'Writing images back');
      case 'restoringSettings':
        return _s('写入模块设置', 'Writing module settings');
      case 'done':
        return _s('收尾', 'Finishing up');
      default:
        return stage;
    }
  }

  Future<void> _showError(String title, String message) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(height: 1.5)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_s('知道了', 'Got it')),
          ),
        ],
      ),
    );
  }

  void _snack(String text) {
    if (!mounted) return;
    AppToast.show(context,
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  String _errorText(Object error) {
    if (error is BackupException) return error.message;
    if (error is BackupCryptoException) return error.message;
    return error.toString();
  }

  Future<void> _startExport() async {
    final (String, _ExportAction)? request = await _askExportPassword();
    if (!mounted || request == null) return;
    await _export(request.$1, request.$2);
  }

  Future<(String, _ExportAction)?> _askExportPassword() async {
    String firstText = '';
    String secondText = '';
    String? error;
    final (String, _ExportAction)?
    result = await showModalBottomSheet<(String, _ExportAction)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            void submit(_ExportAction action) {
              final String password = firstText;
              if (password.length < 8) {
                setSheetState(
                  () => error = _s(
                    '太短的口令：至少 8 个字符',
                    'Password too short: at least 8 characters',
                  ),
                );
                return;
              }
              if (secondText != password) {
                setSheetState(
                  () => error = _s('两次输入不一致', 'The two entries do not match'),
                );
                return;
              }
              Navigator.pop(sheetContext, (password, action));
            }

            return _SheetShell(
              title: _s('设置备份口令', 'Set a backup password'),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _s(
                        '这个口令只用来加密这份备份。忘记口令，任何人也解不开，App 里没有找回入口。',
                        'This password only encrypts this backup. If you forget it, nobody can open the file, and the app has no way to recover it.',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.55,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      onChanged: (String value) {
                        firstText = value;
                        if (error != null) setSheetState(() => error = null);
                      },
                      decoration: InputDecoration(
                        labelText: _s('备份口令', 'Backup password'),
                        hintText: _s('至少 8 个字符', 'At least 8 characters'),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onChanged: (String value) {
                        secondText = value;
                        if (error != null) setSheetState(() => error = null);
                      },
                      decoration: InputDecoration(
                        labelText: _s('再输一次', 'Type it again'),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => submit(_ExportAction.save),
                            child: Text(_s('只保存到本机', 'Save locally')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => submit(_ExportAction.share),
                            child: Text(_s('生成并分享', 'Create and share')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    return result;
  }

  Future<void> _export(String password, _ExportAction action) async {
    BackupExportResult? result;
    bool shared = false;
    final bool ok = await _runBusy(_s('导出', 'Export'), () async {
      result = await BackupService.export(
        password: password,
        onProgress: _onBackupProgress,
      );
      if (action == _ExportAction.share) {
        shared = await TransferService.shareFile(
          path: result!.path,
          mime: 'application/octet-stream',
          title: result!.stored?.name ?? _fileNameOf(result!.path),
        );
      }
      await _loadStored();
    });
    if (!mounted || !ok || result == null) return;
    await _showExportResult(result!, shared: shared);
  }

  Future<void> _showExportResult(
    BackupExportResult result, {
    required bool shared,
  }) async {
    final _ExportAction? action = await showDialog<_ExportAction>(
      context: context,
      builder: (BuildContext context) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Text(_s('备份已生成', 'Backup created')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _en
                      ? '${_stamp(result.createdAt)} · ${_sizeText(result.bytes)} · ${result.imageCount} image${result.imageCount == 1 ? '' : 's'}'
                      : '${_stamp(result.createdAt)} · ${_sizeText(result.bytes)} · ${result.imageCount} 张图片',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                _countsSummary(scheme, result.counts),
                const SizedBox(height: 10),
                if (result.stored != null)
                  Text(
                    _en
                        ? 'A copy is kept on this device: ${_fileNameText(result.stored!.name)}'
                        : '本机已留一份：${result.stored!.name}',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else
                  Text(
                    _s(
                      '本机留档没成功。这个文件只在缓存里，系统清缓存后可能消失。',
                      'The copy on this device could not be kept. This file only lives in the cache and may disappear when the system clears it.',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: scheme.error,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  shared
                      ? _s(
                          '已经拉起分享面板；也可以再保存一份到下载目录。',
                          'The share sheet is open; you can also save another copy to Downloads.',
                        )
                      : _s(
                          '缓存里的文件会被系统清掉；要长期保存，另存到下载目录。',
                          'Files in the cache get cleared by the system; for long-term storage, save a copy to Downloads.',
                        ),
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, _ExportAction.none),
              child: Text(_s('关闭', 'Close')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, _ExportAction.save),
              child: Text(_s('保存到下载目录', 'Save to Downloads')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, _ExportAction.share),
              child: Text(_s('分享', 'Share')),
            ),
          ],
        );
      },
    );
    if (!mounted || action == null || action == _ExportAction.none) return;
    if (action == _ExportAction.save) {
      await _saveExportToDownloads(result);
    } else if (action == _ExportAction.share) {
      await _sharePath(
        result.path,
        result.stored?.name ?? _fileNameOf(result.path),
        _s('备份', 'Backup'),
      );
    }
  }

  Future<void> _saveExportToDownloads(BackupExportResult result) async {
    String? saved;
    await _runBusy(_s('保存', 'Save'), () async {
      saved = await TransferService.saveToDownloads(
        path: result.path,
        name: _fileNameText(result.stored?.name ?? _fileNameOf(result.path)),
        mime: 'application/octet-stream',
      );
    });
    if (!mounted) return;
    if (saved == null || saved!.isEmpty) {
      await _showError(
        _s('保存没完成', 'Save did not finish'),
        _s(
          '系统没有把文件写进下载目录。可以改用分享面板，或稍后再试。',
          'The system did not write the file into Downloads. Try the share sheet instead, or try again later.',
        ),
      );
      return;
    }
    _snack(_s('已保存到 $saved', 'Saved to $saved'));
  }

  Future<void> _pickAndRestore() async {
    final Map<String, String>? picked = await TransferService.pickDocument(
      anyFile: true,
    );
    if (!mounted || picked == null) return;
    final String path = picked['path'] ?? '';
    if (path.isEmpty) {
      await _showError(
        _s('没有选到文件', 'No file was picked'),
        _s('系统选择器返回的路径是空的。', 'The system picker returned an empty path.'),
      );
      return;
    }
    await _restoreFromPath(path, label: picked['name'] ?? _fileNameOf(path));
  }

  Future<void> _restoreFromPath(String path, {String? label}) async {
    final String? password = await _askRestorePassword(label: label);
    if (!mounted || password == null) return;

    BackupSnapshot? snapshot;
    final bool opened = await _runBusy(_s('解锁备份', 'Unlock backup'), () async {
      snapshot = await BackupService.open(
        path: path,
        password: password,
        onProgress: _onBackupProgress,
      );
    });
    if (!mounted || !opened || snapshot == null) return;

    final Set<String>? selected = await _showRestorePreview(
      snapshot!,
      label: label,
    );
    if (!mounted || selected == null || selected.isEmpty) return;

    BackupRestoreResult? restored;
    StoredBackup? saved;
    final bool done = await _runBusy(_s('恢复备份', 'Restore backup'), () async {
      // 先留全量快照再写回；快照写失败就中止，避免恢复后没有退路。
      saved = await BackupService.snapshotBeforeRestore(
        password: password,
        onProgress: _onSnapshotProgress,
      );
      restored = await BackupService.restore(
        snapshot!,
        moduleIds: selected,
        onProgress: _onBackupProgress,
      );
      await _reloadStores();
      try {
        await BackupStore.prune();
      } catch (_) {}
      await _loadStored();
    });
    if (!mounted || !done || restored == null) return;
    await _showRestoreDone(restored!, saved);
  }

  Future<String?> _askRestorePassword({String? label}) async {
    String passwordText = '';
    String? error;
    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            void submit() {
              final String password = passwordText;
              if (password.isEmpty) {
                setSheetState(
                  () => error = _s('口令不能为空', 'The password cannot be empty'),
                );
                return;
              }
              Navigator.pop(sheetContext, password);
            }

            return _SheetShell(
              title: _s('输入备份口令', 'Enter the backup password'),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (label != null && label.isNotEmpty) ...<Widget>[
                      Text(
                        _s('文件：$label', 'File: ${_fileNameText(label)}'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      _s(
                        '先解密并预览，确认以后才会覆盖当前数据。',
                        'The file is decrypted and previewed first; nothing is overwritten until you confirm.',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onChanged: (String value) {
                        passwordText = value;
                        if (error != null) setSheetState(() => error = null);
                      },
                      onSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        labelText: _s('备份口令', 'Backup password'),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            child: Text(_s('取消', 'Cancel')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: submit,
                            child: Text(_s('解锁并预览', 'Unlock')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    return result;
  }

  Future<Set<String>?> _showRestorePreview(
    BackupSnapshot snapshot, {
    String? label,
  }) {
    return showRestoreScopeDialog(
      context: context,
      snapshot: snapshot,
      label: label,
      metaText: _en
          ? 'Created ${_stamp(snapshot.createdAt)} · format ${snapshot.versionLabel} · ${_sizeText(snapshot.compressedBytes)} · ${snapshot.imageCount} image${snapshot.imageCount == 1 ? '' : 's'}'
          : '备份创建于 ${_stamp(snapshot.createdAt)} · 格式 ${snapshot.versionLabel} · '
                '${_sizeText(snapshot.compressedBytes)} · ${snapshot.imageCount} 张图片',
    );
  }

  Future<void> _showRestoreDone(
    BackupRestoreResult result,
    StoredBackup? saved,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(_s('恢复完成', 'Restore finished')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _en
                    ? 'Restored ${result.modules.length} module${result.modules.length == 1 ? '' : 's'} and ${result.imageCount} image${result.imageCount == 1 ? '' : 's'}; unticked modules were left alone.'
                    : '已按勾选恢复 ${result.modules.length} 项内容、${result.imageCount} 张图片；未勾选的模块保持原样。',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (result.counts.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                _countsSummary(scheme, result.counts),
              ],
              const SizedBox(height: 10),
              if (saved != null)
                Text(
                  _en
                      ? 'Pre-restore snapshot saved: ${_fileNameText(saved.name)}'
                      : '恢复前快照已保存：${saved.name}',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else
                Text(
                  _s(
                    '恢复前快照没保存成功，但恢复已经完成。',
                    'The pre-restore snapshot could not be saved, but the restore was completed.',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: scheme.error,
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_s('完成', 'Done')),
          ),
        ],
      ),
    );
  }

  Future<void> _reloadStores() async {
    Future<void> guard(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {}
    }

    await guard(() => MistakeStore.instance.load(force: true));
    await guard(() => LedgerStore.instance.load(force: true));
    await guard(() => WorkStore.instance.load(force: true));
    await guard(() => FocusStore.instance.load(force: true));
    await guard(() => FitStore.instance.load(force: true));
    await guard(() => MemoStore.instance.reload());
    await guard(() => TreeRepository.instance.reload());
    await guard(() => CountdownStore.instance.reload());
    await guard(() => TaxStore.instance.reload());
    await guard(() => VaultStore.instance.load(force: true));
    await guard(() => ThemeStore.instance.load());
    await guard(() => SeedStore.instance.load());
  }

  Future<void> _openStoredActions(StoredBackup item) async {
    final _StoredAction? action = await showModalBottomSheet<_StoredAction>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        final ColorScheme scheme = Theme.of(sheetContext).colorScheme;
        return _SheetShell(
          title: item.kindLabel,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${_stamp(item.createdAt)} · ${_sizeText(item.bytes)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _fileNameText(item.name),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.locked
                    ? _s(
                        '已锁定：不参与份数与容量清理，但仍可手动删除。',
                        'Locked: skipped by count and size clean-up, but it can still be deleted by hand.',
                      )
                    : _s(
                        '未锁定：份数或容量超限时，最旧的一份会先被清理。',
                        'Not locked: when the count or size limit is exceeded, the oldest file is cleaned up first.',
                      ),
                style: TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: item.locked
                      ? scheme.tertiary
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              _storedActionButton(
                scheme,
                icon: Icons.restore_rounded,
                label: _s('从这份恢复', 'Restore from this file'),
                onTap: () => Navigator.pop(sheetContext, _StoredAction.restore),
              ),
              _storedActionButton(
                scheme,
                icon: Icons.download_outlined,
                label: _s('保存到下载目录', 'Save to Downloads'),
                onTap: () => Navigator.pop(sheetContext, _StoredAction.save),
              ),
              _storedActionButton(
                scheme,
                icon: Icons.ios_share_outlined,
                label: _s('分享', 'Share'),
                onTap: () => Navigator.pop(sheetContext, _StoredAction.share),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () =>
                          Navigator.pop(sheetContext, _StoredAction.lock),
                      icon: Icon(
                        item.locked
                            ? Icons.lock_open_outlined
                            : Icons.lock_outline_rounded,
                        size: 17,
                      ),
                      label: Text(
                        item.locked
                            ? _s('解锁这份', 'Unlock')
                            : _s('锁定这份', 'Lock'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () =>
                          Navigator.pop(sheetContext, _StoredAction.delete),
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                      label: Text(_s('删除这份', 'Delete')),
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(_s('关闭', 'Close')),
                ),
              ),
              const SizedBox(height: 2),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _StoredAction.restore:
        await _restoreFromPath(item.path, label: _fileNameText(item.name));
        break;
      case _StoredAction.save:
        await _saveStoredToDownloads(item);
        break;
      case _StoredAction.share:
        await _sharePath(item.path, _fileNameText(item.name), _s('本机备份', 'Backup'));
        break;
      case _StoredAction.lock:
        await _toggleLock(item);
        break;
      case _StoredAction.delete:
        await _confirmDeleteStored(item);
        break;
    }
  }

  Widget _storedActionButton(
    ColorScheme scheme, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Align(alignment: Alignment.centerLeft, child: Text(label)),
        style: TextButton.styleFrom(
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(42),
          foregroundColor: scheme.onSurface,
        ),
      ),
    );
  }

  Future<void> _saveStoredToDownloads(StoredBackup item) async {
    String? saved;
    await _runBusy(_s('保存', 'Save'), () async {
      saved = await TransferService.saveToDownloads(
        path: item.path,
        name: _fileNameText(item.name),
        mime: 'application/octet-stream',
      );
    });
    if (!mounted) return;
    if (saved == null || saved!.isEmpty) {
      await _showError(
        _s('保存没完成', 'Save did not finish'),
        _s(
          '系统没有把文件写进下载目录。可以改用分享面板，或稍后再试。',
          'The system did not write the file into Downloads. Try the share sheet instead, or try again later.',
        ),
      );
      return;
    }
    _snack(_s('已保存到 $saved', 'Saved to $saved'));
  }

  Future<void> _sharePath(String path, String name, String label) async {
    bool ok = false;
    await _runBusy(_s('分享', 'Share'), () async {
      ok = await TransferService.shareFile(
        path: path,
        mime: 'application/octet-stream',
        title: name,
      );
    });
    if (!mounted) return;
    if (!ok) {
      await _showError(
        _s('分享没打开', 'The share sheet did not open'),
        _s(
          '系统没有返回可用的分享目标。可以改用“保存到下载目录”。',
          'The system returned no share target. Try "Save to Downloads" instead.',
        ),
      );
      return;
    }
    _snack(
      _en ? '$label handed to the share sheet' : '$label已交给系统分享面板',
    );
  }

  Future<void> _toggleLock(StoredBackup item) async {
    final bool target = !item.locked;
    final bool ok = await _runBusy(
      _s('更新锁定状态', 'Update lock state'),
      () async {
        await BackupStore.setLocked(item, target);
        await _loadStored();
      },
    );
    if (!mounted || !ok) return;
    _snack(
      target
          ? _s('已锁定；这份不会被自动清理', 'Locked; this file is no longer cleaned up automatically')
          : _s('已解锁；这份会重新参与自动清理', 'Unlocked; this file is cleaned up automatically again'),
    );
  }

  Future<void> _confirmDeleteStored(StoredBackup item) async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(_s('删除这份本机备份？', 'Delete this backup?')),
        content: Text(
          item.locked
              ? (_en
                    ? 'This deletes "${_fileNameText(item.name)}".\n\nIt is locked; locking only stops automatic clean-up, not a manual delete.\n\nCopies saved in Downloads are not affected.'
                    : '将删除「${item.name}」。\n\n这份已锁定；锁定只挡自动清理，不挡手动删除。\n\n下载目录里另存的文件不受影响。')
              : (_en
                    ? 'This deletes "${_fileNameText(item.name)}".\n\nOnly the copy kept in the app is deleted; files saved in Downloads are not affected.'
                    : '将删除「${item.name}」。\n\n只删本机留档；下载目录里另存的文件不受影响。'),
          style: const TextStyle(height: 1.55),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s('取消', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: scheme.error),
            child: Text(_s('删除', 'Delete')),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final bool done = await _runBusy(_s('删除', 'Delete'), () async {
      await BackupStore.delete(item);
      await _loadStored();
    });
    if (mounted && done) {
      _snack(_s('已删除一份本机备份', 'One backup was deleted'));
    }
  }

  Future<void> _clearAllStored() async {
    if (_stored.isEmpty) return;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int totalBytes = _stored.fold<int>(
      0,
      (int sum, StoredBackup item) => sum + item.bytes,
    );
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(_s('清空全部本机备份？', 'Delete every backup on this device?')),
        content: Text(
          _en
              ? 'This deletes all ${_stored.length} backups kept in the app, ${_sizeText(totalBytes)} in total, including locked ones.\n\nFiles saved in Downloads are not affected.\n\nThis cannot be undone.'
              : '将删除本机留档里的 ${_stored.length} 份备份，共 ${_sizeText(totalBytes)}，包括已锁定的。\n\n'
                    '下载目录里另存的文件不受影响。\n\n这个操作不能撤销。',
          style: const TextStyle(height: 1.55),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s('取消', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: scheme.error),
            child: Text(_s('清空全部', 'Clear all')),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    int deleted = 0;
    final bool done = await _runBusy(_s('清空', 'Clear'), () async {
      deleted = await BackupStore.clearAll();
      await _loadStored();
    });
    if (!mounted || !done) return;
    _snack(
      _en
          ? '$deleted backup${deleted == 1 ? '' : 's'} cleared'
          : '已清空 $deleted 份本机备份',
    );
  }

  Future<void> _openRetentionSettings() async {
    final int manual = _nearest(<int>[3, 5, 8, 10], _retention.manualKeep);
    final int auto = _nearest(<int>[2, 3, 5], _retention.autoKeep);
    final int totalMb = _nearest(<int>[
      50,
      100,
      200,
      500,
    ], _retention.totalLimitMb);
    final (int, int, int)? choice = await showModalBottomSheet<(int, int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        int selectedManual = manual;
        int selectedAuto = auto;
        int selectedTotal = totalMb;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final ColorScheme scheme = Theme.of(context).colorScheme;
            Widget optionChips({
              required List<int> values,
              required int selected,
              required String suffix,
              required ValueChanged<int> onSelected,
            }) {
              return Row(
                children: <Widget>[
                  for (int i = 0; i < values.length; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: i == values.length - 1 ? 0 : 8,
                        ),
                        child: ChoiceChip(
                          label: Text(
                            '${values[i]}$suffix',
                            textAlign: TextAlign.center,
                          ),
                          selected: values[i] == selected,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: values[i] == selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                          onSelected: (_) =>
                              setSheetState(() => onSelected(values[i])),
                        ),
                      ),
                    ),
                ],
              );
            }

            return _SheetShell(
              title: _s('保留设置', 'Retention settings'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _s('手动备份保留份数', 'Manual backups to keep'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  optionChips(
                    values: <int>[3, 5, 8, 10],
                    selected: selectedManual,
                    suffix: _s(' 份', ''),
                    onSelected: (int value) => selectedManual = value,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _s('恢复前快照保留份数', 'Pre-restore snapshots to keep'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  optionChips(
                    values: <int>[2, 3, 5],
                    selected: selectedAuto,
                    suffix: _s(' 份', ''),
                    onSelected: (int value) => selectedAuto = value,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _s('本机备份总容量上限', 'Total size limit for backups here'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  optionChips(
                    values: <int>[50, 100, 200, 500],
                    selected: selectedTotal,
                    suffix: ' MB',
                    onSelected: (int value) => selectedTotal = value,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _s(
                      '锁定项不参与自动清理，但仍计入份数与容量。全部锁定时可能超过上限，页面会提示。',
                      'Locked files are skipped by automatic clean-up but still count towards the limits. If every file is locked the total may exceed the limit, and the page will say so.',
                    ),
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: Text(_s('取消', 'Cancel')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(sheetContext, (
                            selectedManual,
                            selectedAuto,
                            selectedTotal,
                          )),
                          child: Text(_s('保存设置', 'Save settings')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            );
          },
        );
      },
    );
    if (!mounted || choice == null) return;
    final bool ok = await _runBusy(
      _s('保存保留设置', 'Save retention settings'),
      () async {
        await BackupStore.writePolicy(
          manualKeep: choice.$1,
          autoKeep: choice.$2,
          totalLimitBytes: choice.$3 * 1024 * 1024,
        );
        await _loadStored();
      },
    );
    if (!mounted || !ok) return;
    _snack(
      _s(
        '保留设置已保存，并按新规则清理了一次',
        'Retention settings saved, and the new rules were applied once',
      ),
    );
  }

  int _nearest(List<int> values, int target) {
    var best = values.first;
    for (final int value in values) {
      if ((value - target).abs() < (best - target).abs()) best = value;
    }
    return best;
  }

  Widget _countsSummary(ColorScheme scheme, Map<String, int> counts) {
    const List<String> order = <String>[
      '错题本',
      '账本',
      '工时',
      '专注',
      '体重训练',
      '便签',
      '认知树',
      '倒计时',
      '计算器',
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (final String key in order)
          if (counts.containsKey(key))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                '${_countLabel(key)} ${counts[key] ?? 0}',
                style: TextStyle(fontSize: 10.5, color: scheme.onSurface),
              ),
            ),
      ],
    );
  }

  /// 本机备份的文件名前缀是解析依据，落盘保持中文；英文界面只换显示。
  String _fileNameText(String name) {
    if (!_en) return name;
    return name
        .replaceFirst('寻烬全量备份-', 'Xunji full backup-')
        .replaceFirst('恢复前快照-', 'Pre-restore snapshot-');
  }

  /// 计数键是备份格式里的中文标签，英文界面只换显示名，键本身不动。
  String _countLabel(String key) {    if (!_en) return key;
    switch (key) {
      case '错题本':
        return 'Mistakes';
      case '账本':
        return 'Ledger';
      case '工时':
        return 'Timesheet';
      case '专注':
        return 'Focus';
      case '体重训练':
        return 'Fitness';
      case '便签':
        return 'Notes';
      case '认知树':
        return 'Tree';
      case '倒计时':
        return 'Countdowns';
      case '计算器':
        return 'Calculators';
      default:
        return key;
    }
  }

  String _fileNameOf(String path) => path.split(RegExp(r'[\\/]')).last;

  String _stamp(DateTime at) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
  }

  String _sizeText(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        10,
        18,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outline.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
