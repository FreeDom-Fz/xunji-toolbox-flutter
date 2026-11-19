import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';

Future<void> _bootstrap(WidgetTester tester) async {
  // 按真机视口跑（Pixel 类 411×914 dp），否则测试的 800×600 宽屏会掩盖折行问题
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  await TreeRepository.instance.init();
  await tester.pumpWidget(const XunjiApp());
  await tester.pumpAndSettle();
}

Future<void> _enterTree(WidgetTester tester) async {
  await tester.tap(find.text('认知树'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('新建文件夹全流程不应报断言', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    // 打开新建弹层
    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();

    // 选「新建文件夹」
    await tester.tap(find.text('新建文件夹'));
    await tester.pumpAndSettle();

    // 输入名字并确定
    await tester.enterText(find.byType(TextField).last, 'Math');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('Math'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空文件夹引导弹窗三个按钮应同在一行', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建文件夹'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Math');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // 进入空文件夹，应弹出引导
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();

    final newFile = tester.getCenter(find.text('新建文件'));
    final later = tester.getCenter(find.text('以后再说'));
    final newFolder = tester.getCenter(find.text('新建文件夹').last);

    // 同在一行：纵向中心一致
    expect((newFile.dy - later.dy).abs() < 1, isTrue, reason: '新建文件 / 以后再说 应在同一行，实际 dy=${newFile.dy} vs ${later.dy}');
    expect((newFolder.dy - later.dy).abs() < 1, isTrue, reason: '新建文件夹应在同一行，实际 dy=${newFolder.dy} vs ${later.dy}');

    expect(tester.takeException(), isNull);
  });

  testWidgets('长按节点可删除：二次确认后节点消失', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建文件夹'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Math');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('Math'), findsWidgets);

    // 长按卡片 → 操作弹层
    await tester.longPress(find.text('Math').first);
    await tester.pumpAndSettle();
    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    // 二次确认弹窗
    expect(find.text('删除文件夹'), findsOneWidget);
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();

    expect(find.text('Math'), findsNothing);
    expect(find.text('还没有任何节点'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('脑图模式：切换后能折叠分支，再切回目录', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    // 建一个文件夹 Math，里面放一个便签 Notes
    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建文件夹'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Math');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    // 空目录引导 → 新建文件
    await tester.tap(find.text('新建文件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Notes');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    // 新建文件会直接进编辑页，退回来才看得到列表
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsWidgets);

    // 文件夹页切脑图（tooltip 脑图模式）
    await tester.tap(find.byTooltip('脑图模式'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('目录模式'), findsOneWidget);
    // 根节点 = 当前文件夹名（顶栏标题也是同一个词，所以这里是 2 个）
    expect(find.text('Math'), findsWidgets);
    expect(find.text('Notes'), findsOneWidget);

    // 点右侧箭头收起分支（箭头只折叠，不进入文件夹）
    await tester.tap(find.byIcon(Icons.expand_more).first);
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsNothing);
    // 箭头收起时显示子节点数
    expect(find.text('1'), findsWidgets);

    // 再点箭头展开
    await tester.tap(find.byIcon(Icons.chevron_right).first);
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);

    // 点根节点本体 = 收起 / 展开整棵树
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsNothing);
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);

    // 切回目录视图
    await tester.tap(find.byTooltip('目录模式'));
    await tester.pumpAndSettle();
    expect(find.text('文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('脑图里点文件夹主体进入下一层，并保持脑图模式', (tester) async {
    await _bootstrap(tester);
    await _enterTree(tester);

    // 建 Docs 文件夹，进去后关掉空目录引导，再用 FAB 建便签 N1
    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建文件夹'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Docs');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Docs'));
    await tester.pumpAndSettle();
    if (find.text('以后再说').evaluate().isNotEmpty) {
      await tester.tap(find.text('以后再说'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('新建').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建文件').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'N1');
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    // 新建文件会直接进编辑页，退回来才看得到列表
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    expect(find.text('N1'), findsWidgets);

    // 回树主页，切脑图
    await tester.tap(find.byTooltip('返回上一级'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('脑图模式'));
    await tester.pumpAndSettle();

    // 点 Docs 卡片主体 → 进文件夹页，且保持脑图模式（不需要再点一次切换）
    await tester.tap(find.text('Docs').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('目录模式'), findsOneWidget);
    expect(find.text('N1'), findsWidgets);

    // 脑图里点便签叶子 → 便签页；便签页没有脑图切换按钮
    await tester.tap(find.text('N1').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('脑图模式'), findsNothing);
    expect(find.byTooltip('目录模式'), findsNothing);
    await tester.tap(find.byTooltip('返回上一级'));
    await tester.pumpAndSettle();
    // 回到文件夹页，仍是脑图
    expect(find.byTooltip('目录模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
