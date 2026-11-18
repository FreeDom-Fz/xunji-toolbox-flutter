import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/data/tree_repository.dart';
import 'package:studyapp/main.dart';
import 'package:studyapp/theme/theme_store.dart';

/// 返回退出：第一次只提示，两次之内再退一次才真的走。
void main() {
  late List<MethodCall> platformCalls;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TreeRepository.instance.init();
    ThemeStore.instance.mode.value = ThemeMode.light;
    platformCalls = <MethodCall>[];
  });

  Future<void> mockPlatformChannel(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        platformCalls.add(call);
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
  }

  /// 模拟系统返回手势：Android 的边缘滑动和返回键最终都走这条通道。
  Future<void> sendBack(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('popRoute'),
      ),
      (ByteData? _) {},
    );
    await tester.pump();
  }

  bool exited() =>
      platformCalls.any((MethodCall c) => c.method == 'SystemNavigator.pop');

  testWidgets('第一次返回只提示，第二次才退出', (WidgetTester tester) async {
    await mockPlatformChannel(tester);

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await sendBack(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(exited(), isFalse, reason: '第一次返回不该直接退出');
    expect(find.text('再滑一次退出'), findsOneWidget);

    await sendBack(tester);
    expect(exited(), isTrue, reason: '窗口内第二次返回应该退出');
  });

  testWidgets('超过窗口再返回，只重新提示不退出', (WidgetTester tester) async {
    await mockPlatformChannel(tester);

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await sendBack(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('再滑一次退出'), findsOneWidget);
    expect(exited(), isFalse);

    // 提示的 2.5 秒窗口过去之后再滑一次：重新计时，仍然不退出。
    // 窗口按真实时钟算，tester.pump 只推虚拟帧时间，这里得真等一下。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 3000)),
    );
    await sendBack(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(exited(), isFalse);
    expect(find.text('再滑一次退出'), findsOneWidget);
  });

  testWidgets('提示在 2.5 秒窗口过后自己收起', (WidgetTester tester) async {
    await mockPlatformChannel(tester);

    await tester.pumpWidget(const XunjiApp());
    await tester.pumpAndSettle();

    await sendBack(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('再滑一次退出'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();
    expect(find.text('再滑一次退出'), findsNothing, reason: '窗口过了，提示该收掉，不该一直挂着');
  });
}
