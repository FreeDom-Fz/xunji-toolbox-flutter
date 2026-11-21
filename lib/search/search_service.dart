import 'package:flutter/material.dart';

import '../checkin/data/checkin_store.dart';
import '../checkin/engine/checkin_engine.dart';
import '../checkin/models/checkin_models.dart';
import '../countdown/data/countdown_store.dart';
import '../countdown/engine/countdown_engine.dart';
import '../countdown/models/countdown_models.dart';
import '../data/note_doc.dart';
import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../fit/data/fit_store.dart';
import '../fit/models/fit_models.dart';
import '../focus/data/focus_store.dart';
import '../focus/models/focus_models.dart';
import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../ledger/data/ledger_store.dart';
import '../ledger/models/ledger_models.dart';
import '../memo/data/memo_store.dart';
import '../memo/models/memo_models.dart';
import '../mistake/data/mistake_store.dart';
import '../mistake/engine/mistake_engine.dart';
import '../mistake/models/mistake_models.dart';
import '../work/data/work_store.dart';
import '../work/engine/work_engine.dart';
import '../work/models/work_models.dart';
import 'search_models.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 把各模块的数据读成一份「可搜 + 可复盘」的只读视图
///
/// 这里不写任何模块的存储，也不改它们的模型：
/// - 搜索侧每次进页面重建索引（数据量在几千条量级，重建比维护增量索引省事）；
/// - 今日侧只按当天过滤，口径直接沿用各模块自己的字段（分钟、分、组）。
class SearchService {
  SearchService._();

  /// 先保证各 store 都已加载，再收集索引
  static Future<List<SearchDoc>> collect() async {
    await ensureLoaded();
    final List<SearchDoc> docs = <SearchDoc>[];

    _collectCognition(docs);
    _collectMemo(docs);
    _collectLedger(docs);
    _collectFocus(docs);
    _collectWork(docs);
    _collectFit(docs);
    _collectCheckin(docs);
    _collectCountdown(docs);
    _collectMistake(docs);

    return docs;
  }

  /// 只读页面的统一加载入口：树、便签、账本、专注、工时、健身、打卡、
  /// 倒计时、错题。重复调用是安全的，内部只补没加载过的。
  static Future<void> ensureLoaded() async {
    // init 只在真没加载过时调：它内部不清空列表，重复调用会把同一棵树叠两遍
    if (TreeRepository.instance.trees.isEmpty) {
      await TreeRepository.instance.init();
    }
    if (!MemoStore.instance.loaded) await MemoStore.instance.load();
    if (!LedgerStore.instance.loaded) await LedgerStore.instance.load();
    if (!FocusStore.instance.loaded) await FocusStore.instance.load();
    if (!WorkStore.instance.loaded) await WorkStore.instance.load();
    if (!FitStore.instance.loaded) await FitStore.instance.load();
    if (!CheckInStore.instance.loaded) await CheckInStore.instance.load();
    if (!CountdownStore.instance.loaded) await CountdownStore.instance.load();
    if (!MistakeStore.instance.loaded) await MistakeStore.instance.load();
  }

  /// 关键词检索：空格分词，全部命中才算；标题命中排在正文命中之前，同档按时间新→旧
  static List<SearchDoc> search(List<SearchDoc> docs, String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return const <SearchDoc>[];
    final List<String> tokens = q.split(RegExp(r'\s+'));

    final List<SearchDoc> titleHits = <SearchDoc>[];
    final List<SearchDoc> bodyHits = <SearchDoc>[];

    for (final SearchDoc doc in docs) {
      final String title = doc.title.toLowerCase();
      final String hay =
          '$title ${doc.body.toLowerCase()} ${doc.meta.toLowerCase()} '
          '${doc.module.label.toLowerCase()}';
      bool all = true;
      for (final String token in tokens) {
        if (!hay.contains(token)) {
          all = false;
          break;
        }
      }
      if (!all) continue;
      bool inTitle = true;
      for (final String token in tokens) {
        if (!title.contains(token)) {
          inTitle = false;
          break;
        }
      }
      (inTitle ? titleHits : bodyHits).add(doc);
    }

    int byTime(SearchDoc a, SearchDoc b) {
      final DateTime? ta = a.time;
      final DateTime? tb = b.time;
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    }

    titleHits.sort(byTime);
    bodyHits.sort(byTime);
    return <SearchDoc>[...titleHits, ...bodyHits];
  }

