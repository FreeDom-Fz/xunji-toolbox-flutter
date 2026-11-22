import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_models.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/memo/data/memo_store.dart';
import 'package:studyapp/memo/models/memo_models.dart';
import 'package:studyapp/memo/pages/memo_page.dart';
import 'package:studyapp/pages/cognition_tree_page.dart';
import 'package:studyapp/pages/file_detail_page.dart';
import 'package:studyapp/search/search_models.dart';
import 'package:studyapp/search/search_service.dart';
import 'package:studyapp/theme/theme_store.dart';

/// 认知树有多棵树时，首页「最近记录」点非默认树的笔记，必须进那棵树。
///
/// 以前的链路是「最近记录 → 模块名 → 写死 CognitionTreePage()」，
/// 树 id 在数据层就已经带着（TodayEntry.parentId），只是没往下传，
/// 所以第二棵树里写的笔记点开看到的永远是默认树。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  testWidgets('最近记录里第二棵树的笔记，点开落在那棵树上', (WidgetTester tester) async {
    final TreeRepository repo = TreeRepository.instance;
    final String defaultId = repo.defaultTreeId;
    final TreeItem second = await repo.addTree('第二棵树');
    final TreeNode node = await repo.addNode(
      second.id,
      null,
      TreeNode.typeFile,
      '第二棵树的笔记',
    );
    await repo.updateFile(second.id, node.id, '第二棵树的笔记', '这条只写在第二棵树里。');

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    // 先确认数据层把树 id 带出来了：否则下面的断言只是在测一个空 id
    final List<TodayEntry> recent = SearchService.recentEntries();
    final int index = recent.indexWhere((TodayEntry e) => e.parentId == second.id);
    expect(index, isNot(-1), reason: '最近记录里应该有第二棵树那条笔记');

    final Finder row = find.byKey(ValueKey<String>('home_recent_cognition_$index'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    // 点一下直接进编辑页，跳过树首页
    expect(find.byType(FileDetailPage), findsOneWidget);
    expect(find.text('第二棵树的笔记'), findsWidgets);

    // 返回一次，落在笔记所属的那棵树，而不是默认树
    Navigator.of(tester.element(find.byType(FileDetailPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(CognitionTreePage), findsOneWidget);
    expect(
      find.text('第二棵树'),
      findsWidgets,
      reason: '下面那层应该是第二棵树，而不是默认树',
    );
    final TreeItem defaultTree = repo.find(defaultId)!;
    expect(
      find.text(defaultTree.name),
      findsNothing,
      reason: '落到了默认树 ${defaultTree.name}',
    );
  });

  testWidgets('最近记录里其他类型的记录，去向与记录页时间线一致', (WidgetTester tester) async {
    await MemoStore.instance.load();
    const String memoId = 'recent_quick_1';
    await MemoStore.instance.upsert(
      MemoItem(
        id: memoId,
        kind: MemoKind.quick,
        text: '最近记录里的一条随手记',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final List<TodayEntry> recent = SearchService.recentEntries();
    final int index = recent.indexWhere((TodayEntry e) => e.entryId == memoId);
    expect(index, isNot(-1), reason: '最近记录里应该有刚写的那条随手记');

    final Finder row = find.byKey(ValueKey<String>('home_recent_memo_$index'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    // 便签列表带着 focusId 打开：进去就定位并高亮那一条，而不是只停列表顶部
    final MemoPage page = tester.widget<MemoPage>(find.byType(MemoPage));
    expect(page.focusId, memoId);

    // 定位高亮 1.5 秒后自己熄灭，跑完它再收尾，别留悬着的定时器
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pumpAndSettle();
  });
}
