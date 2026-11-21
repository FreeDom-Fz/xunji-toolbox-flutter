import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../services/transfer_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/mistake_store.dart';
import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';
import '../services/mistake_native.dart';
import '../services/mistake_reminder.dart';
import '../services/mistake_storage.dart';
import '../widgets/mistake_image.dart';
import 'mistake_edit_page.dart';
import 'mistake_review_page.dart';
import 'mistake_stats_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 错题本首页：今天该重做几道、全部题目的筛选列表、录入入口
class MistakeBookPage extends StatefulWidget {
  const MistakeBookPage({super.key});

  @override
  State<MistakeBookPage> createState() => _MistakeBookPageState();
}

enum _BookFilter { all, due, mastered }

class _MistakeBookPageState extends State<MistakeBookPage> {
  _BookFilter _filter = _BookFilter.all;
  String? _subject;
  String _bytesText = '';
  bool _notifGranted = false;

  @override
  void initState() {
    super.initState();
    _ensureLoaded();
    MistakeStore.instance.addListener(_onChanged);
  }

  Future<void> _ensureLoaded() async {
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
    await MistakeNative.imagesDir();
    MistakeReminder.sync(MistakeStore.instance);
    _notifGranted = await MistakeNative.hasNotificationPermission();
    await _refreshStorage();
    if (mounted) setState(() {});
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshStorage() async {
    final int bytes = await MistakeStorage.usedBytes(MistakeStore.instance.allItems);
    if (mounted) setState(() => _bytesText = MistakeStorage.humanBytes(bytes));
  }

  @override
  void dispose() {
    MistakeStore.instance.removeListener(_onChanged);
    super.dispose();
  }

  List<MistakeItem> _visible() {
    final DateTime now = DateTime.now();
    List<MistakeItem> list = MistakeStore.instance.items;
    if (_filter == _BookFilter.due) {
      list = list.where((MistakeItem e) => e.dueAt(now)).toList()
        ..sort((MistakeItem a, MistakeItem b) {
          final DateTime? na = a.nextReviewAt;
          final DateTime? nb = b.nextReviewAt;
          if (na == null || nb == null) return 0;
          return na.compareTo(nb);
        });
    } else if (_filter == _BookFilter.mastered) {
      list = list.where((MistakeItem e) => e.mastered).toList();
    }
    if (_subject != null) {
      list = list.where((MistakeItem e) => e.subject.trim() == _subject).toList();
    }
    return list;
  }

  Future<void> _openEdit([MistakeItem? item]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        settings: const RouteSettings(name: '/mistake/edit'),
        builder: (_) => MistakeEditPage(item: item),
      ),
    );
    if (!mounted) return;
    await _refreshStorage();
  }

  Future<void> _openSettings() async {
    final AppPalette palette = paletteOf(context);
    final String? action = await showAppSheet<String>(
      context,
      title: _s('错题本 · 设置与备份', 'Mistakes · Settings and backup'),
      children: <Widget>[
        SheetSection(_s('复习提醒', 'Review reminders')),
        _ReminderSwitch(store: MistakeStore.instance),
        SheetGap(),
        SheetRow(
          title: _notifGranted ? _s('通知权限：已开启', 'Notifications: on') : _s('通知权限：未开启', 'Notifications: off'),
          subtitle: _notifGranted
              ? _s('三天后、一周后到点会弹通知，点通知直达重做页', 'Due items at day 3 and day 7 send a notification that opens the redo page')
              : _s('不开启的话，只能打开 App 才看得到到期', 'Without it, due items appear only inside the app'),
          showChevron: false,
          checked: _notifGranted,
          onTap: _notifGranted
              ? null
              : () async {
                  final bool ok = await MistakeNative.requestNotificationPermission();
                  if (!mounted) return;
                  setState(() => _notifGranted = ok);
                  AppToast.show(
                    context,
                    SnackBar(
                      content: Text(ok ? _s('通知权限已开启', 'Notifications are on') : _s('权限没给，去系统设置里打开', 'Permission denied; turn it on in system settings')),
                    ),
                  );
                },
        ),
        SheetGap(),
        SheetRow(
          title: _s('发一条测试提醒', 'Send a test reminder'),
          subtitle: _s('15 秒后弹一条真通知，用来确认渠道没被系统拦', 'A real notification fires in 15 seconds to confirm the channel is not blocked'),
          onTap: () async {
            await MistakeNative.testAlarm(
              title: _s('寻烬工具箱 · 错题复习测试', 'Xunji Toolbox · Mistake review test'),
              body: _s('这是一条自检通知：看到它说明复习提醒能响。', 'Self-check notification: if you see it, review reminders work.'),
            );
            if (!mounted) return;
            AppToast.show(context, SnackBar(content: Text(_s('15 秒后应该会弹一条通知', 'A notification should arrive in 15 seconds'))));
          },
        ),
        SheetGap(),
        SheetRow(
          title: _s('去系统通知设置', 'System notification settings'),
          subtitle: _s('渠道被关掉时，这里能直接改', 'Change the channel here when it is off'),
          onTap: () => MistakeNative.openNotificationSettings(),
        ),
        SheetSection(_s('备份与存储', 'Backup and storage')),
        SheetRow(
          title: _s('导出 zip 备份', 'Export a zip backup'),
          subtitle: _s('题目 JSON + 全部图片，换手机可整包恢复（当前 $_bytesText）', 'Question JSON plus every image; restores whole on a new phone (now $_bytesText)'),
          onTap: () => Navigator.of(context).pop('export'),
        ),
        SheetGap(),
        SheetRow(
          title: _s('从 zip 恢复', 'Restore from a zip'),
          subtitle: _s('整体替换当前题库；恢复前建议先导出一份', 'Replaces the whole bank; export a copy first'),
          onTap: () => Navigator.of(context).pop('import'),
        ),
        SheetGap(),
        SheetRow(
          title: _s('清理没被引用的图片', 'Clean up unreferenced images'),
          subtitle: _s('恢复备份、反复换图后会留下孤儿文件', 'Restores and image swaps leave orphan files behind'),
          onTap: () => Navigator.of(context).pop('cleanup'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(
            _s(
              '题库上限 ${MistakeStore.maxItems} 道，当前 ${MistakeStore.instance.total} 道；图片占用 $_bytesText。数据只在本机，卸载即清空。',
              'Limit ${MistakeStore.maxItems} items, ${MistakeStore.instance.total} in use; images take $_bytesText. Data stays on this device and is erased on uninstall.',
            ),
            style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    if (action == 'export') {
      await _export();
    } else if (action == 'import') {
      await _import();
    } else if (action == 'cleanup') {
      final int removed = await MistakeStorage.cleanupUnused(MistakeStore.instance.allItems);
      if (!mounted) return;
      await _refreshStorage();
      if (!mounted) return;
      AppToast.show(
        context,
        SnackBar(
          content: Text(
            removed == 0 ? _s('没有需要清理的图片', 'No images to clean up') : _s('清掉了 $removed 张没用的图', 'Removed $removed unused ${removed == 1 ? 'image' : 'images'}'),
          ),
        ),
      );
    }
  }

  Future<void> _export() async {
    final List<String> images = <String>[];
    for (final MistakeItem e in MistakeStore.instance.allItems) {
      if (e.promptImage.isNotEmpty) images.add(e.promptImage);
      if (e.answerImage.isNotEmpty) images.add(e.answerImage);
    }
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String fileName = _en
        ? 'Xunji-Mistakes-${now.year}${two(now.month)}${two(now.day)}.zip'
        : '寻烬-错题本-${now.year}${two(now.month)}${two(now.day)}.zip';
    final String? path = await MistakeNative.exportZip(
      json: MistakeStore.instance.backupJson(),
      images: images,
      fileName: fileName,
    );
    if (!mounted) return;
    if (path == null) {
      AppToast.show(context, SnackBar(content: Text(_s('打包失败，稍后再试', 'Packaging failed; try again later'))));
      return;
    }
    final bool ok = await TransferService.shareFile(path: path, mime: 'application/zip', title: fileName);
    if (!mounted) return;
    AppToast.show(
      context,
      SnackBar(
        content: Text(ok ? _s('备份已生成，选个应用存下来', 'Backup created; choose an app to save it') : _s('文件生成了，但分享面板没打开', 'File created but the share sheet did not open')),
      ),
    );
  }

  Future<void> _import() async {
    final Map<String, String>? picked = await MistakeNative.importZip();
    if (!mounted || picked == null) return;
    final String json = picked['json'] ?? '';
    if (json.isEmpty) {
      AppToast.show(context, SnackBar(content: Text(_s('这个包里没有错题数据', 'This archive has no mistake data'))));
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(_s('用这个备份替换题库？', 'Replace the bank with this backup?')),
        content: Text(
          _s(
            '当前 ${MistakeStore.instance.total} 道题会被包里的内容整体替换，恢复后不能撤销。\n建议先把当前题库导出一份再恢复。',
            'All ${MistakeStore.instance.total} current items will be replaced by this archive, and it cannot be undone.\nExport the current bank first if you might need it.',
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(_s('先不动', 'Keep as is'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(_s('替换', 'Replace'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final int count = await MistakeStore.instance.restoreFromJson(json);
      await MistakeStorage.cleanupUnused(MistakeStore.instance.allItems);
      MistakeReminder.sync(MistakeStore.instance, force: true);
      await _refreshStorage();
      if (!mounted) return;
      AppToast.show(context, SnackBar(content: Text(_s('已恢复 $count 道题', 'Restored $count ${count == 1 ? 'item' : 'items'}'))));
    } catch (error) {
      if (!mounted) return;
      AppToast.show(context, SnackBar(content: Text(_s('恢复失败：$error', 'Restore failed: $error'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final MistakeStore store = MistakeStore.instance;
    final int due = store.dueCount();
    final List<MistakeItem> list = _visible();
    final List<String> subjects = store.subjects;

    return Scaffold(
      backgroundColor: palette.surface,
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('mistake_add'),
        onPressed: () => _openEdit(),
        icon: const Icon(Icons.add_a_photo_outlined, size: 20),
        label: Text(_s('录入错题', 'Add mistake')),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _s('错题本', 'Mistakes'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('mistake_stats'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: '/mistake/stats'),
                      builder: (_) => const MistakeStatsPage(),
                    ),
                  ),
                  tooltip: _s('统计', 'Stats'),
                  icon: Icon(Icons.insights_rounded, size: 20, color: palette.textSecondary),
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  key: const ValueKey<String>('mistake_settings'),
                  onPressed: _openSettings,
                  tooltip: _s('设置与备份', 'Settings and backup'),
                  icon: Icon(Icons.tune_rounded, size: 20, color: palette.textSecondary),
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(width: 4),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 96),
                children: <Widget>[
                  _SummaryCard(
                    due: due,
                    mastered: store.masteredCount,
                    total: store.total,
                    onStart: due == 0
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              settings: const RouteSettings(name: '/mistake/review'),
                              builder: (_) => const MistakeReviewPage(),
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      for (final _BookFilter f in _BookFilter.values) ...<Widget>[
                        ModuleChip(
                          label: switch (f) {
                            _BookFilter.all => _s('全部 ${store.total}', 'All ${store.total}'),
                            _BookFilter.due => _s('待重做 $due', 'Due $due'),
                            _BookFilter.mastered => _s('已掌握 ${store.masteredCount}', 'Mastered ${store.masteredCount}'),
                          },
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                      const Spacer(),
                    ],
                  ),
                  if (subjects.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: <Widget>[
                          ModuleChip(
                            label: _s('全部科目', 'All subjects'),
                            selected: _subject == null,
                            onTap: () => setState(() => _subject = null),
                          ),
                          const SizedBox(width: 8),
                          for (final String s in subjects) ...<Widget>[
                            ModuleChip(
                              label: MistakeEngine.subjectLabel(s),
                              selected: _subject == s,
                              onTap: () => setState(() => _subject = _subject == s ? null : s),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (list.isEmpty)
                    _EmptyList(filter: _filter, onAdd: () => _openEdit())
                  else
                    for (final MistakeItem item in list) ...<Widget>[
                      _MistakeCard(item: item, onTap: () => _openEdit(item)),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.due, required this.mastered, required this.total, required this.onStart});

  final int due;
  final int mastered;
  final int total;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(value: '$due', label: _s('今天该重做', 'Due today'), accent: palette.brandBlue),
              ),
              Expanded(
                child: _Metric(value: '$mastered', label: _s('已掌握', 'Mastered'), accent: const Color(0xFF16A34A)),
              ),
              Expanded(
                child: _Metric(value: '$total', label: _s('题库总数', 'In the bank'), accent: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (due > 0)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                key: const ValueKey<String>('mistake_start_review'),
                onPressed: onStart,
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: Text(_en ? 'Start review · $due due' : '开始重做 · $due 道到期'),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(12)),
              child: Text(
                total == 0
                    ? _s('还没有错题，先拍一张录进来', 'No mistakes yet; photograph one to start')
                    : _s('今天没有到期的题，按计划走就好', 'Nothing due today; keep to the schedule'),
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, required this.accent});

  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: accent, height: 1.1),
        ),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
      ],
    );
  }
}

class _MistakeCard extends StatelessWidget {
  const _MistakeCard({required this.item, required this.onTap});

  final MistakeItem item;
  final VoidCallback onTap;

  Color _causeColor(AppPalette palette) {
    switch (item.cause) {
      case MistakeCause.concept:
        return palette.brandBlue;
      case MistakeCause.calculation:
        return const Color(0xFFD97706);
      case MistakeCause.careless:
        return const Color(0xFF9333EA);
      case MistakeCause.unknown:
        return palette.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime now = DateTime.now();
    final String status = MistakeEngine.statusText(item, now);
    final bool dueNow = item.dueAt(now);
    return ModuleCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 74,
            height: 74,
            child: item.promptImage.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: palette.surfaceContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.cardStroke),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.article_outlined, size: 20, color: palette.textTertiary),
                        const SizedBox(height: 4),
                        Text(_s('文字题', 'Text'), style: TextStyle(fontSize: 10, color: palette.textTertiary)),
                      ],
                    ),
                  )
                : MistakeImage(name: item.promptImage, width: 74, height: 74, radius: 10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title.isEmpty ? _s('未命名错题', 'Untitled mistake') : item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary, height: 1.3),
                ),
                const SizedBox(height: 5),
                Text(
                  <String>[
                    if (item.subject.isNotEmpty) MistakeEngine.subjectLabel(item.subject),
                    if (item.chapter.isNotEmpty) item.chapter,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.textSecondary),
                ),
                const SizedBox(height: 7),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: _causeColor(palette).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.cause.shortLabel,
                        style: TextStyle(fontSize: 10, color: _causeColor(palette), fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.mastered
                            ? _s('已掌握', 'Mastered')
                            : (dueNow
                                  ? '$status${item.wrongCount > 0 ? (_en ? ' · wrong ${item.wrongCount} ${item.wrongCount == 1 ? 'time' : 'times'}' : ' · 还错 ${item.wrongCount} 次') : ''}'
                                  : status),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: item.mastered
                              ? const Color(0xFF16A34A)
                              : (dueNow ? palette.brandBlue : palette.textTertiary),
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: palette.textTertiary),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.filter, required this.onAdd});

  final _BookFilter filter;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final String title = switch (filter) {
      _BookFilter.all => _s('题库还是空的', 'The bank is empty'),
      _BookFilter.due => _s('没有到期的题', 'Nothing is due'),
      _BookFilter.mastered => _s('还没有标掌握的题', 'Nothing mastered yet'),
    };
    final String hint = switch (filter) {
      _BookFilter.all => _s('点右下角录入第一道', 'Add the first one from the corner button'),
      _BookFilter.due => '',
      _BookFilter.mastered => '',
    };
    return Column(
      children: <Widget>[
        ModuleEmpty(icon: Icons.menu_book_rounded, title: title, hint: hint),
        if (filter == _BookFilter.all)
          FilledButton.tonalIcon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: Text(_s('录入第一道', 'Add the first one')),
          ),
      ],
    );
  }
}

class _ReminderSwitch extends StatelessWidget {
  const _ReminderSwitch({required this.store});

  final MistakeStore store;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _s('到点提醒', 'Scheduled reminders'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                const SizedBox(height: 3),
                Text(
                  _s('每天 09:00 检查一次，有到期就弹通知', 'Checked once a day at 09:00; due items notify'),
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          Switch(
            key: const ValueKey<String>('mistake_reminder_switch'),
            value: store.reminderOn,
            onChanged: (bool on) async {
              await store.setReminderOn(on);
              MistakeReminder.sync(store, force: true);
            },
          ),
        ],
      ),
    );
  }
}