  // ---------- 索引收集 ----------

  static void _collectCognition(List<SearchDoc> out) {
    for (final TreeItem tree in TreeRepository.instance.trees) {
      _walkTree(tree, tree.nodes, '', out);
    }
  }

  static void _walkTree(
    TreeItem tree,
    List<TreeNode> nodes,
    String path,
    List<SearchDoc> out,
  ) {
    for (final TreeNode node in nodes) {
      final String title = node.title.trim().isEmpty
          ? TreeNode.untitled
          : node.title.trim();
      final String plain = node.isFolder
          ? ''
          : NoteDoc.fromContent(node.content).toPlainText().trim();
      out.add(
        SearchDoc(
          module: SearchModule.cognition,
          title: title,
          body: plain,
          meta:
              '${_treeName(tree)}${path.isEmpty ? '' : ' / $path'} · ${node.isFolder ? _s('文件夹', 'Folder') : _s('笔记', 'Note')}',
          time: DateTime.fromMillisecondsSinceEpoch(node.updatedAt),
          detail: plain,
          entryId: node.id,
          parentId: tree.id,
          entryKind: node.isFolder ? 'folder' : 'note',
        ),
      );
      if (node.children.isNotEmpty) {
        _walkTree(
          tree,
          node.children,
          path.isEmpty ? title : '$path / $title',
          out,
        );
      }
    }
  }

  static void _collectMemo(List<SearchDoc> out) {
    for (final MemoItem item in MemoStore.instance.activeItems) {
      final String title = item.displayTitle;
      final String rest = item.remainder;
      // 日记正文可能是富文本块 JSON，索引与详情一律用纯文本形态，
      // 否则搜索里会跳出一串 `#xunji:doc:2:`。
      final String plain = item.body;
      final String status = item.kind == MemoKind.todo
          ? (item.done ? _s('已完成', 'Done') : _s('未完成', 'Open'))
          : '';
      out.add(
        SearchDoc(
          module: SearchModule.memo,
          title: title,
          body: plain,
          meta: <String>[
            item.kind.label,
            if (status.isNotEmpty) status,
            L.dayShort(item.createdAt),
          ].join(' · '),
          time: item.createdAt,
          detail: item.kind == MemoKind.diary && item.title.trim().isNotEmpty
              ? plain
              : (rest.isEmpty ? plain : '$title\n$rest'),
          entryId: item.id,
          entryKind: item.kind.name,
        ),
      );
    }
  }

