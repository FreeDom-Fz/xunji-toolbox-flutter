import 'dart:async';

import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../checkin/engine/checkin_engine.dart';
import '../checkin/models/checkin_models.dart';
import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../memo/data/memo_store.dart';
import '../memo/engine/memo_engine.dart';
import '../memo/memo_router.dart';
import '../memo/models/memo_models.dart';
import '../memo/pages/memo_compose_sheet.dart';
import '../memo/services/memo_reminder.dart';
import '../search/search_models.dart';
import '../search/search_service.dart';
import '../search/today_page.dart';
import '../theme/app_theme.dart';
import 'module_catalog.dart';

/// 首页新增的三段：便签入口行、打卡 / 待办双页卡、今日概要卡。
///
/// 分工是写死在结构里的：三格点击直达编辑；左卡在首页直接勾选（打卡第一页、
/// 待办第二页）；右卡只读今日汇总，点卡头进记录页。快捷栏照旧进模块主页，
/// 所以同一件事出现两次时，两处长得不一样、走的路径也不一样。
class HomeMemoEntries extends StatelessWidget {
  const HomeMemoEntries({super.key, required this.palette});

  final AppPalette palette;

  static const double gap = 8;
  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _MemoEntry(
            key: const ValueKey<String>('home_memo_quick'),
            palette: palette,
            icon: Icons.edit_note_rounded,
            label: tr(context, '随手记'),
            onTap: () => MemoRouter.openQuick(context),
          ),
        ),
        const SizedBox(width: gap),
        Expanded(
          child: _MemoEntry(
            key: const ValueKey<String>('home_memo_todo'),
            palette: palette,
            icon: Icons.check_circle_outline_rounded,
            label: tr(context, '待办'),
            onTap: () => _composeTodo(context),
          ),
        ),
        const SizedBox(width: gap),
        Expanded(
          child: _MemoEntry(
            key: const ValueKey<String>('home_memo_diary'),
            palette: palette,
            icon: Icons.auto_stories_rounded,
            label: tr(context, '日记'),
            onTap: () => MemoRouter.openDiary(context),
          ),
        ),
      ],
    );
  }
}

