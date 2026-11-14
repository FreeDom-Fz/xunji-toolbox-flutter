import 'package:flutter/material.dart';

import '../../services/transfer_service.dart';
import '../../theme/app_theme.dart';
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
      title: '错题本 · 设置与备份',
      children: <Widget>[
        SheetSection('复习提醒'),
        _ReminderSwitch(store: MistakeStore.instance),
        SheetGap(),
        SheetRow(
          title: _notifGranted ? '通知权限：已开启' : '通知权限：未开启',
          subtitle: _notifGranted ? '三天后、一周后到点会弹通知，点通知直达重做页' : '不开启的话，只能打开 App 才看得到到期',
          showChevron: false,
          checked: _notifGranted,
          onTap: _notifGranted
              ? null
              : () async {
                  final bool ok = await MistakeNative.requestNotificationPermission();
                  if (!mounted) return;
                  setState(() => _notifGranted = ok);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? '通知权限已开启' : '权限没给，去系统设置里打开')));
                },
        ),
        SheetGap(),
        SheetRow(
          title: '发一条测试提醒',
          subtitle: '15 秒后弹一条真通知，用来确认渠道没被系统拦',
          onTap: () async {
            await MistakeNative.testAlarm(title: '寻烬工具箱 · 错题复习测试', body: '这是一条自检通知：看到它说明复习提醒能响。');
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('15 秒后应该会弹一条通知')));
          },
        ),
        SheetGap(),
        SheetRow(title: '去系统通知设置', subtitle: '渠道被关掉时，这里能直接改', onTap: () => MistakeNative.openNotificationSettings()),
        SheetSection('备份与存储'),
        SheetRow(
          title: '导出 zip 备份',
          subtitle: '题目 JSON + 全部图片，换手机可整包恢复（当前 $_bytesText）',
          onTap: () => Navigator.of(context).pop('export'),
        ),
        SheetGap(),
        SheetRow(title: '从 zip 恢复', subtitle: '整体替换当前题库；恢复前建议先导出一份', onTap: () => Navigator.of(context).pop('import')),
        SheetGap(),
        SheetRow(title: '清理没被引用的图片', subtitle: '恢复备份、反复换图后会留下孤儿文件', onTap: () => Navigator.of(context).pop('cleanup')),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(
            '题库上限 ${MistakeStore.maxItems} 道，当前 ${MistakeStore.instance.total} 道；'
            '图片占用 $_bytesText。数据只在本机，卸载即清空。',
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(removed == 0 ? '没有需要清理的图片' : '清掉了 $removed 张没用的图')));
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
    final String fileName = '寻烬-错题本-${now.year}${two(now.month)}${two(now.day)}.zip';
    final String? path = await MistakeNative.exportZip(
      json: MistakeStore.instance.backupJson(),
      images: images,
      fileName: fileName,
    );
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('打包失败，稍后再试')));
      return;
    }
    final bool ok = await TransferService.shareFile(path: path, mime: 'application/zip', title: fileName);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? '备份已生成，选个应用存下来' : '文件生成了，但分享面板没打开')));
  }

  Future<void> _import() async {
    final Map<String, String>? picked = await MistakeNative.importZip();
    if (!mounted || picked == null) return;
    final String json = picked['json'] ?? '';
    if (json.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('这个包里没有错题数据')));
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('用这个备份替换题库？'),
        content: Text(
          '当前 ${MistakeStore.instance.total} 道题会被包里的内容整体替换，恢复后不能撤销。\n'
          '建议先把当前题库导出一份再恢复。',
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('先不动')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('替换')),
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已恢复 $count 道题')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('恢复失败：$error')));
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
        label: const Text('录入错题'),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: '错题本',
              subtitle: '拍照录入 · 三天一周 · 重做与统计',
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('mistake_stats'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: '/mistake/stats'),
                      builder: (_) => const MistakeStatsPage(),
                    ),
                  ),
                  tooltip: '统计',
                  icon: Icon(Icons.insights_rounded, size: 20, color: palette.textSecondary),
                  constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  key: const ValueKey<String>('mistake_settings'),
                  onPressed: _openSettings,
                  tooltip: '设置与备份',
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
                            _BookFilter.all => '全部 ${store.total}',
                            _BookFilter.due => '待重做 $due',
                            _BookFilter.mastered => '已掌握 ${store.masteredCount}',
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
                            label: '全部科目',
                            selected: _subject == null,
                            onTap: () => setState(() => _subject = null),
                          ),
                          const SizedBox(width: 8),
                          for (final String s in subjects) ...<Widget>[
                            ModuleChip(
                              label: s,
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
                  Text(
                    '第一次三天后、第二次一周后各提醒一次；两次都「会了」才标掌握。'
                    '过期的题仍留在「待重做」里，不会因为没打开 App 就消失。',
                    style: TextStyle(fontSize: 11, height: 1.6, color: palette.textTertiary),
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
                child: _Metric(value: '$due', label: '今天该重做', accent: palette.brandBlue),
              ),
              Expanded(
                child: _Metric(value: '$mastered', label: '已掌握', accent: const Color(0xFF16A34A)),
              ),
              Expanded(
                child: _Metric(value: '$total', label: '题库总数', accent: palette.textPrimary),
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
                label: Text('开始重做 · $due 道到期'),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(12)),
              child: Text(
                total == 0 ? '还没有错题，先拍一张录进来' : '今天没有到期的题，按计划走就好',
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
                        Text('文字题', style: TextStyle(fontSize: 10, color: palette.textTertiary)),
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
                  item.title.isEmpty ? '未命名错题' : item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary, height: 1.3),
                ),
                const SizedBox(height: 5),
                Text(
                  <String>[
                    if (item.subject.isNotEmpty) item.subject,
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
                            ? '已掌握'
                            : (dueNow ? '$status${item.wrongCount > 0 ? ' · 还错 ${item.wrongCount} 次' : ''}' : status),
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
      _BookFilter.all => '题库还是空的',
      _BookFilter.due => '没有到期的题',
      _BookFilter.mastered => '还没有标掌握的题',
    };
    final String hint = switch (filter) {
      _BookFilter.all => '拍一张题干、写清答案，三天后它会自己出现在重做队列里',
      _BookFilter.due => '按计划复习完了，等下一次到期再来',
      _BookFilter.mastered => '同一道题两次重做都「会了」，才会进这里',
    };
    return Column(
      children: <Widget>[
        ModuleEmpty(icon: Icons.menu_book_rounded, title: title, hint: hint),
        if (filter == _BookFilter.all)
          FilledButton.tonalIcon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: const Text('录入第一道'),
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
                  '到点提醒',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                const SizedBox(height: 3),
                Text('每天 09:00 检查一次，有到期就弹通知', style: TextStyle(fontSize: 12, color: palette.textSecondary)),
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
