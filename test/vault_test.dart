import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/vault/data/vault_crypto.dart';
import 'package:studyapp/vault/data/vault_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await VaultStore.instance.load(force: true);
  });

  test('PBKDF2 密钥与逐条 GCM 能往返，改一个字节就解不开', () {
    final String salt = VaultCrypto.newSalt();
    final key = VaultCrypto.deriveKey('master-pass-1', salt, iterations: 1000);
    final String payload = VaultCrypto.encryptText('账号与密码', key);
    expect(VaultCrypto.decryptText(payload, key), '账号与密码');

    final String verifier = VaultCrypto.makeVerifier(key);
    expect(VaultCrypto.matchesVerifier(verifier, key), isTrue);
    final key2 = VaultCrypto.deriveKey('master-pass-2', salt, iterations: 1000);
    expect(VaultCrypto.matchesVerifier(verifier, key2), isFalse);

    final String tampered = '${payload.substring(0, payload.length - 2)}AA';
    expect(() => VaultCrypto.decryptText(tampered, key), throwsA(isA<VaultCryptoException>()));
  });

  test('创建保险箱后密码不进 prefs，锁定与错误主密码都拦得住', () async {
    final VaultStore store = VaultStore.instance;
    await store.createVault('master-pass-1', iterations: 1000);
    await store.addEntry(
      title: 'GitHub',
      username: 'zjf',
      password: 'ghp_secret_123',
      notes: '工作账号',
      tags: <String>['开发', '工作'],
    );

    expect(store.unlocked, isTrue);
    expect(store.entries.single.title, 'GitHub');
    expect(store.search('开发').single.username, 'zjf');

    final String? raw = (await SharedPreferences.getInstance()).getString(VaultStore.storageKey);
    expect(raw, isNotNull);
    expect(raw!, contains('GitHub'));
    expect(raw, isNot(contains('ghp_secret_123')));
    expect(raw, isNot(contains('zjf')));
    expect(raw, isNot(contains('工作账号')));

    store.lock();
    expect(store.unlocked, isFalse);
    expect(store.entries, isEmpty);
    await expectLater(store.unlock('wrong-pass'), throwsA(isA<VaultWrongPasswordException>()));
    expect(store.unlocked, isFalse);

    await store.unlock('master-pass-1');
    expect(store.entries.single.password, 'ghp_secret_123');
  });

  test('更新、删除与备份恢复后仍要原主密码', () async {
    final VaultStore store = VaultStore.instance;
    await store.createVault('master-pass-1', iterations: 1000);
    final String id = await store.addEntry(title: '邮箱', username: 'a@b.c', password: 'mail-pass');
    await store.updateEntry(store.entryById(id)!.copyWith(title: '邮箱（主）', password: 'new-mail-pass'));
    expect(store.entries.single.title, '邮箱（主）');
    expect(store.entries.single.password, 'new-mail-pass');

    final String backup = store.backupJson();
    expect(backup, isNot(contains('new-mail-pass')));
    expect(backup, contains('"iterations":1000'));

    store.lock();
    await store.restoreFromJson(backup);
    expect(store.unlocked, isFalse);
    await expectLater(store.unlock('wrong-pass'), throwsA(isA<VaultWrongPasswordException>()));
    await store.unlock('master-pass-1');
    expect(store.entries.single.password, 'new-mail-pass');

    await store.deleteEntry(id);
    expect(store.entries, isEmpty);
    expect(jsonDecode(store.backupJson())['items'], isEmpty);
  });
}