class _MemoEntry extends StatelessWidget {
  const _MemoEntry({
    super.key,
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: HomeMemoEntries.height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 17, color: palette.brandBlueDark),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 打卡 / 待办两张并排卡（1:1）。左卡横滑两页，页码点在底部。
class HomeSwipeCard extends StatefulWidget {
  const HomeSwipeCard({super.key, required this.palette, this.page});

  final AppPalette palette;

  /// 当前页（0 = 打卡，1 = 待办）。
  ///
  /// 换肤是「两套完整场景叠放」：新旧两份首页各建一个本组件。页码如果只活在某一份
  /// 的 State 里，扩散时露出的是另一份的初始值（第一页），提交后重建的新场景又停在
  /// 第一页 ——支付宝式地闪一下再跳回来。所以这个值必须放到两套场景之外，
  /// 与首页滚动偏移、快捷栏偏移同一性质。传 null 时自建一份（单独使用 / 测试用）。
  final ValueNotifier<int>? page;

  @override
  State<HomeSwipeCard> createState() => _HomeSwipeCardState();
}

class _HomeSwipeCardState extends State<HomeSwipeCard> {
  late final ValueNotifier<int> _page = widget.page ?? ValueNotifier<int>(0);
  late final bool _ownsPage = widget.page == null;

  /// 新场景创建时直接从共享值起步，首帧就落在正确的页上，不会有「先回第一页」的过程。
  late final PageController _controller = PageController(
    initialPage: _page.value,
  );

  @override
  void initState() {
    super.initState();
    _page.addListener(_onPageNotifier);
  }

  @override
  void dispose() {
    _page.removeListener(_onPageNotifier);
    if (_ownsPage) _page.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 共享值被另一套场景（或本场景）改动时，让本场景的 PageView 也走到同一页。
  void _onPageNotifier() {
    if (!mounted) return;
    setState(() {});
    if (!_controller.hasClients) return;
    final int shown = (_controller.page ?? _page.value.toDouble()).round();
    if (shown != _page.value) _controller.jumpToPage(_page.value);
  }

  void _onPageChanged(int index) {
    if (_page.value != index) {
      _page.value = index;
      return;
    }
    if (mounted) setState(() {});
  }

  /// 横滑的一页：按离中心距离淡出并轻微缩小，避免两页在同一个卡片窗口里
  /// 同时硬裁。每页留 6dp 水平空白，滑动中撞到边缘的是留白而非文字。
  Widget _fadePage(int index, Widget child) {
    return AnimatedBuilder(
      animation: _controller,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: child,
      ),
      builder: (BuildContext context, Widget? child) {
        double delta = 0;
        if (_controller.hasClients && _controller.position.hasContentDimensions) {
          delta = (_controller.page ?? _page.value.toDouble()) - index;
        }
        final double t = delta.abs().clamp(0.0, 1.0);
        return Opacity(
          opacity: (1 - t).clamp(0.0, 1.0),
          child: Transform.scale(scale: 1 - 0.06 * t, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = widget.palette;
    final int page = _page.value;
    final List<CheckInHabit> habits = CheckInStore.instance.habits;
    final List<MemoItem> todos = MemoStore.instance.todos
        .where((MemoItem e) => !e.done)
        .toList();

    return _CardShell(
      key: const ValueKey<String>('home_swipe_card'),
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CardHeader(
            palette: palette,
            title: page == 0 ? tr(context, '打卡') : tr(context, '待办'),
            onTap: () => _openModule(context, page == 0 ? 'checkin' : 'memo'),
          ),
          Expanded(
            child: PageView(
              key: const ValueKey<String>('home_swipe_pages'),
              controller: _controller,
              onPageChanged: _onPageChanged,
              children: <Widget>[
                _fadePage(0, _HabitPage(palette: palette, habits: habits)),
                _fadePage(1, _TodoPage(palette: palette, todos: todos)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Row(
              key: const ValueKey<String>('home_swipe_dots'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < 2; i++)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == page
                          ? palette.brandBlueDark
                          : palette.textTertiary.withValues(alpha: 0.32),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitPage extends StatelessWidget {
  const _HabitPage({required this.palette, required this.habits});

  final AppPalette palette;
  final List<CheckInHabit> habits;

  @override
  Widget build(BuildContext context) {
    if (habits.isEmpty) {
      return _CardEmpty(palette: palette, text: tr(context, '还没有打卡项'));
    }
    final DateTime today = DateTime.now();
    return ListView.builder(
      key: const ValueKey<String>('home_swipe_habits'),
      padding: EdgeInsets.zero,
      physics: const ClampingScrollPhysics(),
      itemCount: habits.length,
      itemBuilder: (BuildContext context, int index) {
        final CheckInHabit habit = habits[index];
        final bool checked = habit.checkedOn(today);
        final int streak = CheckInEngine.currentStreak(habit.days, today);
        return _HabitRow(
          key: ValueKey<String>('home_habit_${habit.id}'),
          palette: palette,
          name: habit.name,
          checked: checked,
          trailing: streak > 0
              ? (LanguageStore.instance.isEnglish ? '$streak d' : '$streak 天')
              : tr(context, '未开始'),
          onTap: () => CheckInStore.instance.toggleDay(habit.id, today),
        );
      },
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({
    super.key,
    required this.palette,
    required this.name,
    required this.checked,
    required this.trailing,
    required this.onTap,
  });

  final AppPalette palette;
  final String name;
  final bool checked;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 38,
        child: Row(
          children: <Widget>[
            _CheckDot(palette: palette, checked: checked),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: checked ? FontWeight.w500 : FontWeight.w600,
                  color: checked ? palette.textTertiary : palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              trailing,
              maxLines: 1,
              style: TextStyle(fontSize: 10.5, color: palette.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodoPage extends StatelessWidget {
  const _TodoPage({required this.palette, required this.todos});

  final AppPalette palette;
  final List<MemoItem> todos;

  @override
  Widget build(BuildContext context) {
    if (todos.isEmpty) {
      return _CardEmpty(palette: palette, text: tr(context, '待办都清空了'));
    }
    return ListView.builder(
      key: const ValueKey<String>('home_swipe_todos'),
      padding: EdgeInsets.zero,
      physics: const ClampingScrollPhysics(),
      itemCount: todos.length,
      itemBuilder: (BuildContext context, int index) {
        final MemoItem item = todos[index];
        return _TodoRow(
          key: ValueKey<String>('home_todo_${item.id}'),
          palette: palette,
          text: item.displayTitle,
          due: item.dueAt == null ? '' : _dueShort(item.dueAt!),
          overdue: _isOverdue(item.dueAt),
          onTap: () => MemoStore.instance.toggleDone(item.id),
        );
      },
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({
    super.key,
    required this.palette,
    required this.text,
    required this.due,
    required this.overdue,
    required this.onTap,
  });

  final AppPalette palette;
  final String text;
  final String due;
  final bool overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 38,
        child: Row(
          children: <Widget>[
            _CheckDot(palette: palette, checked: false),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (due.isNotEmpty) ...<Widget>[
              const SizedBox(width: 4),
              Text(
                due,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  color: overdue ? palette.danger : palette.textTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 今日概要：三项只读汇总 + 一行日记状态
class HomeTodayCard extends StatelessWidget {
  const HomeTodayCard({super.key, required this.palette, this.onOpenToday});

  final AppPalette palette;

  /// 点卡头「今日」。
  ///
  /// 首页传的是 MainPage 的「切到记录 Tab」，与「最近记录 → 全部」同一个回调：
  /// 记录页本身就是那个 Tab，有 Scaffold、有 SafeArea、配色随主题走。
  /// 传 null 时才自己开一个页（并补上 Scaffold 与安全区，不能裸着 push 内容页）。
  final VoidCallback? onOpenToday;

  @override
  Widget build(BuildContext context) {
    final TodaySnapshot snapshot = SearchService.today();
    final int diaryCount = _todayDiaryCount();

    return _CardShell(
      key: const ValueKey<String>('home_today_card'),
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CardHeader(
            palette: palette,
            title: tr(context, '今日'),
            onTap: onOpenToday ?? () => unawaited(_pushTodayPage(context)),
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: _TodayRow(
                    palette: palette,
                    label: tr(context, '专注'),
                    value: LanguageStore.instance.isEnglish
                        ? '${snapshot.focusMinutes} min'
                        : '${snapshot.focusMinutes} 分钟',
                  ),
                ),
                Expanded(
                  child: _TodayRow(
                    palette: palette,
                    label: tr(context, '完成'),
                    value: LanguageStore.instance.isEnglish
                        ? '${snapshot.todoDone} '
                            '${snapshot.todoDone == 1 ? 'task' : 'tasks'}'
                        : '${snapshot.todoDone} 件',
                  ),
                ),
                Expanded(
                  child: _TodayRow(
                    palette: palette,
                    label: tr(context, '记录'),
                    value: LanguageStore.instance.isEnglish
                        ? '${snapshot.entries.length} '
                            '${snapshot.entries.length == 1 ? 'entry' : 'entries'}'
                        : '${snapshot.entries.length} 条',
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            key: const ValueKey<String>('home_today_diary'),
            onTap: () => _openDiaryAction(context, diaryCount),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      diaryCount == 0
                          ? tr(context, '今天还没写日记')
                          : (LanguageStore.instance.isEnglish
                              ? '$diaryCount written today'
                              : '今天已写 $diaryCount 篇'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: diaryCount == 0
                            ? palette.brandBlueDark
                            : palette.textTertiary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 14,
                    color: palette.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayRow extends StatelessWidget {
  const _TodayRow({
    required this.palette,
    required this.label,
    required this.value,
  });

  final AppPalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            fontFeatures: const <FontFeature>[
              FontFeature.tabularFigures(),
            ],
          ),
        ),
      ],
    );
  }
}

/// 卡片的统一外壳：同圆角、同内边距、同标题行，只靠底色差分层级
class _CardShell extends StatelessWidget {
  const _CardShell({
    super.key,
    required this.palette,
    required this.child,
  });

  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: child,
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.palette,
    required this.title,
    required this.onTap,
  });

  final AppPalette palette;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 15,
              color: palette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckDot extends StatelessWidget {
  const _CheckDot({required this.palette, required this.checked});

  final AppPalette palette;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    // 勾的墨色跟着底色走：黑白方案深色里 brandBlueDark 是近白，
    // 固定白勾会变成白底白勾（用户实拍里那条「√ 看不清」就是这个）。
    final Color fill = checked ? palette.brandBlueDark : Colors.transparent;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(
          color: checked
              ? palette.brandBlueDark
              : palette.cardStroke.withValues(alpha: 0.9),
          width: 1.2,
        ),
      ),
      child: checked
          ? Icon(
              Icons.check_rounded,
              size: 12,
              color: AppPalette.inkOn(fill),
            )
          : null,
    );
  }
}

class _CardEmpty extends StatelessWidget {
  const _CardEmpty({required this.palette, required this.text});

  final AppPalette palette;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: palette.textTertiary),
      ),
    );
  }
}

Future<void> _composeTodo(BuildContext context) async {
  final MemoTodoDraft? draft = await showMemoTodoSheet(context);
  if (draft == null) return;
  final DateTime now = DateTime.now();
  await MemoStore.instance.upsert(
    MemoItem(
      id: MemoEngine.newId(),
      kind: MemoKind.todo,
      text: draft.text,
      createdAt: now,
      updatedAt: now,
      dueAt: draft.dueAt,
    ),
    touch: false,
  );
  unawaited(MemoReminder.sync(MemoStore.instance));
}

Future<void> _openModule(BuildContext context, String key) async {
  final AppModule? module = moduleByKey(key);
  if (module == null) return;
  await module.open(context);
}

/// 没有主壳回调时的退路：独立开一页今日复盘。
///
/// `TodayPage` 是给「记录」Tab 用的内容页，自己不带 Scaffold 和安全区；
/// 直接 push 出去标题会顶进状态栏、底色也会透出外层，所以这里补齐两层。
Future<void> _pushTodayPage(BuildContext context) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/today'),
      builder: (BuildContext routeContext) => Scaffold(
        backgroundColor: paletteOf(routeContext).surface,
        body: SafeArea(
          child: TodayPage(
            showHeader: true,
            bottomPadding: 16 + MediaQuery.paddingOf(routeContext).bottom,
          ),
        ),
      ),
    ),
  );
}

Future<void> _openDiaryAction(BuildContext context, int count) async {
  if (count == 0) {
    await MemoRouter.openDiary(context);
    return;
  }
  await MemoRouter.open(context);
}

int _todayDiaryCount() {
  final DateTime now = DateTime.now();
  final DateTime start = DateTime(now.year, now.month, now.day);
  int count = 0;
  for (final MemoItem item in MemoStore.instance.activeItems) {
    if (item.kind != MemoKind.diary) continue;
    if (item.createdAt.isBefore(start)) continue;
    count++;
  }
  return count;
}

String _dueShort(DateTime due) {
  final DateTime now = DateTime.now();
  final DateTime day = DateTime(due.year, due.month, due.day);
  final DateTime today = DateTime(now.year, now.month, now.day);
  final int diff = day.difference(today).inDays;
  final bool en = LanguageStore.instance.isEnglish;
  if (diff == 0) return en ? 'Today' : '今天';
  if (diff == 1) return en ? 'Tomorrow' : '明天';
  if (diff < 0) return en ? 'Overdue' : '逾期';
  return '${due.month}/${due.day}';
}

bool _isOverdue(DateTime? due) {
  if (due == null) return false;
  final DateTime now = DateTime.now();
  final DateTime day = DateTime(due.year, due.month, due.day);
  final DateTime today = DateTime(now.year, now.month, now.day);
  return day.isBefore(today);
}
