import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/widgets/app_toast.dart';

/// 「轻提示浮起来、且永远不会被抽屉盖住」的守护测试。
///
/// 这组断言对应用户实拍提出的两个问题：一是提示贴死在屏幕最底、左右零边距，
/// 二是从设置抽屉里点「试一下结束提醒」时提示渲染在底下那页的 Scaffold 里，
/// 被抽屉遮住，用户以为点了没反应。
void main() {
  Future<void> pumpHost(
    WidgetTester tester,
    Widget body, {
    Widget? bottomBar,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: body, bottomNavigationBar: bottomBar),
      ),
    );
  }

  Widget trigger(void Function(BuildContext) fire, [String label = 'go']) {
    return Builder(
      builder: (BuildContext ctx) => Center(
        child: TextButton(
          onPressed: () => fire(ctx),
          child: Text(label),
        ),
      ),
    );
  }

  testWidgets('没有底栏的页面：胶囊浮在距底 80，宽随文字、水平居中', (
    WidgetTester tester,
  ) async {
    await pumpHost(
      tester,
      trigger((BuildContext ctx) {
        AppToast.show(ctx, const SnackBar(content: Text('已保存')));
      }),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('已保存'), findsOneWidget);
    final Rect pill = tester.getRect(find.byKey(const ValueKey<String>('app_toast')));
    // 屏幕 800 高，胶囊底边应落在 800 - 80
    expect(pill.bottom, moreOrLessEquals(720, epsilon: 0.5));
    // 比屏幕窄：不再是左右零边距的通栏
    expect(pill.width, lessThan(400));
    // 居中
    expect(pill.center.dx, moreOrLessEquals(200, epsilon: 0.5));
  });

  testWidgets('有底栏的页面：抬到距底 104，落在底栏上方', (WidgetTester tester) async {
    await pumpHost(
      tester,
      trigger((BuildContext ctx) {
        AppToast.show(ctx, const SnackBar(content: Text('已取消打卡')));
      }),
      bottomBar: const SizedBox(height: 64),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    final Rect pill = tester.getRect(find.byKey(const ValueKey<String>('app_toast')));
    expect(pill.bottom, moreOrLessEquals(800 - 104, epsilon: 0.5));
  });

  testWidgets('从抽屉里触发：提示不在任何 Scaffold 之下，不会被抽屉盖住', (
    WidgetTester tester,
  ) async {
    await pumpHost(
      tester,
      trigger((BuildContext ctx) {
        showModalBottomSheet<void>(
          context: ctx,
          builder: (BuildContext sheetCtx) => const SizedBox(
            height: 300,
            child: Center(child: Text('设置抽屉')),
          ),
        );
      }, 'open sheet'),
      bottomBar: const SizedBox(height: 64),
    );
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('设置抽屉'), findsOneWidget);

    // 抽屉已盖住页面底部，这里从抽屉自己的 context 触发提示——正是
    // 「在学习专注设置里点试一下结束提醒」那个场景
    final BuildContext sheetCtx = tester.element(find.text('设置抽屉'));
    AppToast.show(sheetCtx, const SnackBar(content: Text('已发一条测试提醒')));
    await tester.pumpAndSettle();

    final Finder toast = find.byKey(const ValueKey<String>('app_toast'));
    expect(toast, findsOneWidget);
    // 关键：不在任何 Scaffold 里。旧实现挂在页面 Scaffold 上，这条会失败。
    expect(
      find.ancestor(of: toast, matching: find.byType(Scaffold)),
      findsNothing,
    );
    // 抽屉还在，提示没把它顶掉
    expect(find.text('设置抽屉'), findsOneWidget);
  });

  testWidgets('后一条顶掉前一条，不会叠两个胶囊', (WidgetTester tester) async {
    await pumpHost(
      tester,
      trigger((BuildContext ctx) {
        AppToast.show(ctx, const SnackBar(content: Text('第一条')));
        AppToast.show(ctx, const SnackBar(content: Text('第二条')));
      }),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('app_toast')), findsOneWidget);
    expect(find.text('第二条'), findsOneWidget);
    expect(find.text('第一条'), findsNothing);
  });
}
