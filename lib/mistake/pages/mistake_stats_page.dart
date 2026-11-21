import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/module_ui.dart';
import '../data/mistake_store.dart';
import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';
import '../services/mistake_storage.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 错题统计：科目分布 / 错因分布 / 反复错 Top / 本周完成率 / 图片占用
class MistakeStatsPage extends StatefulWidget {
  const MistakeStatsPage({super.key});

  @override
  State<MistakeStatsPage> createState() => _MistakeStatsPageState();
}

class _MistakeStatsPageState extends State<MistakeStatsPage> {
  String _bytesText = '—';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
    final int bytes = await MistakeStorage.usedBytes(MistakeStore.instance.allItems);
    if (mounted) {
      setState(() => _bytesText = MistakeStorage.humanBytes(bytes));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final MistakeStore store = MistakeStore.instance;
    final Map<String, int> subjects = store.subjectCounts();
    final Map<MistakeCause, int> causes = store.causeCounts();
    final List<MistakeItem> top = store.topWrong(limit: 8);
    final ({int reviewed, int known}) week = store.weekReview();
    final int images = store.allItems.fold<int>(
      0,
      (int sum, MistakeItem e) => sum + (e.promptImage.isNotEmpty ? 1 : 0) + (e.answerImage.isNotEmpty ? 1 : 0),
    );
    final int maxSubject = subjects.values.fold<int>(0, (int a, int b) => a > b ? a : b);
    final int maxCause = causes.values.fold<int>(0, (int a, int b) => a > b ? a : b);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: _s('错题统计', 'Mistake stats')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                children: <Widget>[
                  ModuleCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _Metric(value: '${store.total}', label: _s('题库总数', 'In the bank'), hint: _s('上限 ${MistakeStore.maxItems}', 'Limit ${MistakeStore.maxItems}')),
                        ),
                        Expanded(
                          child: _Metric(
                            value: '${store.masteredCount}',
                            label: _s('已掌握', 'Mastered'),
                            hint: store.total == 0 ? '0%' : '${(store.masteredCount * 100 / store.total).round()}%',
                            accent: const Color(0xFF16A34A),
                          ),
                        ),
                        Expanded(
                          child: _Metric(
                            value: '${store.dueCount()}',
                            label: _s('待重做', 'Due'),
                            hint: _s('含过期', 'Overdue included'),
                            accent: palette.brandBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  _Section(
                    title: _s('本周完成率', 'Completion this week'),
                    subtitle: _s('周一零点起算，重做后判「会了 / 还错」都算完成', 'Counted from Monday midnight; either verdict after a redo counts'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              week.reviewed == 0 ? '—' : '${(week.known * 100 / week.reviewed).round()}%',
                              style: TextStyle(
                                fontSize: 30,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: palette.brandBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                _s('本周做了 ${week.reviewed} 次 · 会了 ${week.known} 次', '${week.reviewed} this week · ${week.known} known'),
                                style: TextStyle(fontSize: 12, color: palette.textSecondary),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: week.reviewed == 0 ? 0 : week.known / week.reviewed,
                            backgroundColor: palette.surfaceContainer,
                            color: const Color(0xFF16A34A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          week.reviewed == 0 ? _s('这周还没重做过题。做一次就会开始记。', 'No redos this week yet; one is enough to start counting.') : _s('完成率只统计「这周判过的次数」，不是题目数量；一道题本周判两次也记两次。', 'Completion counts verdicts, not items; judging one item twice in a week counts twice.'),
                          style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  _Section(
                    title: _s('科目分布', 'By subject'),
                    subtitle: subjects.isEmpty ? _s('还没有可统计的题', 'Nothing to count yet') : _s('按题数，未填科目归到「未分科目」', 'By item count; unfilled subjects fall under Unassigned'),
                    child: subjects.isEmpty
                        ? _EmptyHint(text: _s('录几道题之后这里会出现分布。', 'Add a few items and the breakdown appears here.'))
                        : Column(
                            children: <Widget>[
                              for (final String key in subjects.keys)
                                _BarRow(
                                  label: MistakeEngine.subjectLabel(key),
                                  value: subjects[key] ?? 0,
                                  max: maxSubject,
                                  color: palette.brandBlue,
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),

                  _Section(
                    title: _s('错因分布', 'By cause'),
                    subtitle: causes.isEmpty ? _s('还没有记录错因', 'No causes recorded yet') : _s('看是「不会」多还是「粗心」多', 'Shows whether gaps or slips dominate'),
                    child: causes.isEmpty
                        ? _EmptyHint(text: _s('录入时选一个错因，重做时就知道该补什么。', 'Pick a cause when adding an item; it tells you what to shore up.'))
                        : Column(
                            children: <Widget>[
                              for (final MistakeCause cause in MistakeCause.values)
                                if ((causes[cause] ?? 0) > 0)
                                  _BarRow(
                                    label: cause.label,
                                    value: causes[cause] ?? 0,
                                    max: maxCause,
                                    color: _causeColor(cause, palette),
                                  ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),

                  _Section(
                    title: _s('反复错 Top', 'Most repeated'),
                    subtitle: top.isEmpty ? _s('还没有错两次以上的题', 'Nothing missed twice yet') : _s('按错误次数排，优先处理这些', 'Sorted by miss count; handle these first'),
                    child: top.isEmpty
                        ? _EmptyHint(text: _s('两次重做都「还错」，就会进这张榜。', 'Two redos marked still wrong put an item on this list.'))
                        : Column(
                            children: <Widget>[
                              for (final MistakeItem item in top)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 22,
                                        height: 22,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: palette.danger.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${item.wrongCount}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: palette.danger,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          item.title.isEmpty ? _s('未命名错题', 'Untitled mistake') : item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 13, color: palette.textPrimary),
                                        ),
                                      ),
                                      if (item.subject.isNotEmpty)
                                        Text(MistakeEngine.subjectLabel(item.subject), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),

                  _Section(
                    title: _s('占用', 'Storage'),
                    subtitle: _s('图片都在应用私有目录，卸载 App 会一起清掉', 'Images live in app-private storage and go with an uninstall'),
                    child: Column(
                      children: <Widget>[
                        _InfoRow(label: _s('题目', 'Items'), value: _s('${store.total} / ${MistakeStore.maxItems} 道', '${store.total} of ${MistakeStore.maxItems}')),
                        _InfoRow(label: _s('图片', 'Images'), value: _s('$images 张', '$images')),
                        _InfoRow(label: _s('图片占用', 'Image size'), value: _bytesText),
                        _InfoRow(label: _s('重做日志', 'Redo log'), value: _s('${store.logs.length} 条', '${store.logs.length} entries')),
                        const SizedBox(height: 4),
                        Text(
                          _s(
                            '超过 ${MistakeStore.maxItems} 道时会自动淘汰最早录入的题；备份会把 JSON 和全部图片打成 zip，恢复时整体替换。',
                            'Past ${MistakeStore.maxItems} items the oldest are dropped; a backup zips the JSON and all images and replaces everything on restore.',
                          ),
                          style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                        ),
                      ],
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

  Color _causeColor(MistakeCause cause, AppPalette palette) {
    switch (cause) {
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
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, required this.hint, this.accent});

  final String value;
  final String label;
  final String hint;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: accent ?? palette.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 11, color: palette.textSecondary)),
        Text(hint, style: TextStyle(fontSize: 10, color: palette.textTertiary)),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(fontSize: 11, color: palette.textTertiary)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.max, required this.color});

  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ),
              Text(
                '$value',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: max <= 0 ? 0 : value / max,
              minHeight: 5,
              backgroundColor: palette.surfaceContainer,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Text(text, style: TextStyle(fontSize: 12, height: 1.5, color: palette.textTertiary));
  }
}
