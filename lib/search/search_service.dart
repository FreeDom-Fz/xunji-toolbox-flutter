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
              '${tree.name}${path.isEmpty ? '' : ' / $path'} · ${node.isFolder ? '文件夹' : '笔记'}',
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
          ? (item.done ? '已完成' : '未完成')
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
          ? (e.type == EntryType.transfer ? '转账' : (cat?.name ?? '一笔账'))
          : e.note.trim();
      final String kind;
      switch (e.type) {
        case EntryType.expense:
          kind = '支出';
          break;
        case EntryType.income:
          kind = '收入';
          break;
        case EntryType.transfer:
          kind = '转账';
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
            if (cat != null) cat.name,
            if (e.tags.isNotEmpty) e.tags.join(' '),
            e.note,
          ].join(' '),
          meta:
              '${store.bookNameOf(e.bookId)} · $kind $sign${L.money(e.amountCents)} · '
              '${L.dayShort(e.time)} ${L.time(e.time)}',
          time: e.time,
          detail: <String>[
            '$kind $sign${L.money(e.amountCents)}',
            if (cat != null) '分类：${cat.name}',
            '账本：${store.bookNameOf(e.bookId)}',
            '时间：${L.dayLabel(e.time)} ${L.time(e.time)}',
            if (e.tags.isNotEmpty) '标签：${e.tags.join('、')}',
            if (e.note.trim().isNotEmpty) '备注：${e.note.trim()}',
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
          title: '$subject · ${s.minutes} 分钟',
          body: s.note,
          meta: '${L.dayLabel(s.startedAt)} ${L.time(s.startedAt)}',
          time: s.startedAt,
          detail: <String>[
            '科目：$subject',
            '时长：${s.minutes} 分钟',
            '开始：${L.dayLabel(s.startedAt)} ${L.time(s.startedAt)}',
            if (s.note.trim().isNotEmpty) '备注：${s.note.trim()}',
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
            '日期：${L.dayLabel(s.day)}',
            '工时：${WorkEngine.spanText(s)}',
            '正常工时：${WorkEngine.durationText(s.normalMinutes)}',
            '加班工时：${WorkEngine.durationText(s.overtimeMinutes)}',
            '正常时薪：${L.money(s.normalHourlyCents)}',
            '加班时薪：${L.money(s.overtimeHourlyCents)}',
            '工资：${L.money(pay)}',
            if (s.note.trim().isNotEmpty) '备注：${s.note.trim()}',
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
          title: '体重 ${_kg(w.tenthKg)}',
          body: w.note,
          meta: '${L.dayShort(w.day)} · 称重',
          time: w.day,
          detail: <String>[
            '体重：${_kg(w.tenthKg)}',
            '日期：${L.dayLabel(w.day)}',
            if (w.note.trim().isNotEmpty) '备注：${w.note.trim()}',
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
            if (t.minutes > 0) '用时：${t.minutes} 分钟',
            if (t.weightTenthKg > 0)
              '单组重量：${_kg(t.weightTenthKg)} · 总容量 ${_kg(t.volumeTenthKg)}',
            if (t.note.trim().isNotEmpty) '备注：${t.note.trim()}',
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
          meta: '连续 ${stats.current} 天 · 累计 ${stats.total} 天',
          time: last,
          detail: <String>[
            '当前连续：${stats.current} 天',
            '最长连续：${stats.longest} 天',
            '累计打卡：${stats.total} 天',
            if (last != null) '最近一次：${L.dayLabel(last)}',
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
          ? '今天'
          : '${CountdownEngine.dateTextOf(target)}（${CountdownEngine.weekdayLabel(target)}）';
      out.add(
        SearchDoc(
          module: SearchModule.countdown,
          title: e.title,
          body: <String>[e.note, if (e.archived) '已归档'].join(' '),
          meta:
              '$dayText${e.hasTime ? ' ${CountdownEngine.timeText(target)}' : ''}',
          time: target,
          detail: <String>[
            if (e.mode == CountdownMode.countdown)
              '目标：$dayText'
            else
              '起始：$dayText',
            if (e.hasTime) '时刻：${CountdownEngine.timeText(target)}',
            if (e.repeating) '重复：每年',
            if (e.archived) '状态：已归档',
            if (e.note.trim().isNotEmpty) '备注：${e.note.trim()}',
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
          ? '未命名错题'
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
            if (item.subject.trim().isNotEmpty) item.subject.trim(),
            if (item.chapter.trim().isNotEmpty) item.chapter.trim(),
            item.cause.label,
            status,
          ].join(' · '),
          time: item.createdAt,
          detail: <String>[
            if (item.subject.trim().isNotEmpty ||
                item.chapter.trim().isNotEmpty)
              '归类：${<String>[item.subject.trim(), item.chapter.trim()].where((String e) => e.isNotEmpty).join(' · ')}',
            '错因：${item.cause.label}',
            '状态：$status',
            if (item.tags.isNotEmpty) '标签：${item.tags.join('、')}',
            if (item.question.trim().isNotEmpty) '题干：${item.question.trim()}',
            if (item.answerText.trim().isNotEmpty)
              '答案：${item.answerText.trim()}',
            if (item.note.trim().isNotEmpty) '复盘：${item.note.trim()}',
            '录入：${L.dayLabel(item.createdAt)} ${L.time(item.createdAt)}',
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
            '专注',
            if (s.note.trim().isNotEmpty) s.note.trim(),
          ].join(' · '),
          time: s.startedAt,
          amountText: '${s.minutes} 分钟',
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
          ? '收入'
          : (e.type == EntryType.expense ? '支出' : '转账');
      final String sign = e.type == EntryType.income
          ? '+'
          : (e.type == EntryType.expense ? '-' : '');
      entries.add(
        TodayEntry(
          module: SearchModule.ledger,
          text: e.note.trim().isEmpty ? (cat?.name ?? kind) : e.note.trim(),
          meta: <String>[
            kind,
            if (cat != null && e.note.trim().isNotEmpty) cat.name,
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
            '称重',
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
      entries.add(
        TodayEntry(
          module: SearchModule.checkin,
          text: habit.name,
          meta:
              '打卡 · ${checkedDays == 1 ? '当天' : '$checkedDays 天'} · 连续 ${CheckInEngine.stats(habit, lastChecked!).current} 天',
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
                meta: '待办 · 已完成',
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
                meta: '待办 · 到期未完成',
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
                meta: '待办 · 待处理',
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
          text: item.title.trim().isEmpty ? '未命名错题' : item.title.trim(),
          meta: <String>[
            '错题 · 录入',
            if (item.subject.trim().isNotEmpty) item.subject.trim(),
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
      entries.add(
        TodayEntry(
          module: SearchModule.mistake,
          text: item == null || item.title.trim().isEmpty
              ? '已删除的题'
              : item.title.trim(),
          meta: '错题 · 重做 · ${log.known ? '会了' : '还错'}',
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
          meta: e.mode == CountdownMode.countdown ? '倒计时 · 到点' : '纪念日',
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
              meta: '笔记 · ${tree.name}${path.isEmpty ? '' : ' / $path'}',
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

  static String _setsText(WorkoutRecord t) {
    final String sets = '${t.sets} 组 × ${t.reps} 次';
    if (t.weightTenthKg <= 0) return '$sets（自重）';
    return '$sets · ${_kg(t.weightTenthKg)}';
  }
}
