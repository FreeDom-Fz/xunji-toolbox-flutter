import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/hash_tool/pages/hash_page.dart';
import 'package:studyapp/vault/data/vault_store.dart';
import 'package:studyapp/vault/pages/vault_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitForStore(WidgetTester tester, bool Function() done) async {
    await tester.runAsync(() async {
      for (int i = 0; i < 100; i++) {
        if (done()) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('保险箱：设置主密码、新增、上锁、再解锁', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await VaultStore.instance.load(force: true);

    await tester.pumpWidget(const MaterialApp(home: VaultPage()));
    await tester.pumpAndSettle();
    expect(find.text('设置主密码'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('vault_master')), 'master-pass-1');
    await tester.enterText(find.byKey(const ValueKey<String>('vault_confirm')), 'master-pass-1');
    await tester.tap(find.byKey(const ValueKey<String>('vault_setup')));
    await waitForStore(tester, () => VaultStore.instance.unlocked);
    expect(find.text('还没有密码'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('vault_add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('vault_title')), 'GitHub');
    await tester.enterText(find.byKey(const ValueKey<String>('vault_username')), 'zjf');
    await tester.tap(find.byKey(const ValueKey<String>('vault_generate')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey<String>('vault_save')));
    await tester.tap(find.byKey(const ValueKey<String>('vault_save')));
    await tester.pumpAndSettle();

    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('zjf'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('vault_lock')));
    await tester.pumpAndSettle();
    expect(find.text('已上锁'), findsOneWidget);
    expect(find.text('GitHub'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey<String>('vault_master')), 'master-pass-1');
    await tester.tap(find.byKey(const ValueKey<String>('vault_unlock')));
    await waitForStore(tester, () => VaultStore.instance.unlocked);
    expect(find.text('GitHub'), findsOneWidget);
  });

  testWidgets('保险箱：编辑中退后台，回来后上锁并关闭弹层', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await VaultStore.instance.load(force: true);
    await VaultStore.instance.createVault('master-pass-1', iterations: 1000);

    await tester.pumpWidget(const MaterialApp(home: VaultPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('vault_add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('vault_username')), 'zjf');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('新增密码'), findsNothing);
    expect(find.text('已上锁'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('保险箱：编辑弹层各输入框键盘高度口径一致', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await VaultStore.instance.load(force: true);
    await VaultStore.instance.createVault('master-pass-1', iterations: 1000);

    await tester.pumpWidget(const MaterialApp(home: VaultPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('vault_add')));
    await tester.pumpAndSettle();

    for (final String key in <String>['vault_title', 'vault_username', 'vault_password', 'vault_tags']) {
      final TextField field = tester.widget(find.byKey(ValueKey<String>(key)));
      expect(field.keyboardType, TextInputType.text);
      expect(field.enableSuggestions, isFalse);
      expect(field.autocorrect, isFalse);
    }
    final TextField password = tester.widget(find.byKey(const ValueKey<String>('vault_password')));
    expect(password.obscureText, isTrue);

    final TextField notes = tester.widget(find.byKey(const ValueKey<String>('vault_notes')));
    expect(notes.keyboardType, TextInputType.multiline);
    expect(notes.textInputAction, TextInputAction.newline);
    expect(notes.enableSuggestions, isFalse);
    expect(notes.autocorrect, isFalse);
  });

  testWidgets('保险箱：主密码不对时停在锁屏', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await VaultStore.instance.load(force: true);
    await VaultStore.instance.createVault('master-pass-1', iterations: 1000);
    VaultStore.instance.lock();

    await tester.pumpWidget(const MaterialApp(home: VaultPage()));
    await tester.pumpAndSettle();
    expect(find.text('已上锁'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey<String>('vault_master')), 'wrong-pass');
    await tester.tap(find.byKey(const ValueKey<String>('vault_unlock')));
    await tester.pumpAndSettle();
    expect(find.text('主密码不对'), findsOneWidget);
    expect(find.text('已上锁'), findsOneWidget);
  });

  testWidgets('哈希页：文本计算与期望值校验', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: HashPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey<String>('hash_text')), 'abc');
    await tester.tap(find.byKey(const ValueKey<String>('hash_action')));
    await tester.pumpAndSettle();

    const String sha256 = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
    final SelectableText result = tester.widget(find.byKey(const ValueKey<String>('hash_result')));
    expect(result.data, sha256);

    await tester.enterText(
      find.byKey(const ValueKey<String>('hash_expected')),
      'BA7816BF 8F01CFEA 414140DE 5DAE2223 B00361A3 96177A9C B410FF61 F20015AD',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('hash_match')), findsOneWidget);
    expect(find.text('一致'), findsOneWidget);
  });
}
