import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/mistake/data/mistake_store.dart';
import 'package:studyapp/mistake/engine/mistake_engine.dart';
import 'package:studyapp/mistake/models/mistake_models.dart';

/// build34：错题本的排期、掌握流转、统计与备份口径
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final DateTime created = DateTime(2026, 11, 14, 20, 30);

  group('排期口径', () {
    test('录入后第一次排在三天后的 09:00，且一定在未来', () {
      expect(MistakeEngine.firstDue(created), DateTime(2026, 11, 17, 9));
      // 凌晨录入：三天后的 09:00 仍然在未来
      expect(MistakeEngine.firstDue(DateTime(2026, 11, 14, 2)), DateTime(2026, 11, 17, 9));
    });

    test('会了：第一次进一周后，第二次标掌握', () {
      final MistakeItem seed = _item(created);
      final MistakeItem second = MistakeEngine.afterReview(seed, known: true, now: DateTime(2026, 11, 17, 9, 5));
      expect(second.stage, ReviewStage.second);
      expect(second.nextReviewAt, DateTime(2026, 11, 24, 9));
      expect(second.wrongCount, 0);

      final MistakeItem mastered = MistakeEngine.afterReview(second, known: true, now: DateTime(2026, 11, 24, 9, 5));
      expect(mastered.stage, ReviewStage.mastered);
      expect(mastered.nextReviewAt, isNull);
      expect(mastered.lastReviewAt, DateTime(2026, 11, 24, 9, 5));
    });

    test('还错：退回三天后并累加错误次数', () {
      final MistakeItem seed = _item(created).copyWith(stage: ReviewStage.second);
      final MistakeItem again = MistakeEngine.afterReview(seed, known: false, now: DateTime(2026, 11, 24, 9, 5));
      expect(again.stage, ReviewStage.first);
      expect(again.wrongCount, 1);
      expect(again.nextReviewAt, DateTime(2026, 11, 27, 9));
    });

    test('掌握后还能重新入队', () {
      final MistakeItem mastered = _item(created).copyWith(stage: ReviewStage.mastered, clearNextReview: true);
      final MistakeItem reArmed = MistakeEngine.reArm(mastered, now: DateTime(2026, 12, 1, 10));
      expect(reArmed.stage, ReviewStage.first);
      expect(reArmed.nextReviewAt, DateTime(2026, 12, 4, 9));
      expect(reArmed.lastReviewAt, isNull);
    });

    test('标题缺省取题干首行，超长截断', () {
      expect(
        MistakeEngine.suggestedTitle(question: '求函数 f(x)=x² 的单调区间\n并画出图像', subject: '数学', chapter: '函数', now: created),
        '求函数 f(x)=x² 的单调区间',
      );
      expect(
        MistakeEngine.suggestedTitle(
          question: '一二三四五六七八九十一二三四五六七八九十一二三四五六七',
          subject: '数学',
          chapter: '',
          now: created,
        ).endsWith('…'),
        isTrue,
      );
      expect(MistakeEngine.suggestedTitle(question: '', subject: '数学', chapter: '函数', now: created), '数学 · 函数');
    });
  });

  group('数据仓', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await MistakeStore.instance.load(force: true);
    });

    test('新增、到期队列与只读统计', () async {
      final MistakeStore store = MistakeStore.instance;
      await store.clear();
      await store.add(
        title: '二次函数最值',
        subject: '数学',
        chapter: '函数',
        tags: const <String>['期中'],
        cause: MistakeCause.concept,
        question: '求 y=x²-4x+3 的最小值',
        promptImage: 'q1.jpg',
        answerImage: '',
        answerText: '配方得 (x-2)²-1，最小值 -1',
        note: '顶点式记反了',
        createdAt: DateTime(2026, 11, 3, 20),
      );
      await store.add(
        title: '英语时态',
        subject: '英语',
        chapter: '语法',
        tags: const <String>[],
        cause: MistakeCause.careless,
        question: 'He ___ (go) there yesterday.',
        promptImage: '',
        answerImage: 'a2.jpg',
        answerText: 'went',
        note: '',
        createdAt: DateTime(2026, 11, 10, 8),
      );

      expect(store.total, 2);
      expect(store.masteredCount, 0);
      final List<MistakeItem> due = store.due(now: DateTime(2026, 11, 14, 10));
      expect(due.length, 2);
      expect(due.first.title, '二次函数最值');
      expect(store.subjects, <String>['数学', '英语']);
      expect(store.subjectCounts()['数学'], 1);
      expect(store.causeCounts()[MistakeCause.concept], 1);
    });

    test('重做会落日志，本周完成率只算本周', () async {
      final MistakeStore store = MistakeStore.instance;
      final MistakeItem item = store.itemById(store.items.first.id)!;
      await store.review(item.id, known: true, now: DateTime(2026, 11, 14, 10));
      await store.review(item.id, known: false, now: DateTime(2026, 11, 15, 10));
      final ({int reviewed, int known}) week = store.weekReview(now: DateTime(2026, 11, 15, 12));
      expect(week.reviewed, 2);
      expect(week.known, 1);
      expect(store.itemById(item.id)!.wrongCount, 1);
    });

    test('备份导出与恢复整体替换，设置也带走', () async {
      final MistakeStore store = MistakeStore.instance;
      await store.setReminderOn(false);
      final String backup = store.backupJson();
      final int total = store.total;
      await store.clear();
      expect(store.total, 0);
      final int restored = await store.restoreFromJson(backup);
      expect(restored, total);
      expect(store.total, total);
      expect(store.reminderOn, isFalse);
      expect(store.items.any((MistakeItem e) => e.promptImage == 'q1.jpg'), isTrue);
    });

    test('坏备份不会把现有数据清空', () async {
      final MistakeStore store = MistakeStore.instance;
      final int before = store.total;
      expect(() => store.restoreFromJson('{"items": 1}'), throwsA(isA<FormatException>()));
      expect(store.total, before);
    });

    test('反复错按次数排序', () async {
      final MistakeStore store = MistakeStore.instance;
      final MistakeItem fresh = await store.add(
        title: '反复错的新题',
        subject: '数学',
        chapter: '数列',
        tags: const <String>[],
        cause: MistakeCause.calculation,
        question: '1+1=?',
        promptImage: '',
        answerImage: '',
        answerText: '2',
        note: '',
        createdAt: DateTime(2026, 11, 12, 9),
      );
      await store.review(fresh.id, known: false, now: DateTime(2026, 11, 16, 9));
      await store.review(fresh.id, known: false, now: DateTime(2026, 11, 16, 10));
      final List<MistakeItem> top = store.topWrong();
      expect(top.first.id, fresh.id);
      expect(top.first.wrongCount, 2);
    });
  });
}

MistakeItem _item(DateTime created) {
  return MistakeItem(
    id: 'm1',
    title: '二次函数最值',
    subject: '数学',
    createdAt: created,
    updatedAt: created,
    stage: ReviewStage.first,
    nextReviewAt: MistakeEngine.firstDue(created),
  );
}
