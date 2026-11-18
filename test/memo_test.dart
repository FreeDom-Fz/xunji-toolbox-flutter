import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/memo/data/memo_crypto.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/engine/memo_engine.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/memo/pages/memo_page.dart';
import 'package:studyapp/memo/pages/memo_quick_page.dart';
import 'package:studyapp/memo/pages/memo_trash_page.dart';
import 'package:studyapp/memo/services/memo_native.dart';
import 'package:studyapp/memo/services/memo_reminder.dart';

MemoItem _item({
  String id = 'a',
  MemoKind kind = MemoKind.quick,
  String text = '随手记一条',
  String title = '',
  DateTime? createdAt,
  DateTime? updatedAt,
  bool done = false,
  DateTime? doneAt,
  DateTime? dueAt,
  int sortIndex = 0,
  DateTime? deletedAt,
}) {
  final DateTime now = createdAt ?? DateTime.now();
  return MemoItem(
    id: id,
    kind: kind,
    text: text,
    title: title,
    createdAt: now,
    updatedAt: updatedAt ?? now,
    done: done,
    doneAt: doneAt,
    dueAt: dueAt,
    sortIndex: sortIndex,
    deletedAt: deletedAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MemoStore.instance.resetForTest();
    MemoReminder.resetCache();
  });

  group('模型', () {
    test('JSON 往返后字段不丢', () {
      final DateTime created = DateTime(2026, 11, 13, 9, 30, 5);
      final MemoItem origin = _item(
        id: 'x1',
        kind: MemoKind.todo,
        text: '交房租',
        createdAt: created,
        updatedAt: created.add(const Duration(minutes: 20)),
        done: true,
        doneAt: created.add(const Duration(minutes: 10)),
        dueAt: DateTime(2026, 11, 15, 18),
        sortIndex: -3,
      );
      final MemoItem back = MemoItem.fromJson(
        jsonDecode(jsonEncode(origin.toJson())) as Object,
      )!;
      expect(back.id, 'x1');
      expect(back.kind, MemoKind.todo);
      expect(back.text, '交房租');
      expect(back.createdAt, created);
      expect(back.updatedAt, created.add(const Duration(minutes: 20)));
      expect(back.done, isTrue);
      expect(back.doneAt, created.add(const Duration(minutes: 10)));
      expect(back.dueAt, DateTime(2026, 11, 15, 18));
      expect(back.sortIndex, -3);
    });

    test('日记没标题时用正文首行当标题', () {
      final MemoItem e = _item(kind: MemoKind.diary, text: '今天下雨\n上午写代码');
      expect(e.displayTitle, '今天下雨');
      expect(e.remainder, '上午写代码');
    });

    test('有三类记录的标签与色点', () {
      expect(MemoKind.quick.label, '随手记');
      expect(MemoKind.todo.label, '待办');
      expect(MemoKind.diary.label, '日记');
      expect(MemoKindX.fromName('diary'), MemoKind.diary);
      expect(MemoKindX.fromName('不认识'), MemoKind.quick);
    });
  });

  group('加密', () {
    test('同一份内容加密两次结果不同，但都能解回原文', () {
      final String key = MemoCrypto.newKeyBase64();
      const String plain = '{"items":[{"text":"加密测试"}]}';
      final String a = MemoCrypto.encrypt(plain, key);
      final String b = MemoCrypto.encrypt(plain, key);
      expect(a, isNot(equals(b)));
      expect(MemoCrypto.decrypt(a, key), plain);
      expect(MemoCrypto.decrypt(b, key), plain);
    });

    test('密钥不对时抛 FormatException', () {
      final String key = MemoCrypto.newKeyBase64();
      final String other = MemoCrypto.newKeyBase64();
      final String payload = MemoCrypto.encrypt('{"a":1}', key);
      expect(
        () => MemoCrypto.decrypt(payload, other),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('引擎', () {
    test('日记元信息行：12 小时制、不补零、午夜算 12 点', () {
      expect(
        MemoEngine.diaryStampText(DateTime(2026, 11, 18, 15, 28)),
        '11月18日 下午3:28',
      );
      expect(
        MemoEngine.diaryStampText(DateTime(2026, 11, 18, 0, 5)),
        '11月18日 上午12:05',
      );
      expect(
        MemoEngine.diaryStampText(DateTime(2026, 11, 18, 12, 40)),
        '11月18日 下午12:40',
      );
    });

    test('按归属日期分组，组内按所选时间倒序', () {
      final DateTime today = DateTime(2026, 11, 13, 10);
      final DateTime yesterday = DateTime(2026, 11, 12, 20);
      final List<MemoItem> items = <MemoItem>[
        _item(id: 'a', createdAt: yesterday, updatedAt: yesterday),
        _item(id: 'b', createdAt: today, updatedAt: today),
        _item(
          id: 'c',
          createdAt: today,
          updatedAt: today.add(const Duration(hours: 2)),
        ),
      ];
      final List<MemoDayGroup> groups = MemoEngine.group(
        items,
        MemoSort.updated,
      );
      expect(groups.length, 2);
      expect(groups.first.date, DateTime(2026, 11, 13));
      expect(groups.first.items.map((MemoItem e) => e.id).toList(), <String>[
        'c',
        'b',
      ]);
      expect(groups.last.items.single.id, 'a');
    });

    test('月 / 年统计只算区间内、且不含回收站', () {
      final DateTime nov5 = DateTime(2026, 11, 5, 9);
      final DateTime oct20 = DateTime(2026, 10, 20, 9);
      final List<MemoItem> items = <MemoItem>[
        _item(id: 'q1', createdAt: nov5),
        _item(id: 'q2', createdAt: nov5),
        _item(id: 'd1', kind: MemoKind.diary, text: '日记', createdAt: nov5),
        _item(id: 't1', kind: MemoKind.todo, text: '待办一', createdAt: nov5),
        _item(
          id: 't2',
          kind: MemoKind.todo,
          text: '待办二',
          createdAt: nov5,
          done: true,
          doneAt: nov5,
        ),
        _item(id: 'old', createdAt: oct20),
        _item(id: 'gone', createdAt: nov5, deletedAt: nov5),
      ];
      final MemoStats month = MemoEngine.stats(items, MemoRange.month(nov5));
      expect(month.quick, 2);
      expect(month.diary, 1);
      expect(month.todo, 2);
      expect(month.todoDone, 1);
      expect(month.doneRate, 0.5);
      expect(month.line, contains('1 篇日记'));
      expect(month.line, contains('50%'));

      final MemoStats year = MemoEngine.stats(items, MemoRange.year(nov5));
      expect(year.quick, 3);
    });

    test('区间筛选：全部 / 某天 / 某月 / 某年', () {
      expect(const MemoRange.all().contains(DateTime(1999)), isTrue);
      expect(
        MemoRange.day(DateTime(2026, 11, 13))
            .contains(DateTime(2026, 11, 13, 23, 59)),
        isTrue,
      );
      expect(
        MemoRange.day(DateTime(2026, 11, 13)).contains(DateTime(2026, 11, 12)),
        isFalse,
      );
      expect(
        MemoRange.month(DateTime(2026, 11, 13)).contains(DateTime(2026, 11, 1)),
        isTrue,
      );
      expect(
        MemoRange.month(DateTime(2026, 11, 13))
            .contains(DateTime(2026, 10, 31)),
        isFalse,
      );
      expect(
        MemoRange.year(DateTime(2026, 11, 13)).contains(DateTime(2026, 1, 1)),
        isTrue,
      );
      expect(MemoRange.month(DateTime(2026, 11, 13)).label, '2026年11月');
      expect(MemoRange.year(DateTime(2026, 11, 13)).label, '2026年');
    });

    test('截止时间与回收站天数的说法', () {
      final DateTime now = DateTime(2026, 11, 13, 9);
      expect(
        MemoEngine.dueText(DateTime(2026, 11, 13, 18), now: now),
        '今天 18:00',
      );
      expect(
        MemoEngine.dueText(DateTime(2026, 11, 14, 9), now: now),
        '明天 09:00',
      );
      expect(
        MemoEngine.dueText(DateTime(2026, 11, 11, 9), now: now),
        '已逾期 2 天',
      );
      expect(
        MemoEngine.trashDaysLeft(
          now.subtract(const Duration(days: 10)),
          now: now,
        ),
        20,
      );
    });
  });

  group('数据仓', () {
    test('加载后新建，勾选完成打时间戳、取消时清掉', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '买菜'),
        touch: false,
      );
      await store.toggleDone('t1');
      final MemoItem done = store.itemById('t1')!;
      expect(done.done, isTrue);
      expect(done.doneAt, isNotNull);

      await store.toggleDone('t1');
      final MemoItem undone = store.itemById('t1')!;
      expect(undone.done, isFalse);
      expect(undone.doneAt, isNull);
    });

    test('删除进回收站、可恢复、可彻底删除', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1'), touch: false);
      await store.moveToTrash('q1');
      expect(store.activeItems, isEmpty);
      expect(store.trashedItems.single.id, 'q1');
      expect(store.trashedItems.single.deletedAt, isNotNull);

      await store.restore('q1');
      expect(store.activeItems.single.id, 'q1');
      expect(store.trashedItems, isEmpty);

      await store.moveToTrash('q1');
      await store.purge('q1');
      expect(store.allItems, isEmpty);
    });

    test('清空已完成只清掉已完成的待办', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '一', done: true),
        touch: false,
      );
      await store.upsert(
        _item(id: 't2', kind: MemoKind.todo, text: '二'),
        touch: false,
      );
      await store.upsert(_item(id: 'q1'), touch: false);
      await store.clearDoneTodos();
      expect(store.itemById('t1'), isNull);
      expect(store.itemById('t2'), isNotNull);
      expect(store.itemById('q1'), isNotNull);
    });

    test('手动排序只改待办的 sortIndex', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '一', sortIndex: 0),
        touch: false,
      );
      await store.upsert(
        _item(id: 't2', kind: MemoKind.todo, text: '二', sortIndex: 1),
        touch: false,
      );
      await store.reorderTodos(<String>['t2', 't1']);
      expect(store.itemById('t2')!.sortIndex, 0);
      expect(store.itemById('t1')!.sortIndex, 1);
      expect(store.todos.first.id, 't2');
    });

    test('回收站超过 30 天的记录在加载时清掉', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(
          id: 'old',
          deletedAt: DateTime.now().subtract(const Duration(days: 40)),
        ),
        touch: false,
      );
      await store.upsert(
        _item(id: 'keep', deletedAt: DateTime.now()),
        touch: false,
      );
      store.resetForTest();
      await store.load();
      expect(store.itemById('old'), isNull);
      expect(store.itemById('keep'), isNotNull);
    });

    test('数据落盘是密文，备份是明文 JSON', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 'q1', text: '明文不该直接出现在 prefs 里'),
        touch: false,
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String raw = prefs.getString(MemoStore.storageKey) ?? '';
      expect(raw, isNotEmpty);
      expect(raw.contains('明文不该直接出现'), isFalse);
      expect(prefs.getString(MemoStore.keyStorageKey), isNotEmpty);

      final Map<String, dynamic> backup =
          jsonDecode(store.buildBackupJson()) as Map<String, dynamic>;
      expect(backup['items'], isA<List<Object?>>());
      expect((backup['items'] as List<Object?>).length, 1);
    });
  });

  group('待办提醒', () {
    test('只排未完成且时间还没到的待办', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      final DateTime now = DateTime(2026, 11, 13, 9);
      await store.upsert(
        _item(
          id: 'future',
          kind: MemoKind.todo,
          text: '未来的',
          dueAt: now.add(const Duration(hours: 3)),
        ),
        touch: false,
      );
      await store.upsert(
        _item(
          id: 'past',
          kind: MemoKind.todo,
          text: '过去的',
          dueAt: now.subtract(const Duration(hours: 3)),
        ),
        touch: false,
      );
      await store.upsert(
        _item(
          id: 'done',
          kind: MemoKind.todo,
          text: '做完的',
          done: true,
          dueAt: now.add(const Duration(hours: 3)),
        ),
        touch: false,
      );
      await store.upsert(
        _item(id: 'plain', kind: MemoKind.todo, text: '没截止时间'),
        touch: false,
      );
      final List<Map<String, Object?>> alarms = MemoReminder.buildAlarms(
        store,
        now: now,
      );
      expect(alarms.length, 1);
      expect((alarms.single['memoId'] as String), 'future');
      expect(MemoReminder.stableId('future'), MemoReminder.stableId('future'));
    });

    test('内容没变时不重复下发', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(
          id: 'future',
          kind: MemoKind.todo,
          text: '未来的',
          dueAt: DateTime.now().add(const Duration(hours: 2)),
        ),
        touch: false,
      );
      int calls = 0;
      List<Map<String, Object?>>? last;
      MemoNativeBridge.syncAlarms = (List<Map<String, Object?>> alarms) async {
        calls++;
        last = alarms;
      };
      await MemoReminder.sync(store, force: true);
      await MemoReminder.sync(store);
      expect(calls, 1);
      expect(last!.length, 1);
    });
  });

  group('页面', () {
    testWidgets('时间轴按日期分组显示三类型记录', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '买酱油'), touch: false);
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '交房租'),
        touch: false,
      );
      await store.upsert(
        _item(id: 'd1', kind: MemoKind.diary, title: '下雨天', text: '今天下雨'),
        touch: false,
      );

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();

      expect(find.text('买酱油'), findsOneWidget);
      expect(find.text('交房租'), findsOneWidget);
      expect(find.text('下雨天'), findsOneWidget);
      expect(find.text('今天'), findsOneWidget);
    });

    testWidgets('类型切到待办后是清单视图，可勾选完成', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '交房租'),
        touch: false,
      );
      await store.upsert(
        _item(id: 't2', kind: MemoKind.todo, text: '已完成的', done: true),
        touch: false,
      );

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('memo_type_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('memo_type_todo')));
      await tester.pumpAndSettle();

      expect(find.textContaining('条未完成'), findsOneWidget);
      expect(find.text('清空已完成'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('memo_check_off')).first,
      );
      await tester.pumpAndSettle();
      expect(store.itemById('t1')!.done, isTrue);
      expect(store.itemById('t1')!.doneAt, isNotNull);
    });

    testWidgets('时间选本月时出现汇总统计', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '买酱油'), touch: false);

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('memo_stats')), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('memo_range_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('memo_range_month')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('memo_stats')), findsOneWidget);
      expect(find.textContaining('随手记 1 条'), findsOneWidget);
    });

    testWidgets('随手记边写边存，不需要按保存', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();

      await tester.pumpWidget(const MaterialApp(home: MemoQuickPage()));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('memo_quick_field')),
        '自动保存测试',
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(MemoStore.instance.activeItems.length, 1);
      expect(MemoStore.instance.activeItems.single.text, '自动保存测试');
      expect(find.textContaining('已自动保存'), findsOneWidget);
    });

    testWidgets('左滑一条卡片就进回收站，并给出撤销条', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '滑走这条'), touch: false);
      await store.upsert(_item(id: 'q2', text: '留下这条'), touch: false);

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const ValueKey<String>('memo_card_q1')),
        const Offset(-380, 0),
      );
      await tester.pumpAndSettle();

      expect(store.itemById('q1')!.deletedAt, isNotNull);
      expect(store.itemById('q2')!.deletedAt, isNull);
      expect(find.text('滑走这条'), findsNothing);
      expect(find.text('留下这条'), findsOneWidget);
      expect(find.textContaining('已删除'), findsOneWidget);

      // 撤销窗口只留两秒，挂太久会一直挡着列表
      final SnackBar bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.duration, const Duration(seconds: 2));

      // 页面自己会在两秒后主动收起，把这段时钟走完，别留下悬挂的定时器
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.textContaining('已删除'), findsNothing);
    });

    testWidgets('选择态勾两条一次性删掉，不碰没勾的', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '第一条'), touch: false);
      await store.upsert(_item(id: 'q2', text: '第二条'), touch: false);
      await store.upsert(_item(id: 'q3', text: '第三条'), touch: false);

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('memo_select_enter')));
      await tester.pumpAndSettle();
      expect(find.text('已选 0 条'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('memo_card_q1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('memo_card_q2')));
      await tester.pumpAndSettle();
      expect(find.text('已选 2 条'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('memo_select_delete')),
      );
      await tester.pumpAndSettle();

      expect(store.itemById('q1')!.deletedAt, isNotNull);
      expect(store.itemById('q2')!.deletedAt, isNotNull);
      expect(store.itemById('q3')!.deletedAt, isNull);
      expect(find.text('第三条'), findsOneWidget);
      expect(find.text('已选 0 条'), findsNothing);

      // 同样把撤销条的定时器走完
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('选择态按返回只退出选择，不退出页面', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '一条'), touch: false);

      await tester.pumpWidget(const MaterialApp(home: MemoPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('memo_select_enter')));
      await tester.pumpAndSettle();
      expect(find.text('已选 0 条'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('已选 0 条'), findsNothing);
      expect(find.text('便签'), findsOneWidget);
    });

    testWidgets('回收站选择后批量恢复', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'a', text: '甲'), touch: false);
      await store.upsert(_item(id: 'b', text: '乙'), touch: false);
      await store.moveManyToTrash(<String>['a', 'b']);

      await tester.pumpWidget(const MaterialApp(home: MemoTrashPage()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('trash_select_enter')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('甲'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('乙'));
      await tester.pumpAndSettle();
      expect(find.text('已选 2 条'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('trash_select_restore')),
      );
      await tester.pumpAndSettle();

      expect(store.itemById('a')!.deletedAt, isNull);
      expect(store.itemById('b')!.deletedAt, isNull);
      expect(store.activeItems.length, 2);
    });
  });

  group('批量', () {
    test('批量进回收站只碰传进来的、还没删的', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'q1', text: '一'), touch: false);
      await store.upsert(_item(id: 'q2', text: '二'), touch: false);
      await store.upsert(_item(id: 'q3', text: '三'), touch: false);

      await store.moveManyToTrash(<String>['q1', 'q2', 'q1', 'missing']);

      expect(store.activeItems.length, 1);
      expect(store.activeItems.single.id, 'q3');
      expect(store.trashedItems.length, 2);
      expect(store.itemById('q1')!.deletedAt, isNotNull);
    });

    test('已在回收站里的不会被刷成新的删除时间', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      final DateTime old = DateTime(2026, 11, 1, 8);
      await store.upsert(_item(id: 'q1', deletedAt: old), touch: false);
      await store.upsert(_item(id: 'q2'), touch: false);

      await store.moveManyToTrash(<String>['q1', 'q2']);

      expect(store.itemById('q1')!.deletedAt, old);
      expect(store.itemById('q2')!.deletedAt, isNotNull);
    });

    test('回收站批量恢复只动传进来的', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'a'), touch: false);
      await store.upsert(_item(id: 'b'), touch: false);
      await store.upsert(_item(id: 'c'), touch: false);
      await store.moveManyToTrash(<String>['a', 'b']);

      await store.restoreMany(<String>['a']);

      expect(store.itemById('a')!.deletedAt, isNull);
      expect(store.itemById('b')!.deletedAt, isNotNull);
      expect(store.itemById('c')!.deletedAt, isNull);
      expect(store.activeItems.length, 2);
    });

    test('批量彻底删除只在回收站范围内生效', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(_item(id: 'a'), touch: false);
      await store.upsert(_item(id: 'live'), touch: false);
      await store.moveManyToTrash(<String>['a']);

      await store.purgeMany(<String>['a', 'live']);

      expect(store.itemById('a'), isNull);
      expect(store.itemById('live'), isNotNull);
    });

    test('批量勾选一次写入，不碰别的类型', () async {
      final MemoStore store = MemoStore.instance;
      await store.load();
      await store.upsert(
        _item(id: 't1', kind: MemoKind.todo, text: '一'),
        touch: false,
      );
      await store.upsert(
        _item(id: 't2', kind: MemoKind.todo, text: '二'),
        touch: false,
      );
      await store.upsert(_item(id: 'q1'), touch: false);

      await store.setDoneMany(<String>['t1', 't2', 'q1'], true);

      expect(store.itemById('t1')!.done, isTrue);
      expect(store.itemById('t2')!.done, isTrue);
      expect(store.itemById('t1')!.doneAt, isNotNull);
      expect(store.itemById('q1')!.done, isFalse);
    });
  });
}
