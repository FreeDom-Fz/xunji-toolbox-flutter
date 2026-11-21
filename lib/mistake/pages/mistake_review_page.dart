import 'dart:io';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../data/mistake_store.dart';
import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';
import '../services/mistake_native.dart';
import '../services/mistake_reminder.dart';
import '../widgets/mistake_image.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 重做队列：题干 → 自己先做 → 翻答案 → 会了 / 还错
///
/// 队列在进入页面时取一次快照，做过的题不会因为 store 变化而重复出现；
/// 中途退出也没关系，已判过的题已经落盘，下次进来只剩没做的。
class MistakeReviewPage extends StatefulWidget {
  const MistakeReviewPage({super.key});

  @override
  State<MistakeReviewPage> createState() => _MistakeReviewPageState();
}

class _MistakeReviewPageState extends State<MistakeReviewPage> {
  final List<MistakeItem> _queue = <MistakeItem>[];
  int _index = 0;
  int _known = 0;
  int _wrong = 0;
  bool _showAnswer = false;
  bool _ready = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
    if (!mounted) return;
    setState(() {
      _queue
        ..clear()
        ..addAll(MistakeStore.instance.due());
      _ready = true;
    });
    // 图片目录只是给缩略图拼路径，晚一点拿到也不影响文字题目
    MistakeNative.imagesDir();
  }

  Future<void> _judge({required bool known}) async {
    if (_busy || _index >= _queue.length) return;
    setState(() => _busy = true);
    final MistakeItem item = _queue[_index];
    try {
      await MistakeStore.instance.review(item.id, known: known);
      final MistakeItem? next = MistakeStore.instance.itemById(item.id);
      if (!mounted) return;
      setState(() {
        if (known) {
          _known++;
        } else {
          _wrong++;
        }
        _index++;
        _showAnswer = false;
        _busy = false;
      });
      // 提醒可以慢一拍，不能卡住判题后的翻页
      MistakeReminder.sync(MistakeStore.instance, force: true);
      final String tip = next == null
          ? ''
          : next.mastered
          ? _s('这道题标为已掌握', 'Marked as mastered')
          : _s('下次复习：${MistakeEngine.dayText(next.nextReviewAt!, DateTime.now())} 09:00', 'Next review: ${MistakeEngine.dayText(next.nextReviewAt!, DateTime.now())} 09:00');
      if (tip.isNotEmpty) {
        AppToast.show(context, SnackBar(content: Text(tip), duration: const Duration(milliseconds: 1600)));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.show(context, SnackBar(content: Text(_s('没记上：$error', 'Not recorded: $error'))));
    }
  }

  void _skip() {
    if (_index >= _queue.length) return;
    setState(() {
      _index++;
      _showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool finished = _ready && _index >= _queue.length;
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _s('重做错题', 'Redo mistakes'),
              subtitle: !_ready
                  ? _s('正在准备今天该做的题', 'Preparing today\'s queue')
                  : finished
                  ? _s('本轮复习完成', 'This round is done')
                  : _s('第 ${_index + 1} / ${_queue.length} 题 · 先自己写，再翻答案', 'Item ${_index + 1} of ${_queue.length} · work it out, then reveal'),
            ),
            Expanded(
              child: !_ready
                  ? const Center(child: CircularProgressIndicator())
                  : finished
                  ? _DoneView(reviewed: _known + _wrong, known: _known, wrong: _wrong, empty: _queue.isEmpty)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: <Widget>[
                        _QuestionCard(
                          item: _queue[_index],
                          showAnswer: _showAnswer,
                          onReveal: () => setState(() => _showAnswer = true),
                        ),
                        const SizedBox(height: 16),
                        if (!_showAnswer) ...<Widget>[
                          SizedBox(
                            height: 48,
                            child: FilledButton(
                              key: const ValueKey<String>('review_show_answer'),
                              onPressed: () => setState(() => _showAnswer = true),
                              child: Text(_s('想好了，看答案', 'Ready; show the answer')),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            key: const ValueKey<String>('review_skip'),
                            onPressed: _skip,
                            child: Text(_s('这题先跳过，下次再说', 'Skip this one for now'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                          ),
                        ] else ...<Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: OutlinedButton(
                                    key: const ValueKey<String>('review_wrong'),
                                    onPressed: _busy ? null : () => _judge(known: false),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: palette.danger,
                                      side: BorderSide(color: palette.danger.withValues(alpha: 0.45)),
                                    ),
                                    child: Text(_s('还错，三天后再来', 'Still wrong; back in three days')),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: FilledButton(
                                    key: const ValueKey<String>('review_known'),
                                    onPressed: _busy ? null : () => _judge(known: true),
                                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                                    child: Text(_s('会了', 'Got it')),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _s(
                              '「会了」一次进一周后，再一次标掌握；「还错」退回首次并累加错误次数。',
                              'One pass moves it a week out, the next marks it mastered; still wrong sends it back to the start and adds a miss.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.item, required this.showAnswer, required this.onReveal});

  final MistakeItem item;
  final bool showAnswer;
  final VoidCallback onReveal;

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
    final Color cause = _causeColor(palette);
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (item.subject.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.brandBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    MistakeEngine.subjectLabel(item.subject),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: palette.brandBlueDark),
                  ),
                ),
              if (item.chapter.isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    item.chapter,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.textSecondary),
                  ),
                ),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: cause.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.cause.label,
                  style: TextStyle(fontSize: 10, color: cause, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _s('题干', 'Question'),
            style: TextStyle(fontSize: 11, letterSpacing: 1, color: palette.textTertiary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (item.promptImage.isNotEmpty) _AnswerImageBlock(name: item.promptImage),
          if (item.question.isNotEmpty) ...<Widget>[
            if (item.promptImage.isNotEmpty) const SizedBox(height: 10),
            Text(
              item.question,
              style: TextStyle(
                fontSize: item.promptImage.isNotEmpty ? 13 : 16,
                height: item.promptImage.isNotEmpty ? 1.6 : 1.7,
                color: item.promptImage.isNotEmpty ? palette.textSecondary : palette.textPrimary,
                fontWeight: item.promptImage.isNotEmpty ? FontWeight.w400 : FontWeight.w600,
              ),
            ),
          ],
          if (item.promptImage.isEmpty && item.question.isEmpty)
            Text(
              _s('（这道题没有题干文字）', '(This item has no question text)'),
              style: TextStyle(fontSize: 16, height: 1.7, color: palette.textPrimary, fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 18),
          Divider(height: 1, color: palette.cardStroke),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Text(
                _s('答案', 'Answer'),
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  color: palette.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (!showAnswer) Text(_s('遮住了，先自己想', 'Hidden; think it through'), style: TextStyle(fontSize: 11, color: palette.textTertiary)),
            ],
          ),
          const SizedBox(height: 10),
          if (!showAnswer)
            GestureDetector(
              onTap: onReveal,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 34),
                decoration: BoxDecoration(
                  color: palette.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.cardStroke),
                ),
                child: Column(
                  children: <Widget>[
                    Icon(Icons.visibility_off_outlined, size: 22, color: palette.textTertiary),
                    const SizedBox(height: 6),
                    Text(_s('答案先不看 · 点这里翻开', 'Answer hidden · tap to reveal'), style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                  ],
                ),
              ),
            )
          else ...<Widget>[
            if (item.answerImage.isNotEmpty) _AnswerImageBlock(name: item.answerImage),
            if (item.answerText.isNotEmpty) ...<Widget>[
              if (item.answerImage.isNotEmpty) const SizedBox(height: 10),
              Text(
                item.answerText,
                style: TextStyle(
                  fontSize: item.answerImage.isNotEmpty ? 13 : 15,
                  height: item.answerImage.isNotEmpty ? 1.65 : 1.7,
                  color: item.answerImage.isNotEmpty ? palette.textSecondary : palette.textPrimary,
                ),
              ),
            ],
            if (item.answerImage.isEmpty && item.answerText.isEmpty)
              Text(_s('（没有写答案，回去补一段）', '(No answer written; add one later)'), style: TextStyle(fontSize: 15, height: 1.7, color: palette.textPrimary)),
            if (item.note.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.brandBlue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _s('复盘笔记', 'Review note'),
                      style: TextStyle(fontSize: 10, color: palette.textTertiary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(item.note, style: TextStyle(fontSize: 12, height: 1.6, color: palette.textSecondary)),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AnswerImageBlock extends StatelessWidget {
  const _AnswerImageBlock({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openFull(context),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 120, maxHeight: 330),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(10)),
        child: MistakeImage(name: name, width: double.infinity, height: 300, fit: BoxFit.contain, radius: 10),
      ),
    );
  }

  Future<void> _openFull(BuildContext context) async {
    final String? path = await MistakeNative.pathOf(name);
    if (path == null || !File(path).existsSync()) return;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.black,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
            Flexible(child: InteractiveViewer(maxScale: 4, child: Image.file(File(path)))),
          ],
        ),
      ),
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({required this.reviewed, required this.known, required this.wrong, required this.empty});

  final int reviewed;
  final int known;
  final int wrong;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, size: 32, color: Color(0xFF16A34A)),
            ),
            const SizedBox(height: 18),
            Text(
              empty ? _s('今天没有到期的题', 'Nothing due today') : _s('本轮复习完成', 'This round is done'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              empty
                  ? _s('按排期还没到三天或一周；到点会发通知，也可以回错题本看看全部题目。', 'Nothing has reached the three-day or one-week mark; due items notify you, and the bank shows everything.')
                  : _s('做了 $reviewed 道：会了 $known，还错 $wrong。还错的会退回三天后，再排一次。', '$reviewed reviewed: $known known, $wrong still wrong. Misses go back to a three-day wait.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.65, color: palette.textSecondary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 46,
              child: FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(_s('回到错题本', 'Back to mistakes'))),
            ),
          ],
        ),
      ),
    );
  }
}

