import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/pages/app_permissions_page.dart';
import 'package:studyapp/theme/app_theme.dart';
import 'package:studyapp/theme/seed_store.dart';

const MethodChannel _channel = MethodChannel(
  'com.example.studyapp/permissions',
);

void mockSnapshot(Object? Function()? reply) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (MethodCall call) async {
    if (call.method == 'snapshot') return reply?.call();
    return true;
  });
}

Future<void> pumpPage(WidgetTester tester) async {
  final AppPalette palette = AppPalette.fromSeed(
    SeedStore.options.first.color,
    Brightness.light,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(palette, Brightness.light),
      home: const AppPermissionsPage(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('权限页：四条状态 + 其他权限，逐条照通道结果写「已开启 / 去设置」', (
    tester,
  ) async {
    mockSnapshot(
      () => <String, Object?>{
        'notifications': true,
        'exactAlarm': false,
        'batteryUnrestricted': true,
        'biometric': false,
      },
    );
    await pumpPage(tester);

    expect(find.text('应用权限'), findsOneWidget);
    for (final String title in <String>[
      '发送通知',
      '闹钟与提醒',
      '忽略电池优化',
      '生物识别',
      '其他权限',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('已开启'), findsNWidgets(2));
    // 关着的两条 + 不给查的「其他权限」都写去设置
    expect(find.text('去设置'), findsNWidgets(3));
  });

  testWidgets('权限页：读不到状态时全部显示「去设置」，不崩也不误报已开启', (tester) async {
    mockSnapshot(() => null);
    await pumpPage(tester);

    expect(find.text('已开启'), findsNothing);
    expect(find.text('去设置'), findsNWidgets(5));
  });
}
