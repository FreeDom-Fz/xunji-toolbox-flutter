import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/export/data_export_page.dart';
import 'package:studyapp/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('导出页显示四类数据与两种格式入口', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppPalette.fromSeed(const Color(0xFF4A7DFF), Brightness.light), Brightness.light),
        home: const DataExportPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('数据导出'), findsOneWidget);
    expect(find.text('一次导出一个模块'), findsOneWidget);
    for (final String label in <String>['记账', '极简便签', '倒计时与纪念日']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const ValueKey<String>('data_export_ledger_csv')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('data_export_ledger_json')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('错题本'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('data_export_mistake_csv')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('data_export_mistake_json')), findsOneWidget);
    expect(find.textContaining('文件是明文'), findsOneWidget);
  });
}
