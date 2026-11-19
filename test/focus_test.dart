import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/focus/data/focus_run_store.dart';
import 'package:studyapp/focus/data/focus_store.dart';
import 'package:studyapp/focus/engine/focus_engine.dart';
import 'package:studyapp/focus/models/focus_models.dart';
import 'package:studyapp/focus/pages/focus_page.dart';
import 'package:studyapp/focus/services/focus_native.dart';

/// 把页面里的「现在」接到测试假时钟上：pump(60 秒) 就真的过 60 秒
void useFakeClock(WidgetTester tester) {
  focusNow = () => tester.binding.clock.now();
  addTearDown(() => focusNow = DateTime.now);
}

FocusSession session({
  String id = 'f1',
  DateTime? at,
  int minutes = 25,
  FocusSubject subject = FocusSubject.code,
  String note = '',
}) => FocusSession(
  id: id,
  startedAt: at ?? DateTime(2026, 11, 14, 9, 30),
  minutes: minutes,
  subject: subject,
  note: note,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final FocusStore store = FocusStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await store.load(force: true);
    await store.updateSettings(const FocusSettings());
    FocusNativeBridge.reset();
    await FocusRunStore.instance.load(force: true);
    await FocusRunStore.instance.clear();
  });

  group('专注统计', () {
    test('当日只算今天，累计分钟数', () {
      final List<FocusSession> all = <FocusSession>[
        session(id: 'a', at: DateTime(2026, 11, 14, 8, 0), minutes: 25),
        session(id: 'b', at: DateTime(2026, 11, 14, 20, 0), minutes: 45),
        session(id: 'c', at: DateTime(2026, 11, 13, 20, 0), minutes: 30),
      ];
      expect(FocusEngine.ofDay(all, DateTime(2026, 11, 14)).length, 2);
      expect(FocusEngine.totalMinutes(FocusEngine.ofDay(all, DateTime(2026, 11, 14))), 70);
      expect(FocusEngine.totalMinutes(FocusEngine.ofDay(all, DateTime(2026, 11, 13))), 30);
    });

    test('本周以周一为界：周日归上一周，周一是新一周', () {
      // 2026-11-14 是周六，本周一为 11-09，本周日 11-15；11-16 是下周一
      final List<FocusSession> all = <FocusSession>[
        session(id: 'a', at: DateTime(2026, 11, 9, 8, 0), minutes: 20),
        session(id: 'b', at: DateTime(2026, 11, 1, 8, 0), minutes: 30),
        session(id: 'c', at: DateTime(2026, 11, 8, 8, 0), minutes: 40),
        session(id: 'd', at: DateTime(2026, 11, 15, 8, 0), minutes: 10),
      ];
      expect(FocusEngine.weekStart(DateTime(2026, 11, 14)).day, 9);
      expect(FocusEngine.weekStart(DateTime(2026, 11, 16)).day, 16);
      expect(FocusEngine.totalMinutes(FocusEngine.ofWeek(all, DateTime(2026, 11, 14))), 30);
      expect(FocusEngine.totalMinutes(FocusEngine.ofWeek(all, DateTime(2026, 11, 16))), 0);
      expect(FocusEngine.totalMinutes(FocusEngine.ofWeek(all, DateTime(2026, 11, 8))), 40);
    });

    test('连续天数从今天往回数，断一天就归零', () {
      final List<FocusSession> all = <FocusSession>[
        session(id: 'a', at: DateTime(2026, 11, 14, 9, 0), minutes: 25),
        session(id: 'b', at: DateTime(2026, 11, 13, 9, 0), minutes: 25),
        session(id: 'c', at: DateTime(2026, 11, 11, 9, 0), minutes: 25),
      ];
      expect(FocusEngine.streakDays(all, DateTime(2026, 11, 14, 12)), 2);
      expect(FocusEngine.streakDays(all, DateTime(2026, 11, 12)), 0, reason: '今天没记就断了');
    });

    test('按科目汇总', () {
      final Map<FocusSubject, int> m = FocusEngine.bySubject(<FocusSession>[
        session(id: 'a', minutes: 25, subject: FocusSubject.code),
        session(id: 'b', minutes: 50, subject: FocusSubject.code),
        session(id: 'c', minutes: 30, subject: FocusSubject.math),
      ]);
      expect(m[FocusSubject.code], 75);
      expect(m[FocusSubject.math], 30);
      expect(m[FocusSubject.english], isNull);
    });

    test('近 7 天按日期升序填满，没记录的天是 0', () {
      final List<(DateTime, int)> d = FocusEngine.lastDays(
        <FocusSession>[session(minutes: 40)],
        DateTime(2026, 11, 14),
        7,
      );
      expect(d.length, 7);
      expect(d.last.$1.day, 14);
      expect(d.last.$2, 40);
      expect(d.first.$1.day, 8);
      expect(d.first.$2, 0);
    });

    test('文案：分钟 / 小时 / 小时+分，秒表补零', () {
      expect(FocusEngine.durationText(0), '0 分钟');
      expect(FocusEngine.durationText(25), '25 分钟');
      expect(FocusEngine.durationText(120), '2 小时');
      expect(FocusEngine.durationText(135), '2 小时 15 分');
      expect(FocusEngine.clockText(25 * 60), '25:00');
      expect(FocusEngine.clockText(9), '00:09');
      expect(FocusEngine.clockText(-5), '00:00');
    });
  });

  group('专注数据仓', () {
    test('记一条就落盘，重启后还在', () async {
      await store.addSession(startedAt: DateTime(2026, 11, 14, 9, 0), minutes: 25, subject: FocusSubject.math);
      await store.load(force: true);
      expect(store.sessions.length, 1);
      expect(store.sessions.first.subject, FocusSubject.math);
      expect(store.sessions.first.minutes, 25);
    });

    test('列表按开始时间倒序，删除只删一条', () async {
      await store.addSession(startedAt: DateTime(2026, 11, 13, 9, 0), minutes: 25);
      await store.addSession(startedAt: DateTime(2026, 11, 14, 9, 0), minutes: 45);
      expect(store.sessions.first.minutes, 45);
      await store.deleteSession(store.sessions.first.id);
      expect(store.sessions.length, 1);
      expect(store.sessions.first.minutes, 25);
    });

    test('备份与恢复带走记录和设置', () async {
      await store.updateSettings(const FocusSettings(defaultMinutes: 45, breakMinutes: 10, dailyGoalMinutes: 180));
      await store.addSession(startedAt: DateTime(2026, 11, 14, 9, 0), minutes: 45);
      final String back = store.backupJson();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await store.load(force: true);
      expect(store.sessions, isEmpty);
      await store.restoreFromJson(back);
      expect(store.sessions.length, 1);
      expect(store.settings.defaultMinutes, 45);
      expect(store.settings.dailyGoalMinutes, 180);
    });
  });

  group('专注界面', () {
    testWidgets('选 15 分钟 → 表盘变 15:00 → 开始后逐秒扣减', (WidgetTester tester) async {
      useFakeClock(tester);
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      expect(find.text('25:00'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      expect(find.text('15:00'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('14:55'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus_pause')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('focus_pause')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('focus_finish')), findsOneWidget);
      // 不足 1 分钟不落记录
      await tester.tap(find.byKey(const ValueKey<String>('focus_finish')));
      await tester.pumpAndSettle();
      expect(store.sessions, isEmpty);
    });

    testWidgets('跑满 1 分钟结束，记下 1 分钟且标「提前结束」', (WidgetTester tester) async {
      useFakeClock(tester);
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 65));
      await tester.tap(find.byKey(const ValueKey<String>('focus_pause')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_finish')));
      await tester.pumpAndSettle();
      expect(store.sessions.length, 1);
      expect(store.sessions.first.minutes, 1);
      expect(store.sessions.first.note, '提前结束');
    });

    testWidgets('科目选择会写进记录', (WidgetTester tester) async {
      useFakeClock(tester);
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_subject_english')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 61));
      await tester.tap(find.byKey(const ValueKey<String>('focus_pause')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_finish')));
      await tester.pumpAndSettle();
      expect(store.sessions.first.subject, FocusSubject.english);
    });
  });

  group('这一轮（后台计时）', () {
    final DateTime start = DateTime(2026, 11, 14, 9, 0);
    final FocusRun run = FocusRun(
      subject: FocusSubject.code,
      plannedMinutes: 25,
      startedAt: start,
      remainingSeconds: 1500,
      running: true,
      deadline: start.add(const Duration(minutes: 25)),
    );

    test('跑着时按绝对截止时刻算剩余，过点归零', () {
      expect(run.remainingAt(start), 1500);
      expect(run.remainingAt(start.add(const Duration(minutes: 10))), 900);
      expect(run.remainingAt(start.add(const Duration(minutes: 24, seconds: 59))), 1);
      expect(run.remainingAt(start.add(const Duration(minutes: 25))), 0);
      expect(run.endedAt(start.add(const Duration(minutes: 25))), isTrue);
      expect(run.endedAt(start.add(const Duration(minutes: 10))), isFalse);
      expect(run.elapsedAt(start.add(const Duration(minutes: 10))), 600);
    });

    test('暂停丢掉截止时刻，继续按剩余重排', () {
      final DateTime pauseAt = start.add(const Duration(minutes: 10));
      final FocusRun paused = run.pausedAt(pauseAt);
      expect(paused.running, isFalse);
      expect(paused.deadline, isNull);
      expect(paused.remainingSeconds, 900);
      expect(paused.remainingAt(pauseAt.add(const Duration(hours: 2))), 900, reason: '暂停不随时间流走');

      final FocusRun resumed = paused.resumedAt(pauseAt);
      expect(resumed.running, isTrue);
      expect(resumed.deadline, pauseAt.add(const Duration(minutes: 15)));
      expect(resumed.remainingAt(pauseAt.add(const Duration(minutes: 5))), 600);
    });

    test('JSON 往返带上科目、时长与截止时刻', () {
      final FocusRun? back = FocusRun.fromJson(jsonDecode(jsonEncode(run.toJson())));
      expect(back, isNotNull);
      expect(back!.subject, FocusSubject.code);
      expect(back.plannedMinutes, 25);
      expect(back.running, isTrue);
      expect(back.deadline, run.deadline);
      expect(back.startedAt, start);
      expect(FocusRun.fromJson(<String, Object?>{'m': 25, 'run': true}), isNull, reason: '跑着却没有截止时刻，认作坏数据');
    });

    test('这一轮单独落盘：重启还在，清空只清它，备份不带它', () async {
      final FocusRunStore runs = FocusRunStore.instance;
      await runs.save(run);
      await runs.load(force: true);
      expect(runs.current?.plannedMinutes, 25);
      expect(runs.current?.running, isTrue);
      await store.addSession(startedAt: start, minutes: 25);
      expect(store.backupJson(), isNot(contains('"run"')));
      expect(store.backupJson(), isNot(contains('"dl"')));

      await runs.clear();
      await runs.load(force: true);
      expect(runs.current, isNull);
    });

    testWidgets('点开始落盘并排一条到点闹钟，暂停就撤掉', (WidgetTester tester) async {
      useFakeClock(tester);
      final List<int> ends = <int>[];
      int cancels = 0;
      FocusNativeBridge.schedule = ({
        required int endAtMs,
        required String title,
        required String body,
        bool? vibrateOnly,
      }) async => ends.add(endAtMs);
      FocusNativeBridge.cancel = () async => cancels += 1;

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final FocusRun? started = FocusRunStore.instance.current;
      expect(started, isNotNull);
      expect(started!.running, isTrue);
      expect(started.plannedMinutes, 15);
      expect(ends, <int>[started.deadline!.millisecondsSinceEpoch], reason: '按绝对结束时刻排原生闹钟');

      await tester.tap(find.byKey(const ValueKey<String>('focus_pause')));
      await tester.pumpAndSettle();
      final FocusRun? paused = FocusRunStore.instance.current;
      expect(paused!.running, isFalse);
      expect(paused.deadline, isNull);
      expect(paused.remainingSeconds, inInclusiveRange(880, 900));
      expect(cancels, 1);
    });

    testWidgets('锁屏期间跑完：进页面补记整轮，并清掉现场', (WidgetTester tester) async {
      useFakeClock(tester);
      int cancels = 0;
      FocusNativeBridge.cancel = () async => cancels += 1;
      await FocusRunStore.instance.save(
        FocusRun(
          subject: FocusSubject.math,
          plannedMinutes: 25,
          startedAt: focusNow().subtract(const Duration(minutes: 30)),
          remainingSeconds: 0,
          running: true,
          deadline: focusNow().subtract(const Duration(minutes: 5)),
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();

      expect(store.sessions.length, 1);
      expect(store.sessions.first.minutes, 25);
      expect(store.sessions.first.subject, FocusSubject.math);
      final FocusRun? rest = FocusRunStore.instance.current;
      expect(rest, isNotNull, reason: '跑满一整轮后自动进休息段');
      expect(rest!.isBreak, isTrue);
      expect(rest.plannedMinutes, 5);
      expect(cancels, 1);
      expect(find.textContaining('上一次专注已在后台结束'), findsOneWidget);
    });
  });

  group('番茄休息段与提醒口径', () {
    test('设置的自动休息 / 仅震动会落盘，旧备份缺键时按默认', () async {
      await store.updateSettings(const FocusSettings(autoBreak: false, vibrateOnly: true));
      final String back = store.backupJson();
      await store.load(force: true);
      await store.restoreFromJson(back);
      expect(store.settings.autoBreak, isFalse);
      expect(store.settings.vibrateOnly, isTrue);

      final FocusSettings old = FocusSettings.fromJson(<String, Object?>{'m': 45, 'b': 10, 'goal': 180});
      expect(old.autoBreak, isTrue, reason: 'build31 的备份没有这个键，默认自动休息');
      expect(old.vibrateOnly, isFalse, reason: '没有键就默认响铃');
    });

    testWidgets('跑满一轮自动进休息段：记 15 分钟、排休息闹钟、可跳过', (WidgetTester tester) async {
      useFakeClock(tester);
      final List<String> titles = <String>[];
      final List<int> ends = <int>[];
      int cancels = 0;
      FocusNativeBridge.schedule =
          ({required int endAtMs, required String title, required String body, bool? vibrateOnly}) async {
            ends.add(endAtMs);
            titles.add(title);
          };
      FocusNativeBridge.cancel = () async => cancels += 1;

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(minutes: 15));
      await tester.pumpAndSettle();

      expect(store.sessions.length, 1);
      expect(store.sessions.first.minutes, 15);
      expect(find.text('休息中 · 不计入统计'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus_skip_break')), findsOneWidget);
      expect(titles, contains('休息结束了'));
      final FocusRun? breakRun = FocusRunStore.instance.current;
      expect(breakRun, isNotNull);
      expect(breakRun!.isBreak, isTrue);
      expect(breakRun.plannedMinutes, 5, reason: '休息段按设置里的 5 分钟');
      expect(breakRun.deadline!.millisecondsSinceEpoch, ends.last);

      await tester.tap(find.byKey(const ValueKey<String>('focus_skip_break')));
      await tester.pumpAndSettle();
      expect(FocusRunStore.instance.current, isNull);
      expect(find.text('25:00'), findsWidgets, reason: '跳过休息后回默认 25 分钟');
      expect(cancels, greaterThanOrEqualTo(2), reason: '一轮结束与跳过休息各撤一次');
    });

    testWidgets('提前「结束并记下」不进休息段', (WidgetTester tester) async {
      useFakeClock(tester);
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 65));
      await tester.tap(find.byKey(const ValueKey<String>('focus_pause')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_finish')));
      await tester.pumpAndSettle();

      expect(store.sessions.single.note, '提前结束');
      expect(find.byKey(const ValueKey<String>('focus_skip_break')), findsNothing);
      expect(FocusRunStore.instance.current, isNull);
    });

    testWidgets('关掉自动休息：跑满也只停在一轮结束', (WidgetTester tester) async {
      useFakeClock(tester);
      await store.updateSettings(const FocusSettings(autoBreak: false));
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_plan_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_preset_15')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_start')));
      await tester.pump();
      await tester.pump(const Duration(minutes: 15));
      await tester.pumpAndSettle();

      expect(store.sessions.single.minutes, 15);
      expect(find.byKey(const ValueKey<String>('focus_skip_break')), findsNothing);
      expect(find.text('25:00'), findsWidgets);
    });

    testWidgets('休息段在后台过点：回来直接回到可开始，不记记录', (WidgetTester tester) async {
      useFakeClock(tester);
      int cancels = 0;
      FocusNativeBridge.cancel = () async => cancels += 1;
      await FocusRunStore.instance.save(
        FocusRun(
          kind: FocusRunKind.rest,
          subject: FocusSubject.code,
          plannedMinutes: 5,
          startedAt: focusNow().subtract(const Duration(minutes: 6)),
          remainingSeconds: 0,
          running: true,
          deadline: focusNow().subtract(const Duration(minutes: 1)),
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();

      expect(store.sessions, isEmpty, reason: '休息不写记录');
      expect(FocusRunStore.instance.current, isNull);
      expect(find.byKey(const ValueKey<String>('focus_skip_break')), findsNothing);
      expect(find.text('25:00'), findsWidgets);
      expect(cancels, greaterThanOrEqualTo(1));
    });

    testWidgets('打开「只震动」后，测试提醒走静默渠道', (WidgetTester tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.example.studyapp/focus'),
        (MethodCall call) async => true,
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('com.example.studyapp/focus'),
          null,
        ),
      );
      bool? silent;
      FocusNativeBridge.testReminder = ({required String title, required String body, bool? vibrateOnly}) async {
        silent = vibrateOnly;
        return true;
      };
      await store.updateSettings(const FocusSettings(vibrateOnly: true));

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_settings')));
      await tester.pumpAndSettle();
      final Finder row = find.byKey(const ValueKey<String>('focus_test_notify'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(silent, isTrue);
    });

    testWidgets('设置里的「试一下结束提醒」走原生通道', (WidgetTester tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.example.studyapp/focus'),
        (MethodCall call) async => true,
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('com.example.studyapp/focus'),
          null,
        ),
      );
      bool tested = false;
      FocusNativeBridge.testReminder = ({required String title, required String body, bool? vibrateOnly}) async {
        tested = true;
        return true;
      };

      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_settings')));
      await tester.pumpAndSettle();
      final Finder row = find.byKey(const ValueKey<String>('focus_test_notify'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(find.text('试一下结束提醒'), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tested, isTrue);
      expect(find.textContaining('已发送测试提醒'), findsOneWidget);
    });

    testWidgets('设置里改成行式，默认时长走滚轮：确定才落盘，取消不落盘', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FocusPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_settings')));
      await tester.pumpAndSettle();

      final Finder minutesRow = find.byKey(const ValueKey<String>('focus_set_minutes_row'));
      await tester.ensureVisible(minutesRow);
      await tester.pumpAndSettle();
      expect(find.text('25 分钟'), findsWidgets);
      await tester.tap(minutesRow);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('focus_picker_wheel')), findsOneWidget);

      final ListWheelScrollView wheel = tester.widget(
        find.byKey(const ValueKey<String>('focus_picker_wheel')),
      );
      // 25 分钟对应第 20 格（5 起步、步长 1），往下拨两格到 27
      (wheel.controller! as FixedExtentScrollController).jumpToItem(22);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_picker_ok')));
      await tester.pumpAndSettle();

      expect(store.settings.defaultMinutes, 27);
      expect(find.text('27 分钟'), findsWidgets);

      // 再来一次，这次点取消，值应该退回去不动
      await tester.tap(minutesRow);
      await tester.pumpAndSettle();
      final ListWheelScrollView wheel2 = tester.widget(
        find.byKey(const ValueKey<String>('focus_picker_wheel')),
      );
      (wheel2.controller! as FixedExtentScrollController).jumpToItem(25);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('focus_picker_cancel')));
      await tester.pumpAndSettle();

      expect(store.settings.defaultMinutes, 27, reason: '取消不落盘');
      expect(find.text('27 分钟'), findsWidgets);
    });
  });
}
