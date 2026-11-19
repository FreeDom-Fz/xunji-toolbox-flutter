import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/theme_store.dart';

/// 首页「打卡 / 待办」那张卡是两页共用一个卡片窗口的 PageView。默认实现里
/// 上一页整体左移、文字撞到卡片边缘被裁掉半个字，同时下一页从右侧压进来。
/// 现在的做法是按离中心的距离给透明度和缩放，离开的页先淡掉。
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
  });

  testWidgets('横滑到一半时，离开的那页透明度已经降下来', (WidgetTester tester) async {
    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    final Finder pages = find.byKey(
      const ValueKey<String>('home_swipe_pages'),
    );
    expect(pages, findsOneWidget);

    // 静止时两页都应完全不透明
    Iterable<Opacity> ops = tester.widgetList<Opacity>(
      find.descendant(of: pages, matching: find.byType(Opacity)),
    );
    expect(ops.every((Opacity o) => o.opacity > 0.99), isTrue);

    // 往左拖过约三分之一屏，松手前停住
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(pages),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(-90, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump(const Duration(milliseconds: 16));

    ops = tester.widgetList<Opacity>(
      find.descendant(of: pages, matching: find.byType(Opacity)),
    );
    // 至少有一页已经明显淡出，而不是两页都停在 1
    expect(
      ops.any((Opacity o) => o.opacity < 0.7),
      isTrue,
      reason: '滑动中应有一页淡出，实际：${ops.map((Opacity o) => o.opacity).toList()}',
    );

    await gesture.up();
    await tester.pumpAndSettle();

    // 松手后要么停在原页、要么切到另一页，无论哪种都应恢复完全不透明
    ops = tester.widgetList<Opacity>(
      find.descendant(of: pages, matching: find.byType(Opacity)),
    );
    expect(ops.every((Opacity o) => o.opacity > 0.99), isTrue);
  });
}
