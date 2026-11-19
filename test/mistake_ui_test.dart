import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/mistake/data/mistake_store.dart';
import 'package:studyapp/mistake/models/mistake_models.dart';
import 'package:studyapp/mistake/pages/mistake_book_page.dart';
import 'package:studyapp/mistake/pages/mistake_review_page.dart';
import 'package:studyapp/pages/home_page.dart';
import 'package:studyapp/search/search_models.dart';
import 'package:studyapp/search/search_service.dart';
import 'package:studyapp/theme/app_theme.dart';

/// build34：错题本的页面链路与横切接入
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MistakeStore.instance.load(force: true);
  });

  setUp(() async {
    await MistakeStore.instance.clear();
    await MistakeStore.instance.setReminderOn(false);
  });

  Future<void> pumpPage(
    WidgetTester tester,
    Widget page, {
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          AppPalette.fromSeed(const Color(0xFF3B82F6), Brightness.light),
          Brightness.light,
        ),
        home: page,
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> enterField(WidgetTester tester, String key, String text) async {
    final Finder field = find.byKey(ValueKey<String>(key));
    await tester.scrollUntilVisible(
      field,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, text);
    await tester.pump();
  }

  Future<MistakeItem> seed({String title = '二次函数最值', DateTime? createdAt}) {
    return MistakeStore.instance.add(
      title: title,
      subject: '数学',
      chapter: '函数',
      tags: const <String>['期中'],
      cause: MistakeCause.concept,
      question: '求 y=x²-4x+3 的最小值',
      promptImage: '',
      answerImage: '',
      answerText: '配方得 (x-2)²-1，最小值 -1',
      note: '顶点式记反了',
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  testWidgets('空题库显示引导，录入一道后列表出现', (WidgetTester tester) async {
    await pumpPage(tester, const MistakeBookPage());

    expect(find.text('题库还是空的'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mistake_add')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('mistake_add')));
    await tester.pumpAndSettle();
    expect(find.text('录入错题'), findsOneWidget);

    await enterField(tester, 'mistake_question', '求 y=x²-4x+3 的最小值');
    await enterField(tester, 'mistake_answer', '配方得最小值 -1');
    await enterField(tester, 'mistake_title', '二次函数最值');
    await enterField(tester, 'mistake_subject', '数学');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('mistake_save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey<String>('mistake_save')));
    await tester.pumpAndSettle();

    expect(MistakeStore.instance.total, 1);
    expect(MistakeStore.instance.dueCount(), 0);
    expect(find.text('二次函数最值'), findsWidgets);
    // 纯文字题不该出现「图片缺失」占位，列表用文字题标记
    expect(find.text('文字题'), findsOneWidget);
    expect(find.text('图片缺失'), findsNothing);
  });

  testWidgets('遮住答案，翻开会了进一周后', (WidgetTester tester) async {
    final MistakeItem item = await seed();
    await MistakeStore.instance.update(
      item.copyWith(
        nextReviewAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    );

    await pumpPage(tester, const MistakeReviewPage(), settle: false);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('第 1 / 1 题 · 先自己写，再翻答案'), findsOneWidget);
    expect(find.textContaining('配方得'), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('review_show_answer')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey<String>('review_show_answer')));
    await tester.pumpAndSettle();
    expect(find.textContaining('配方得'), findsOneWidget);
    // 只有答案文字时，不该在答案区渲染空的图片占位
    expect(find.text('图片缺失'), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('review_known')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey<String>('review_known')));
    await tester.pumpAndSettle();

    expect(MistakeStore.instance.itemById(item.id)!.stage, ReviewStage.second);
    final List<String?> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data)
        .toList();
    expect(find.text('本轮复习完成'), findsWidgets, reason: texts.join('|'));
    expect(find.textContaining('会了 1'), findsOneWidget);
  });

  testWidgets('还错退回三天后，错误次数加一', (WidgetTester tester) async {
    final MistakeItem item = await seed(title: '还错一次');
    await MistakeStore.instance.update(
      item.copyWith(
        nextReviewAt: DateTime.now().subtract(const Duration(days: 1)),
        wrongCount: 1,
      ),
    );

    await pumpPage(tester, const MistakeReviewPage(), settle: false);
    await tester.tap(find.byKey(const ValueKey<String>('review_show_answer')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('review_wrong')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey<String>('review_wrong')));
    await tester.pumpAndSettle();

    final MistakeItem after = MistakeStore.instance.itemById(item.id)!;
    expect(after.stage, ReviewStage.first);
    expect(after.wrongCount, 2);
    final DateTime now = DateTime.now();
    expect(
      after.nextReviewAt!.isAfter(now.add(const Duration(days: 2))),
      isTrue,
    );
    expect(
      after.nextReviewAt!.isBefore(now.add(const Duration(days: 4))),
      isTrue,
    );
    expect(find.textContaining('还错 1'), findsOneWidget);
  });

  testWidgets('首页更多入口进入错题本', (WidgetTester tester) async {
    await pumpPage(tester, const HomePage());

    expect(find.text('更多'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('home_more')));
    await tester.pumpAndSettle();

    expect(find.text('错题本'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('more_module_mistake')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('more_module_mistake')));
    await tester.pumpAndSettle();

    expect(find.byType(MistakeBookPage), findsOneWidget);
  });

  testWidgets('错题接进全局搜索与今日复盘', (WidgetTester tester) async {
    await seed(title: '二次函数最值');

    final List<SearchDoc> docs = await SearchService.collect();
    final List<SearchDoc> hits = SearchService.search(docs, '二次函数');
    expect(hits.any((SearchDoc d) => d.module == SearchModule.mistake), isTrue);
    expect(
      docs.any(
        (SearchDoc d) =>
            d.module == SearchModule.mistake && d.meta.contains('概念不清'),
      ),
      isTrue,
    );

    final TodaySnapshot today = SearchService.today();
    expect(today.mistakeAdded, greaterThanOrEqualTo(1));
    expect(
      today.entries.any(
        (TodayEntry e) =>
            e.module == SearchModule.mistake &&
            e.text.contains('二次函数最值') &&
            e.meta.contains('错题 · 录入'),
      ),
      isTrue,
    );
  });
}
