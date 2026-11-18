import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/backup/backup_page.dart';
import 'package:studyapp/backup/backup_snapshot.dart';
import 'package:studyapp/backup/restore_scope_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('备份页：范围写全，导出与恢复的入口都能打开，口令校验拦得住', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'version': 1,
        'items': <Object?>[],
      }),
    });
    const MethodChannel transfer = MethodChannel(
      'com.example.studyapp/transfer',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(transfer, (MethodCall call) async {
          if (call.method == 'pickDocument') {
            return <String, String>{'name': 'backup.xbk', 'path': 'backup.xbk'};
          }
          return null;
        });

    await tester.pumpWidget(const MaterialApp(home: BackupPage()));
    await tester.pumpAndSettle();

    expect(find.text('备份与迁移'), findsOneWidget);
    expect(find.text('一份文件装下全部模块'), findsOneWidget);
    for (final String module in <String>[
      '错题本',
      '账本',
      '工时',
      '专注',
      '体重训练',
      '便签',
      '认知树',
      '倒计时',
      '计算器',
      '密码保险箱',
    ]) {
      expect(find.text(module), findsWidgets, reason: '缺少模块 $module');
    }
    final Finder scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('本机备份'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('本机备份'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('还没有本机备份'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('还没有本机备份'), findsOneWidget);
    await tester.ensureVisible(find.text('保留设置').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保留设置').first);
    await tester.pumpAndSettle();
    expect(find.text('手动备份保留份数'), findsOneWidget);
    expect(find.text('恢复前快照保留份数'), findsOneWidget);
    expect(find.text('本机备份总容量上限'), findsOneWidget);
    for (final String option in <String>[
      '3 份',
      '5 份',
      '8 份',
      '10 份',
      '2 份',
      '50 MB',
      '100 MB',
      '200 MB',
      '500 MB',
    ]) {
      expect(find.text(option), findsWidgets, reason: '保留设置缺少档位 $option');
    }
    Navigator.pop(tester.element(find.text('手动备份保留份数')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('没有口令就没有数据'),
      200,
      scrollable: scrollable,
    );
    expect(find.textContaining('没有口令就没有数据'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('导出加密备份'),
      -200,
      scrollable: scrollable,
    );
    // 备份页加了「单模块明文导出」一段，滚动量变了，点之前先把它拉到完全可见
    await tester.ensureVisible(find.text('导出加密备份'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('导出加密备份'));
    await tester.pumpAndSettle();
    expect(find.text('设置备份口令'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '1234');
    await tester.tap(find.text('生成并分享'));
    await tester.pumpAndSettle();
    expect(find.textContaining('太短的口令'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'backup-pass-1');
    await tester.enterText(find.byType(TextField).last, 'backup-pass-2');
    await tester.tap(find.text('生成并分享'));
    await tester.pumpAndSettle();
    expect(find.text('两次输入不一致'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'backup-pass-1');
    await tester.pumpAndSettle();
    expect(find.text('两次输入不一致'), findsNothing);

    Navigator.pop(tester.element(find.text('设置备份口令')));
    await tester.pumpAndSettle();
    expect(find.text('设置备份口令'), findsNothing);

    await tester.ensureVisible(find.text('从备份恢复'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('从备份恢复'));
    await tester.pumpAndSettle();
    expect(find.text('输入备份口令'), findsOneWidget);

    Navigator.pop(tester.element(find.text('输入备份口令')));
    await tester.pumpAndSettle();
    expect(find.text('输入备份口令'), findsNothing);
    expect(find.text('备份与迁移'), findsOneWidget);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(transfer, null);
  });

  testWidgets('恢复预览：十二个范围默认全选，能全不选，空选不能提交', (WidgetTester tester) async {
    final BackupSnapshot snapshot = BackupSnapshot(
      createdAt: DateTime(2026, 11, 14, 10, 30),
      prefs: const <String, dynamic>{},
      noteImages: const <BackupArchiveImage>[],
      mistakeImages: const <BackupArchiveImage>[],
      counts: const <String, int>{'错题本': 1, '账本': 2},
      missingNoteImages: 0,
      compressedBytes: 2048,
    );
    Set<String>? picked;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return Center(
                child: TextButton(
                  onPressed: () async {
                    picked = await showRestoreScopeDialog(
                      context: context,
                      snapshot: snapshot,
                      metaText: '备份创建于 2026-11-14 10:30 · 2.0 KB · 0 张图片',
                    );
                  },
                  child: const Text('打开预览'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开预览'));
    await tester.pumpAndSettle();

    expect(find.text('恢复预览'), findsOneWidget);
    expect(find.text('选择恢复范围'), findsOneWidget);
    expect(find.text('全不选'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(12));

    await tester.tap(find.text('全不选'));
    await tester.pumpAndSettle();
    expect(find.text('全选'), findsOneWidget);
    expect(find.text('恢复选中 0 块'), findsOneWidget);
    final FilledButton emptyButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '恢复选中 0 块'),
    );
    expect(emptyButton.onPressed, isNull);

    await tester.tap(find.text('全选'));
    await tester.pumpAndSettle();
    expect(find.text('覆盖并恢复'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, '账本'));
    await tester.pumpAndSettle();
    expect(find.text('恢复选中 11 块'), findsOneWidget);

    await tester.tap(find.text('恢复选中 11 块'));
    await tester.pumpAndSettle();
    expect(find.text('恢复预览'), findsNothing);
    expect(picked, isNotNull);
    expect(picked!.length, 11);
    expect(picked!.contains('ledger'), isFalse);
    expect(picked!.contains('checkin'), isTrue);
    expect(picked!.contains('tree'), isTrue);
  });

  testWidgets('恢复预览：旧格式备份显示 v1 到 v2 的兼容提示', (WidgetTester tester) async {
    final BackupSnapshot snapshot = BackupSnapshot(
      createdAt: DateTime(2026, 11, 14, 10, 30),
      prefs: const <String, dynamic>{},
      noteImages: const <BackupArchiveImage>[],
      mistakeImages: const <BackupArchiveImage>[],
      counts: const <String, int>{'账本': 2},
      moduleCounts: const <String, int>{'ledger': 2},
      sourceVersion: 1,
      formatVersion: 2,
      missingNoteImages: 0,
      compressedBytes: 2048,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return Center(
                child: TextButton(
                  onPressed: () => showRestoreScopeDialog(
                    context: context,
                    snapshot: snapshot,
                    metaText:
                        '备份创建于 2026-11-14 10:30 · 格式 v1 → v2 · 2.0 KB · 0 张图片',
                  ),
                  child: const Text('打开旧格式预览'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开旧格式预览'));
    await tester.pumpAndSettle();

    expect(find.text('恢复预览'), findsOneWidget);
    expect(find.textContaining('已按 v2 兼容读取'), findsOneWidget);
    expect(find.textContaining('恢复后按当前格式落盘'), findsOneWidget);
  });
}
