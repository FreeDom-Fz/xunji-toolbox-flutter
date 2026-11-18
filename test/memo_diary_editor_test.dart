import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/note_doc.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/memo/pages/memo_diary_page.dart';
import 'package:studyapp/note/note_editor.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MemoStore.instance.resetForTest();
  });

  Widget app(Widget child) => MaterialApp(
    theme: buildAppTheme(
      AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light),
      Brightness.light,
    ),
    home: child,
  );

  group('富文本日记的存储兼容', () {
    test('新格式往返后纯文本不变，标题取首行', () {
      final NoteDoc doc = NoteDoc.plain('早上跑了 3 公里\n晚上背了 20 个单词');
      final MemoItem item = MemoItem(
        id: 'd1',
        kind: MemoKind.diary,
        text: doc.toContent(),
        createdAt: DateTime(2026, 11, 17, 20),
        updatedAt: DateTime(2026, 11, 17, 20),
      );
      // 存储里带块前缀，界面上一律看到纯文本
      expect(item.text.startsWith(kNoteDocPrefix), isTrue);
      expect(item.body, '早上跑了 3 公里\n晚上背了 20 个单词');
      expect(item.displayTitle, '早上跑了 3 公里');
      expect(item.remainder, '晚上背了 20 个单词');
    });

    test('老纯文本日记不用迁移，读出来还是原文', () {
      final MemoItem item = MemoItem(
        id: 'd2',
        kind: MemoKind.diary,
        text: '2026 年 11 月 16 日\n今天很累',
        createdAt: DateTime(2026, 11, 16, 21),
        updatedAt: DateTime(2026, 11, 16, 21),
      );
      expect(item.body, '2026 年 11 月 16 日\n今天很累');
      expect(item.displayTitle, '2026 年 11 月 16 日');
      // 没写标题的日记，卡片主标题取首行、灰字那行给其余正文
      expect(item.remainder, '今天很累');
    });

    test('图片块不进纯文本、但日记不算空', () {
      final NoteDoc doc = NoteDoc(
        blocks: <NoteBlock>[
          NoteBlock.paragraph(text: '配一张图'),
          NoteBlock.image('/tmp/a.jpg'),
        ],
      );
      final MemoItem item = MemoItem(
        id: 'd3',
        kind: MemoKind.diary,
        text: doc.toContent(),
        createdAt: DateTime(2026, 11, 17, 9),
        updatedAt: DateTime(2026, 11, 17, 9),
      );
      expect(item.body, '配一张图');
      expect(NoteDoc.fromContent(item.text).isEmpty, isFalse);
    });
  });

  group('日记编辑页', () {
    testWidgets('打开日记挂的是富文本编辑器，行为与认知树文件一致', (WidgetTester tester) async {
      final MemoItem item = MemoItem(
        id: 'd4',
        kind: MemoKind.diary,
        text: NoteDoc.plain('今天去了图书馆').toContent(),
        title: '十一月十七',
        createdAt: DateTime(2026, 11, 17, 18),
        updatedAt: DateTime(2026, 11, 17, 18),
      );
      await tester.pumpWidget(app(MemoDiaryPage(initial: item)));
      await tester.pumpAndSettle();

      // 正文用的是同一个 NoteEditor，不是 TextField
      expect(find.byType(NoteEditor), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget); // 只有标题那一行
      expect(find.text('十一月十七'), findsWidgets);
      expect(find.text('分享'), findsNothing);
      expect(find.byTooltip('分享'), findsOneWidget);
      // 没有打开键盘时工具条不占地方
      expect(find.byTooltip('插入图片'), findsNothing);
    });

    testWidgets('日记标题和正文的边距与认知树文件页同一套', (WidgetTester tester) async {
      final MemoItem item = MemoItem(
        id: 'd5',
        kind: MemoKind.diary,
        text: NoteDoc.plain('对照排版').toContent(),
        title: '排版对照',
        createdAt: DateTime(2026, 11, 18, 9),
        updatedAt: DateTime(2026, 11, 18, 9),
      );
      await tester.pumpWidget(app(MemoDiaryPage(initial: item)));
      await tester.pumpAndSettle();

      // 认知树文件页是 19 号 w700 标题，日记不再用 28 号大字
      final TextField title = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('memo_diary_title')),
      );
      expect(title.style!.fontSize, 19);
      expect(title.style!.fontWeight, FontWeight.w700);

      // 正文左右内边距也回到认知树的 18
      final NoteEditor editor = tester.widget<NoteEditor>(
        find.byType(NoteEditor),
      );
      expect(editor.contentPadding, 18);
    });
  });
}
