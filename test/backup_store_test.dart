import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/backup/backup_store.dart';

void main() {
  test('本机留档：手动备份只留最近 5 份，恢复前快照只留最近 3 份', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_store_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime base = DateTime(2026, 11, 14, 5, 0, 0);

    for (var i = 0; i < 7; i++) {
      await BackupStore.save(
        Uint8List.fromList(<int>[i]),
        createdAt: base.add(Duration(minutes: i)),
        auto: false,
        root: root,
      );
    }

    List<StoredBackup> items = await BackupStore.list(root: root);
    expect(items.where((StoredBackup item) => !item.auto).length, BackupStore.manualKeep);
    expect(items.first.createdAt, base.add(const Duration(minutes: 6)));
    expect(items.every((StoredBackup item) => !item.auto), isTrue);

    for (var i = 0; i < 5; i++) {
      await BackupStore.save(
        Uint8List.fromList(<int>[10 + i]),
        createdAt: base.add(Duration(minutes: 20 + i)),
        auto: true,
        root: root,
      );
    }

    items = await BackupStore.list(root: root);
    expect(items.where((StoredBackup item) => item.auto).length, BackupStore.autoKeep);
    expect(items.where((StoredBackup item) => !item.auto).length, BackupStore.manualKeep);
    expect(items.length, BackupStore.manualKeep + BackupStore.autoKeep);
    expect(items.first.auto, isTrue);
    expect(items.first.createdAt, base.add(const Duration(minutes: 24)));
    expect(items.first.kindLabel, '恢复前快照');

    final List<String> files = root
        .listSync()
        .whereType<File>()
        .map((File file) => file.path.split(RegExp(r'[\\/]')).last)
        .toList();
    expect(files.length, BackupStore.manualKeep + BackupStore.autoKeep);
  });

  test('同一秒内重复留档不会互相覆盖，删除只删指定的一份', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_store_unique_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime at = DateTime(2026, 11, 14, 5, 11, 0);

    final StoredBackup first = await BackupStore.save(
      Uint8List.fromList(<int>[1, 2, 3]),
      createdAt: at,
      auto: false,
      root: root,
    );
    final StoredBackup second = await BackupStore.save(
      Uint8List.fromList(<int>[4, 5]),
      createdAt: at,
      auto: false,
      root: root,
    );

    expect(first.name, isNot(second.name));
    expect(second.name, endsWith('-2.xbk'));
    expect(parseStoredBackupTime(second.name), at);

    await BackupStore.delete(first);
    final List<StoredBackup> items = await BackupStore.list(root: root);
    expect(items.length, 1);
    expect(items.single.name, second.name);
    expect(File(second.path).readAsBytesSync(), <int>[4, 5]);
  });

  test('同一秒连续快照：后写的不被清理掉，保留 3 份时留最新的三份', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_store_serial_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime at = DateTime(2026, 11, 14, 6, 23, 42);
    final List<StoredBackup> saved = <StoredBackup>[];
    for (var i = 0; i < 4; i++) {
      saved.add(
        await BackupStore.save(
          Uint8List.fromList(<int>[20 + i]),
          createdAt: at,
          auto: true,
          root: root,
          // 模拟「恢复本机快照」：第 4 份先写不清理，避免删掉正在恢复的源文件。
          pruneNow: i < 3,
        ),
      );
    }

    expect(saved[0].name, endsWith('.xbk'));
    expect(saved[1].name, endsWith('-2.xbk'));
    expect(saved[2].name, endsWith('-3.xbk'));
    expect(saved[3].name, endsWith('-4.xbk'));

    final List<StoredBackup> unpruned = await BackupStore.list(root: root, pruneFirst: false);
    expect(unpruned.length, 4);
    expect(File(saved[0].path).existsSync(), isTrue);

    final List<StoredBackup> pruned = await BackupStore.list(root: root);
    expect(pruned.length, BackupStore.autoKeep);
    expect(pruned.first.name, saved[3].name);
    expect(pruned.any((StoredBackup item) => item.name == saved[2].name), isTrue);
    expect(File(saved[0].path).existsSync(), isFalse);
    expect(File(saved[3].path).existsSync(), isTrue);
  });

  test('保留设置可写入，并按新份数清理；清空全部返回实际删除份数', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_policy_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime base = DateTime(2026, 11, 14, 7, 0, 0);

    for (var i = 0; i < 8; i++) {
      await BackupStore.save(
        Uint8List.fromList(<int>[i]),
        createdAt: base.add(Duration(minutes: i)),
        auto: false,
        root: root,
      );
    }
    expect((await BackupStore.list(root: root)).length, BackupStore.manualKeep);

    await BackupStore.writePolicy(root: root, manualKeep: 3, autoKeep: 2, totalLimitBytes: 100 * 1024 * 1024);
    final BackupRetention policy = await BackupStore.readPolicy(root: root);
    expect(policy.manualKeep, 3);
    expect(policy.autoKeep, 2);
    expect(policy.totalLimitMb, 100);

    List<StoredBackup> items = await BackupStore.list(root: root);
    expect(items.where((StoredBackup item) => !item.auto).length, 3);

    for (var i = 0; i < 4; i++) {
      await BackupStore.save(
        Uint8List.fromList(<int>[30 + i]),
        createdAt: base.add(Duration(minutes: 30 + i)),
        auto: true,
        root: root,
      );
    }
    items = await BackupStore.list(root: root);
    expect(items.where((StoredBackup item) => item.auto).length, 2);

    final int deleted = await BackupStore.clearAll(root: root);
    expect(deleted, 5);
    expect(await BackupStore.list(root: root), isEmpty);
  });

  test('锁定的备份跳过份数轮换，也跳过总容量清理', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_lock_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime base = DateTime(2026, 11, 14, 8, 0, 0);
    final Uint8List payload = Uint8List(600 * 1024);

    final StoredBackup first = await BackupStore.save(payload, createdAt: base, auto: false, root: root);
    final StoredBackup second = await BackupStore.save(
      payload,
      createdAt: base.add(const Duration(minutes: 1)),
      auto: false,
      root: root,
    );
    final StoredBackup third = await BackupStore.save(
      payload,
      createdAt: base.add(const Duration(minutes: 2)),
      auto: false,
      root: root,
    );
    await BackupStore.setLocked(third, true);

    final BackupRetention locked = await BackupStore.readPolicy(root: root);
    expect(locked.manualKeep, BackupStore.manualKeep);

    await BackupStore.writePolicy(root: root, manualKeep: 1, autoKeep: 3, totalLimitBytes: 1 * 1024 * 1024);

    final List<StoredBackup> items = await BackupStore.list(root: root);
    expect(items.length, 1);
    expect(items.single.name, third.name);
    expect(items.single.locked, isTrue);
    expect(File(third.path).existsSync(), isTrue);
    expect(File(first.path).existsSync(), isFalse);
    expect(File(second.path).existsSync(), isFalse);

    // 解锁后，下一轮清理会把它当普通项处理；清空全部则连锁定项一起删。
    await BackupStore.setLocked(third, false);
    expect((await BackupStore.list(root: root)).single.locked, isFalse);
    await BackupStore.setLocked(third, true);
    final int deleted = await BackupStore.clearAll(root: root);
    expect(deleted, 1);
    expect(await BackupStore.list(root: root), isEmpty);
  });

  test('总容量上限至少保留一份，避免单份超大时刚写入就被删', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_cap_');
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
    final DateTime base = DateTime(2026, 11, 14, 9, 0, 0);
    final StoredBackup only = await BackupStore.save(
      Uint8List(2 * 1024 * 1024),
      createdAt: base,
      auto: false,
      root: root,
    );

    await BackupStore.writePolicy(root: root, manualKeep: 1, autoKeep: 1, totalLimitBytes: 1 * 1024 * 1024);

    final List<StoredBackup> items = await BackupStore.list(root: root);
    expect(items.length, 1);
    expect(items.single.name, only.name);
    expect(File(only.path).existsSync(), isTrue);
  });
}