  static void _collectLedger(List<SearchDoc> out) {
    final LedgerStore store = LedgerStore.instance;
    for (final LedgerEntry e in store.allEntries) {
      final LedgerCategory? cat = store.categoryById(e.categoryId);
      final String title = e.note.trim().isEmpty
          ? (e.type == EntryType.transfer
              ? _s('转账', 'Transfer')
              : (cat == null ? _s('一笔账', 'Entry') : trText(cat.name)))
          : e.note.trim();
      final String kind;
      switch (e.type) {
        case EntryType.expense:
          kind = _s('支出', 'Expense');
          break;
        case EntryType.income:
          kind = _s('收入', 'Income');
          break;
        case EntryType.transfer:
          kind = _s('转账', 'Transfer');
          break;
      }
      final String sign = e.type == EntryType.income
          ? '+'
          : (e.type == EntryType.expense ? '-' : '');
      out.add(
        SearchDoc(
          module: SearchModule.ledger,
          title: title,
          body: <String>[
            if (cat != null) trText(cat.name),
            if (e.tags.isNotEmpty) e.tags.join(' '),
            e.note,
          ].join(' '),
          meta:
              '${store.bookNameOf(e.bookId)} · $kind $sign${L.money(e.amountCents)} · '
              '${L.dayShort(e.time)} ${L.time(e.time)}',
          time: e.time,
          detail: <String>[
            '$kind $sign${L.money(e.amountCents)}',
            if (cat != null) '${_s('分类', 'Category')}：${trText(cat.name)}',
            '${_s('账本', 'Book')}：${store.bookNameOf(e.bookId)}',
            '${_s('时间', 'Time')}：${L.dayLabel(e.time)} ${L.time(e.time)}',
            if (e.tags.isNotEmpty)
              '${_s('标签', 'Tags')}：${e.tags.join(_s('、', ', '))}',
            if (e.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${e.note.trim()}',
          ].join('\n'),
          entryId: e.id,
          parentId: e.bookId,
          entryKind: e.type.name,
        ),
      );
    }
  }

  static void _collectFocus(List<SearchDoc> out) {
    for (final FocusSession s in FocusStore.instance.sessions) {
      final String subject = focusSubjectLabel(s.subject);
      out.add(
        SearchDoc(
          module: SearchModule.focus,
          title: '$subject · ${_s('${s.minutes} 分钟', '${s.minutes} min')}',
          body: s.note,
          meta: '${L.dayLabel(s.startedAt)} ${L.time(s.startedAt)}',
          time: s.startedAt,
          detail: <String>[
            '${_s('科目', 'Subject')}：$subject',
            '${_s('时长', 'Duration')}：${_s('${s.minutes} 分钟', '${s.minutes} min')}',
            '${_s('开始', 'Started')}：${L.dayLabel(s.startedAt)} ${L.time(s.startedAt)}',
            if (s.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${s.note.trim()}',
          ].join('\n'),
          entryId: s.id,
        ),
      );
    }
  }

  static void _collectWork(List<SearchDoc> out) {
    final WorkStore store = WorkStore.instance;
    for (final WorkShift s in store.shifts) {
      final int minutes = WorkEngine.minutesOf(s);
      final int pay = WorkEngine.payCents(s);
      final String title = s.note.trim().isEmpty
          ? '${s.kindLabel} · ${WorkEngine.durationText(minutes)}'
          : s.note.trim();
      out.add(
        SearchDoc(
          module: SearchModule.work,
          title: title,
          body: s.note,
          meta:
              '${L.dayShort(s.day)} ${WorkEngine.spanText(s)} · ${L.money(pay)}',
          time: s.day.add(Duration(minutes: s.startMinute ?? 0)),
          detail: <String>[
            '${_s('日期', 'Date')}：${L.dayLabel(s.day)}',
            '${_s('工时', 'Shift')}：${WorkEngine.spanText(s)}',
            '${_s('正常工时', 'Normal hours')}：${WorkEngine.durationText(s.normalMinutes)}',
            '${_s('加班工时', 'Overtime')}：${WorkEngine.durationText(s.overtimeMinutes)}',
            '${_s('正常时薪', 'Normal rate')}：${L.money(s.normalHourlyCents)}',
            '${_s('加班时薪', 'Overtime rate')}：${L.money(s.overtimeHourlyCents)}',
            '${_s('工资', 'Pay')}：${L.money(pay)}',
            if (s.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${s.note.trim()}',
          ].join('\n'),
          entryId: s.id,
          entryKind: s.kindName,
        ),
      );
    }
  }

  static void _collectFit(List<SearchDoc> out) {
    for (final WeightRecord w in FitStore.instance.weights) {
      out.add(
        SearchDoc(
          module: SearchModule.fit,
          title: _s('体重 ${_kg(w.tenthKg)}', 'Weight ${_kg(w.tenthKg)}'),
          body: w.note,
          meta: '${L.dayShort(w.day)} · ${_s('称重', 'Weigh-in')}',
          time: w.day,
          detail: <String>[
            '${_s('体重', 'Weight')}：${_kg(w.tenthKg)}',
            '${_s('日期', 'Date')}：${L.dayLabel(w.day)}',
            if (w.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${w.note.trim()}',
          ].join('\n'),
          entryId: w.id,
          entryKind: 'weight',
        ),
      );
    }
    for (final WorkoutRecord t in FitStore.instance.workouts) {
      out.add(
        SearchDoc(
          module: SearchModule.fit,
          title: t.name,
          body: t.note,
          meta: '${L.dayShort(t.day)} · ${_setsText(t)}',
          time: t.day,
          detail: <String>[
            t.name,
            _setsText(t),
            if (t.minutes > 0)
              '${_s('用时', 'Duration')}：${_s('${t.minutes} 分钟', '${t.minutes} min')}',
            if (t.weightTenthKg > 0)
              '${_s('单组重量', 'Weight per set')}：${_kg(t.weightTenthKg)} · ${_s('总容量', 'Total volume')} ${_kg(t.volumeTenthKg)}',
            if (t.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${t.note.trim()}',
          ].join('\n'),
          entryId: t.id,
          entryKind: 'workout',
        ),
      );
    }
  }

  static void _collectCheckin(List<SearchDoc> out) {
    final DateTime now = DateTime.now();
    for (final CheckInHabit habit in CheckInStore.instance.habits) {
      final CheckInStats stats = CheckInEngine.stats(habit, now);
      final DateTime? last = habit.lastChecked;
      out.add(
        SearchDoc(
          module: SearchModule.checkin,
          title: habit.name,
          meta: _s('连续 ${stats.current} 天 · 累计 ${stats.total} 天',
              'Streak ${stats.current} days · ${stats.total} days total'),
          time: last,
          detail: <String>[
            _s('当前连续：${stats.current} 天', 'Current streak: ${stats.current} days'),
            _s('最长连续：${stats.longest} 天', 'Longest streak: ${stats.longest} days'),
            _s('累计打卡：${stats.total} 天', 'Days checked: ${stats.total}'),
            if (last != null) _s('最近一次：${L.dayLabel(last)}', 'Last: ${L.dayLabel(last)}'),
          ].join('\n'),
          entryId: habit.id,
          entryKind: 'habit',
        ),
      );
    }
  }

  static void _collectCountdown(List<SearchDoc> out) {
    final CountdownStore store = CountdownStore.instance;
    for (final CountdownEvent e in store.allEvents) {
      final DateTime target = e.target;
      final String dayText = CountdownEngine.sameDay(target, DateTime.now())
          ? _s('今天', 'Today')
          : _en
              ? '${CountdownEngine.dateTextOf(target)} (${CountdownEngine.weekdayLabel(target)})'
              : '${CountdownEngine.dateTextOf(target)}（${CountdownEngine.weekdayLabel(target)}）';
      out.add(
        SearchDoc(
          module: SearchModule.countdown,
          title: e.title,
          body: <String>[e.note, if (e.archived) _s('已归档', 'Archived')].join(' '),
          meta:
              '$dayText${e.hasTime ? ' ${CountdownEngine.timeText(target)}' : ''}',
          time: target,
          detail: <String>[
            if (e.mode == CountdownMode.countdown)
              _s('目标：$dayText', 'Target: $dayText')
            else
              _s('起始：$dayText', 'Start: $dayText'),
            if (e.hasTime) _s('时刻：${CountdownEngine.timeText(target)}', 'Time: ${CountdownEngine.timeText(target)}'),
            if (e.repeating) _s('重复：每年', 'Repeats: every year'),
            if (e.archived) _s('状态：已归档', 'Status: archived'),
            if (e.note.trim().isNotEmpty)
              '${_s('备注', 'Note')}：${e.note.trim()}',
          ].join('\n'),
          entryId: e.id,
          entryKind: e.archived ? 'archived' : 'event',
        ),
      );
    }
  }

  static void _collectMistake(List<SearchDoc> out) {
    final DateTime now = DateTime.now();
    for (final MistakeItem item in MistakeStore.instance.allItems) {
      final String status = MistakeEngine.statusText(item, now);
      final String title = item.title.trim().isEmpty
          ? _s('未命名错题', 'Untitled mistake')
          : item.title.trim();
      out.add(
        SearchDoc(
          module: SearchModule.mistake,
          title: title,
          body: <String>[
            item.question,
            item.answerText,
            item.note,
            item.tags.join(' '),
            item.cause.label,
          ].join(' '),
          meta: <String>[
            if (item.subject.trim().isNotEmpty)
              MistakeEngine.subjectLabel(item.subject.trim()),
            if (item.chapter.trim().isNotEmpty) item.chapter.trim(),
            item.cause.label,
            status,
          ].join(' · '),
          time: item.createdAt,
          detail: <String>[
            if (item.subject.trim().isNotEmpty ||
                item.chapter.trim().isNotEmpty)
              '${_s('归类', 'Filed under')}：${<String>[MistakeEngine.subjectLabel(item.subject.trim()), item.chapter.trim()].where((String e) => e.isNotEmpty).join(' · ')}',
            '${_s('错因', 'Cause')}：${item.cause.label}',
            '${_s('状态', 'Status')}：$status',
            if (item.tags.isNotEmpty)
              '${_s('标签', 'Tags')}：${item.tags.join(_s('、', ', '))}',
            if (item.question.trim().isNotEmpty)
              '${_s('题干', 'Question')}：${item.question.trim()}',
            if (item.answerText.trim().isNotEmpty)
              '${_s('答案', 'Answer')}：${item.answerText.trim()}',
            if (item.note.trim().isNotEmpty)
              '${_s('复盘', 'Review')}：${item.note.trim()}',
            '${_s('录入', 'Added')}：${L.dayLabel(item.createdAt)} ${L.time(item.createdAt)}',
          ].join('\n'),
          entryId: item.id,
          entryKind: item.stage.name,
        ),
      );
    }
  }

  // ---------- 今日复盘 ----------

  /// 首页「最近记录」的口径：只收「写下来的东西」——随手记、日记、认知树笔记。
  ///
  /// 待办、账目、打卡、错题、专注都是行为记录，归记录页；首页这一块是
  /// 「我最近写了什么」，混进打卡和金额就变成第二份记录页了。
  ///
  /// 先按当天取，取不满再往前一天找，最多回溯 [lookbackDays] 天。只认当天的话，
  /// 某天什么都没写这一块就整片空着，而它叫「最近记录」，本来就该跨天。
  /// 天数上限兜住性能：绝大多数时候一天就够，只有持续不写才会一直往前扫。
  static List<TodayEntry> recentEntries({
    DateTime? day,
    int take = 7,
    int lookbackDays = 14,
  }) {
    const Set<String> keep = <String>{'quick', 'diary', 'note'};
    final DateTime base = day ?? DateTime.now();
    final DateTime first = DateTime(base.year, base.month, base.day);
    final List<TodayEntry> out = <TodayEntry>[];
    for (int i = 0; i < lookbackDays && out.length < take; i++) {
      final List<TodayEntry> picked = <TodayEntry>[
        for (final TodayEntry e in today(
          day: first.subtract(Duration(days: i)),
        ).entries)
          if (keep.contains(e.tag)) e,
      ];
      out.addAll(picked.reversed);
    }
    return out.length > take ? out.sublist(0, take) : out;
  }

  /// 区间汇总 + 时间线。[day] 是区间起点，[end] 是右开的结束日期；
  /// 不传 [end] 就是单日。周/月复盘传 7 天或整月的区间，口径和单日完全一致。
  static TodaySnapshot today({DateTime? day, DateTime? end}) {
    final DateTime now = day ?? DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day);
    final DateTime finish = end == null
        ? start.add(const Duration(days: 1))
        : DateTime(end.year, end.month, end.day);
    bool inDay(DateTime t) => !t.isBefore(start) && t.isBefore(finish);

    final List<TodayEntry> entries = <TodayEntry>[];

    // 专注
    int focusMinutes = 0;
    for (final FocusSession s in FocusStore.instance.sessions) {
      if (!inDay(s.startedAt)) continue;
      focusMinutes += s.minutes;
      entries.add(
        TodayEntry(
          module: SearchModule.focus,
          text: focusSubjectLabel(s.subject),
          meta: <String>[
            _s('专注', 'Focus'),
            if (s.note.trim().isNotEmpty) s.note.trim(),
          ].join(' · '),
          time: s.startedAt,
          amountText: _s('${s.minutes} 分钟', '${s.minutes} min'),
          icon: Icons.timer_rounded,
        ),
      );
    }

    // 记账（全部账本：日回放和年视图都按同一口径汇总）
    final LedgerStore ledger = LedgerStore.instance;
    int expenseCents = 0;
    int incomeCents = 0;
    for (final LedgerEntry e in ledger.allEntries) {
      if (!inDay(e.time)) continue;
      if (e.type == EntryType.expense) expenseCents += e.amountCents;
      if (e.type == EntryType.income) incomeCents += e.amountCents;
      final LedgerCategory? cat = ledger.categoryById(e.categoryId);
      final String kind = e.type == EntryType.income
          ? _s('收入', 'Income')
          : (e.type == EntryType.expense
              ? _s('支出', 'Expense')
              : _s('转账', 'Transfer'));
      final String sign = e.type == EntryType.income
          ? '+'
          : (e.type == EntryType.expense ? '-' : '');
      entries.add(
        TodayEntry(
          module: SearchModule.ledger,
          text: e.note.trim().isEmpty
              ? (cat == null ? kind : trText(cat.name))
              : e.note.trim(),
          meta: <String>[
            kind,
            if (cat != null && e.note.trim().isNotEmpty) trText(cat.name),
            if (ledger.books.length > 1) ledger.bookNameOf(e.bookId),
          ].join(' · '),
          time: e.time,
          amountText: '$sign${L.money(e.amountCents)}',
          good: e.type == EntryType.income,
          icon: e.type == EntryType.income
              ? Icons.payments_rounded
              : (e.type == EntryType.expense
                    ? Icons.receipt_long_rounded
                    : Icons.swap_horiz_rounded),
          entryId: e.id,
        ),
      );
    }

    // 工时：只在汇总里算时长与工资，不进时间线（用户要求时间线不显示工时）
    int workMinutes = 0;
    int workPay = 0;
    for (final WorkShift s in WorkStore.instance.shifts) {
      if (!inDay(s.day)) continue;
      workMinutes += WorkEngine.minutesOf(s);
      workPay += WorkEngine.payCents(s);
    }

    // 体重与训练
    int workoutSets = 0;
    String weightText = '';
    for (final WeightRecord w in FitStore.instance.weights) {
      if (!inDay(w.day)) continue;
      weightText = _kg(w.tenthKg);
      entries.add(
        TodayEntry(
          module: SearchModule.fit,
          text: _kg(w.tenthKg),
          meta: <String>[
            _s('称重', 'Weigh-in'),
            if (w.note.trim().isNotEmpty) w.note.trim(),
          ].join(' · '),
          time: w.day,
          icon: Icons.monitor_weight_rounded,
          allDay: true,
          entryId: w.id,
          entryKind: 'weight',
        ),
      );
    }
    for (final WorkoutRecord t in FitStore.instance.workouts) {
      if (!inDay(t.day)) continue;
      workoutSets += t.sets;
      entries.add(
        TodayEntry(
          module: SearchModule.fit,
          text: t.name,
          meta: _setsText(t),
          time: t.day,
          icon: Icons.fitness_center_rounded,
          allDay: true,
          entryId: t.id,
          entryKind: 'workout',
        ),
      );
    }

    // 打卡：区间内打过哪几项；一天打一次，按最后一次打卡日落时间线
    for (final CheckInHabit habit in CheckInStore.instance.habits) {
      int checkedDays = 0;
      DateTime? lastChecked;
      for (
        DateTime d = start;
        d.isBefore(finish);
        d = d.add(const Duration(days: 1))
      ) {
        if (!habit.checkedOn(d)) continue;
        checkedDays++;
        lastChecked = d;
      }
      if (checkedDays == 0) continue;
      final String daysPart = checkedDays == 1
          ? _s('当天', 'today')
          : _s('$checkedDays 天', '$checkedDays days');
      final int streak = CheckInEngine.stats(habit, lastChecked!).current;
      entries.add(
        TodayEntry(
          module: SearchModule.checkin,
          text: habit.name,
          meta: _s('打卡 · $daysPart · 连续 $streak 天',
              'Check-in · $daysPart · $streak-day streak'),
          time: lastChecked,
          good: true,
          icon: Icons.verified_rounded,
          allDay: true,
          entryId: habit.id,
        ),
      );
    }

    // 便签：今天写的 / 今天完成或到期的待办
    int todoDone = 0;
    int todoOpen = 0;
    for (final MemoItem item in MemoStore.instance.activeItems) {
      if (item.kind == MemoKind.todo) {
        if (item.done) {
          if (item.doneAt != null && inDay(item.doneAt!)) {
            todoDone++;
            entries.add(
              TodayEntry(
                module: SearchModule.memo,
                text: item.text.trim(),
                meta: _s('待办 · 已完成', 'To-do · Done'),
                time: item.doneAt,
                good: true,
                icon: Icons.checklist_rounded,
                tag: 'todo',
                entryId: item.id,
              ),
            );
          }
        } else {
          // 「待处理」就是还没勾掉的待办，不要求它填了截止日期：
          // 以前只统计「已到期」的未完成项，没填日期的待办一直被漏成 0 项。
          todoOpen++;
          if (item.dueAt != null && item.dueAt!.isBefore(finish)) {
            entries.add(
              TodayEntry(
                module: SearchModule.memo,
                text: item.text.trim(),
                meta: _s('待办 · 到期未完成', 'To-do · Overdue'),
                time: item.dueAt,
                icon: Icons.pending_actions_rounded,
                tag: 'todo',
                entryId: item.id,
              ),
            );
          } else if (item.dueAt == null && inDay(item.createdAt)) {
            // 没有截止日期的待办只在它被记下的那天进时间线，不天天冒头。
            entries.add(
              TodayEntry(
                module: SearchModule.memo,
                text: item.text.trim(),
                meta: _s('待办 · 待处理', 'To-do · Open'),
                time: item.createdAt,
                icon: Icons.pending_actions_rounded,
                allDay: true,
                tag: 'todo',
                entryId: item.id,
              ),
            );
          }
        }
      }
      if (inDay(item.createdAt) && item.kind != MemoKind.todo) {
        entries.add(
          TodayEntry(
            module: SearchModule.memo,
            text: item.displayTitle,
            meta: item.kind.label,
            time: item.createdAt,
            icon: item.kind == MemoKind.diary
                ? Icons.auto_stories_rounded
                : Icons.sticky_note_2_rounded,
            tag: item.kind.name,
            entryId: item.id,
            entryKind: item.kind.name,
          ),
        );
      }
    }

    // 认知树：区间内最后修改过的笔记。起点模块不能漏在日回放里。
    for (final TreeItem tree in TreeRepository.instance.trees) {
      _walkCognitionEntries(tree, tree.nodes, '', start, finish, entries);
    }

    // 错题本：今天录的、今天重做的；到期数按此刻算
    int mistakeAdded = 0;
    int mistakeReviewed = 0;
    int mistakeKnown = 0;
    final MistakeStore mistakes = MistakeStore.instance;
    for (final MistakeItem item in mistakes.allItems) {
      if (!inDay(item.createdAt)) continue;
      mistakeAdded++;
      entries.add(
        TodayEntry(
          module: SearchModule.mistake,
          text: item.title.trim().isEmpty
              ? _s('未命名错题', 'Untitled mistake')
              : item.title.trim(),
          meta: <String>[
            _s('错题 · 录入', 'Mistake · Added'),
            if (item.subject.trim().isNotEmpty)
              MistakeEngine.subjectLabel(item.subject.trim()),
            item.cause.shortLabel,
          ].join(' · '),
          time: item.createdAt,
          icon: Icons.assignment_late_rounded,
          entryId: item.id,
        ),
      );
    }
    for (final ReviewLog log in mistakes.logs) {
      if (!inDay(log.at)) continue;
      mistakeReviewed++;
      if (log.known) mistakeKnown++;
      final MistakeItem? item = mistakes.itemById(log.itemId);
      final String verdict =
          log.known ? _s('会了', 'right again') : _s('还错', 'still wrong');
      entries.add(
        TodayEntry(
          module: SearchModule.mistake,
          text: item == null || item.title.trim().isEmpty
              ? _s('已删除的题', 'Deleted item')
              : item.title.trim(),
          meta: _s('错题 · 重做 · $verdict', 'Mistake · Redone · $verdict'),
          time: log.at,
          good: log.known,
          icon: Icons.replay_rounded,
          entryId: log.itemId,
        ),
      );
    }
    final DateTime asOf = finish.isBefore(DateTime.now())
        ? finish
        : DateTime.now();
    final int mistakeDue = mistakes.due(now: asOf).length;

    // 倒计时：区间内正好是目标日 / 纪念日
    for (final CountdownEvent e in CountdownStore.instance.allEvents) {
      if (e.archived) continue;
      if (e.target.isBefore(start) || !e.target.isBefore(finish)) continue;
      entries.add(
        TodayEntry(
          module: SearchModule.countdown,
          text: e.title,
          meta: e.mode == CountdownMode.countdown
              ? _s('倒计时 · 到点', 'Countdown · Due')
              : _s('纪念日', 'Anniversary'),
          time: DateTime(
            e.target.year,
            e.target.month,
            e.target.day,
            e.hasTime ? e.remindHour : 0,
          ),
          icon: Icons.event_rounded,
          entryId: e.id,
        ),
      );
    }

    entries.sort(compareTimelineEntries);

    return TodaySnapshot(
      day: start,
      focusMinutes: focusMinutes,
      expenseCents: expenseCents,
      incomeCents: incomeCents,
      workMinutes: workMinutes,
      workPayCents: workPay,
      workoutSets: workoutSets,
      weightText: weightText,
      todoDone: todoDone,
      todoOpen: todoOpen,
      mistakeAdded: mistakeAdded,
      mistakeDue: mistakeDue,
      mistakeReviewed: mistakeReviewed,
      mistakeKnown: mistakeKnown,
      entries: entries,
    );
  }

  static void _walkCognitionEntries(
    TreeItem tree,
    List<TreeNode> nodes,
    String path,
    DateTime start,
    DateTime end,
    List<TodayEntry> out,
  ) {
    for (final TreeNode node in nodes) {
      if (!node.isFolder) {
        final DateTime at = DateTime.fromMillisecondsSinceEpoch(node.updatedAt);
        if (!at.isBefore(start) && at.isBefore(end)) {
          final String title = node.title.trim().isEmpty
              ? TreeNode.untitled
              : node.title.trim();
          out.add(
            TodayEntry(
              module: SearchModule.cognition,
              text: title,
              meta: _s('笔记 · ${_treeName(tree)}${path.isEmpty ? '' : ' / $path'}',
                  'Note · ${_treeName(tree)}${path.isEmpty ? '' : ' / $path'}'),
              time: at,
              tag: 'note',
              entryId: node.id,
              parentId: tree.id,
              entryKind: 'file',
            ),
          );
        }
      }
      if (node.children.isNotEmpty) {
        final String title = node.title.trim().isEmpty
            ? TreeNode.untitled
            : node.title.trim();
        _walkCognitionEntries(
          tree,
          node.children,
          path.isEmpty ? title : '$path / $title',
          start,
          end,
          out,
        );
      }
    }
  }

  static String _kg(int tenthKg) => '${(tenthKg / 10).toStringAsFixed(1)} kg';

  /// 内置树名落盘是中文，英文界面按显示名映射，和认知树页面保持一致。
  static String _treeName(TreeItem tree) =>
      _en && tree.builtin && tree.name == '认知树' ? 'Cognition tree' : tree.name;

  static String _setsText(WorkoutRecord t) {
    final String sets = _s('${t.sets} 组 × ${t.reps} 次',
        '${t.sets} sets × ${t.reps} reps');
    if (t.weightTenthKg <= 0) return _s('$sets（自重）', '$sets (bodyweight)');
    return '$sets · ${_kg(t.weightTenthKg)}';
  }
}
