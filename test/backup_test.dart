import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/backup/backup_crypto.dart';
import 'package:studyapp/backup/backup_format.dart';
import 'package:studyapp/backup/backup_modules.dart';
import 'package:studyapp/backup/backup_service.dart';
import 'package:studyapp/backup/backup_snapshot.dart';
import 'package:studyapp/memo/data/memo_crypto.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('加密容器：同口令能解回原文，头部是固定结构', () {
    final Uint8List plain = Uint8List.fromList(utf8.encode('九个模块的数据都在这里'));
    final Uint8List encrypted = BackupCrypto.encrypt(plain, password: '正确口令-123', iterations: 10000, random: Random(7));

    expect(encrypted.sublist(0, 4), <int>[0x58, 0x4A, 0x42, 0x4B]);
    expect(encrypted.length, BackupCrypto.headerLength + plain.length + 16);
    expect(BackupCrypto.decrypt(encrypted, password: '正确口令-123'), plain);
  });

  test('加密容器：错口令和改过的密文都解不出来', () {
    final Uint8List plain = Uint8List.fromList(utf8.encode('secret'));
    final Uint8List encrypted = BackupCrypto.encrypt(plain, password: '口令A', iterations: 10000, random: Random(9));

    expect(
      () => BackupCrypto.decrypt(encrypted, password: '口令B'),
      throwsA(
        isA<BackupCryptoException>().having(
          (BackupCryptoException e) => e.code,
          'code',
          BackupCryptoError.wrongPasswordOrCorrupt,
        ),
      ),
    );

    final Uint8List tampered = Uint8List.fromList(encrypted);
    tampered[BackupCrypto.headerLength] ^= 0x01;
    expect(
      () => BackupCrypto.decrypt(tampered, password: '口令A'),
      throwsA(
        isA<BackupCryptoException>().having(
          (BackupCryptoException e) => e.code,
          'code',
          BackupCryptoError.wrongPasswordOrCorrupt,
        ),
      ),
    );
  });

  test('全量草稿：九个模块计数、图片都进包，恢复后路径跟着换', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_test_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}note_images')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistake_images')
      ..createSync(recursive: true);
    File('${notes.path}${Platform.pathSeparator}a.jpg').writeAsBytesSync(<int>[1, 2, 3, 4]);
    File('${notes.path}${Platform.pathSeparator}b.png').writeAsBytesSync(<int>[5, 6]);
    File('${mistakes.path}${Platform.pathSeparator}m1.jpg').writeAsBytesSync(<int>[7, 8, 9]);

    final String memoKey = MemoCrypto.newKeyBase64();
    final String memoCipher = MemoCrypto.encrypt(
      jsonEncode(<String, Object?>{
        'version': 1,
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'memo1'},
          <String, Object?>{'id': 'memo2'},
        ],
      }),
      memoKey,
    );

    SharedPreferences.setMockInitialValues(<String, Object>{
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'version': 1,
        'reminderOn': true,
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'mistake1'},
        ],
      }),
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'kind': 'ledger-backup',
        'entries': <Map<String, Object?>>[
          <String, Object?>{'id': 'l1'},
          <String, Object?>{'id': 'l2'},
        ],
      }),
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Map<String, Object?>>[
          <String, Object?>{'id': 'w1'},
        ],
      }),
      'focus_data_v1': jsonEncode(<String, Object?>{
        'sessions': <Map<String, Object?>>[
          <String, Object?>{'id': 'f1'},
        ],
      }),
      'fit_data_v1': jsonEncode(<String, Object?>{
        'weights': <Map<String, Object?>>[
          <String, Object?>{'id': 'fit1'},
        ],
        'workouts': <Map<String, Object?>>[
          <String, Object?>{'id': 'fit2'},
        ],
      }),
      'memo_key_v1': memoKey,
      'memo_enc_v1': memoCipher,
      'trees': jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'id': 'tree1',
          'name': '认知树',
          'nodes': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'n1',
              'type': 'file',
              'title': '带图的便签',
              'content':
                  '#xunji:doc:2:${jsonEncode(<String, Object?>{
                    'b': <Map<String, Object?>>[
                      <String, Object?>{'t': 'i', 'p': '${notes.path}${Platform.pathSeparator}a.jpg'},
                    ],
                  })}',
              'children': <Object?>[],
            },
          ],
        },
      ]),
      'countdown_data_v1': jsonEncode(<String, Object?>{
        'events': <Map<String, Object?>>[
          <String, Object?>{'id': 'c1'},
        ],
      }),
      'tax_records_v1': jsonEncode(<Map<String, Object?>>[
        <String, Object?>{'id': 't1'},
      ]),
      'theme_mode': 'dark',
    });

    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    expect(draft.counts['错题本'], 1);
    expect(draft.counts['账本'], 2);
    expect(draft.counts['工时'], 1);
    expect(draft.counts['专注'], 1);
    expect(draft.counts['体重训练'], 2);
    expect(draft.counts['便签'], 2);
    expect(draft.counts['认知树'], 1);
    expect(draft.counts['倒计时'], 1);
    expect(draft.counts['计算器'], 1);
    expect(draft.noteImages.length, 2);
    expect(draft.mistakeImages.length, 1);
    expect(draft.missingNoteImages, 0);

    final Map<String, dynamic> manifest = draft.buildManifest();
    expect(manifest['version'], 2);
    expect(manifest.containsKey('counts'), isFalse);
    expect((manifest['moduleCounts'] as Map<String, dynamic>)['ledger'], 2);
    expect((manifest['moduleCounts'] as Map<String, dynamic>)['mistake'], 1);

    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());
    expect(snapshot.counts['便签'], 2);
    expect(snapshot.sourceVersion, 2);
    expect(snapshot.migrated, isFalse);
    expect(snapshot.versionLabel, 'v2');
    expect(snapshot.noteImages.length, 2);
    expect(snapshot.mistakeImages.length, 1);

    final Directory newNotes = Directory('${root.path}${Platform.pathSeparator}note_images_new')
      ..createSync(recursive: true);
    final Directory newMistakes = Directory('${root.path}${Platform.pathSeparator}mistake_images_new')
      ..createSync(recursive: true);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<BackupProgress> progress = <BackupProgress>[];
    await BackupService.restore(
      snapshot,
      noteImagesDir: newNotes.path,
      mistakeImagesDir: newMistakes.path,
      preferences: prefs,
      onProgress: progress.add,
    );
    expect(progress.any((BackupProgress p) => p.stage == 'restoringImages' && p.total == 3), isTrue);
    expect(progress.any((BackupProgress p) => p.stage == 'restoringSettings'), isTrue);

    expect(File('${newNotes.path}${Platform.pathSeparator}a.jpg').readAsBytesSync(), <int>[1, 2, 3, 4]);
    expect(File('${newMistakes.path}${Platform.pathSeparator}m1.jpg').existsSync(), isTrue);
    final String trees = prefs.getString('trees') ?? '';
    final String restoredImagePath = _firstImagePath(trees);
    expect(restoredImagePath, '${newNotes.path}${Platform.pathSeparator}a.jpg');
    expect(prefs.getString('theme_mode'), 'dark');
  });

  test('全量文件：错口令打不开，正确口令能预览', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_backup_file_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}notes')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistakes')..createSync(recursive: true);
    SharedPreferences.setMockInitialValues(<String, Object>{'memo_key_v1': 'x'});
    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    final Uint8List encrypted = BackupCrypto.encrypt(
      draft.toZipBytes(),
      password: 'backup-pass-1',
      iterations: 10000,
      random: Random(11),
    );
    final File file = File('${root.path}${Platform.pathSeparator}backup.xbk')..writeAsBytesSync(encrypted);

    expect(() => BackupService.open(path: file.path, password: 'wrong-pass'), throwsA(isA<BackupCryptoException>()));
    final List<String> stages = <String>[];
    // Timer 不可跨 isolate 发送；用它模拟页面状态被闭包带进 isolate 的旧问题。
    final Timer unsendableGuard = Timer(const Duration(days: 1), () {});
    addTearDown(unsendableGuard.cancel);
    final BackupSnapshot opened = await BackupService.open(
      path: file.path,
      password: 'backup-pass-1',
      onProgress: (BackupProgress progress) {
        stages.add(progress.stage);
        unsendableGuard.cancel();
      },
    );
    expect(stages, containsAll(<String>['decrypting', 'unpacking', 'done']));
    expect(opened.imageCount, 0);
    expect(opened.counts['错题本'], 0);
  });

  test('选择性恢复：只写选中模块，未选模块保持本机现值', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_restore_scope_');
    final Directory backupNotes = Directory('${root.path}${Platform.pathSeparator}backup_notes')
      ..createSync(recursive: true);
    final Directory backupMistakes = Directory('${root.path}${Platform.pathSeparator}backup_mistakes')
      ..createSync(recursive: true);
    File('${backupNotes.path}${Platform.pathSeparator}a.jpg').writeAsBytesSync(<int>[1, 2, 3]);
    File('${backupMistakes.path}${Platform.pathSeparator}m1.jpg').writeAsBytesSync(<int>[4, 5]);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Map<String, Object?>>[
          <String, Object?>{'id': 'backup-l1'},
          <String, Object?>{'id': 'backup-l2'},
        ],
      }),
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'backup-m1'},
        ],
      }),
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Map<String, Object?>>[
          <String, Object?>{'id': 'backup-w1'},
        ],
      }),
      'theme_mode': 'dark',
    });
    final BackupDraft draft = await buildBackupDraft(
      noteImagesDir: backupNotes.path,
      mistakeImagesDir: backupMistakes.path,
    );
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());

    final Directory currentNotes = Directory('${root.path}${Platform.pathSeparator}current_notes')
      ..createSync(recursive: true);
    final Directory currentMistakes = Directory('${root.path}${Platform.pathSeparator}current_mistakes')
      ..createSync(recursive: true);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-l1'},
        ],
      }),
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-m1'},
          <String, Object?>{'id': 'current-m2'},
        ],
      }),
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-w1'},
        ],
      }),
      'theme_mode': 'light',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      moduleIds: <String>{'ledger'},
      noteImagesDir: currentNotes.path,
      mistakeImagesDir: currentMistakes.path,
      preferences: prefs,
    );

    expect(_listCount(prefs.getString('ledger_data_v1'), 'entries'), 2);
    expect(_listCount(prefs.getString('mistake_book_v1'), 'items'), 2);
    expect(_listCount(prefs.getString('work_data_v1'), 'shifts'), 1);
    expect(prefs.getString('theme_mode'), 'light');
    expect(File('${currentNotes.path}${Platform.pathSeparator}a.jpg').existsSync(), isFalse);
    expect(File('${currentMistakes.path}${Platform.pathSeparator}m1.jpg').existsSync(), isFalse);
    expect(result.modules, <String>{'ledger'});
    expect(result.imageCount, 0);
    expect(result.counts, <String, int>{'账本': 2});
  });

  test('选择性恢复：认知树与错题本只带各自的图片，便签与外观不动', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_restore_images_');
    final Directory backupNotes = Directory('${root.path}${Platform.pathSeparator}backup_notes')
      ..createSync(recursive: true);
    final Directory backupMistakes = Directory('${root.path}${Platform.pathSeparator}backup_mistakes')
      ..createSync(recursive: true);
    File('${backupNotes.path}${Platform.pathSeparator}a.jpg').writeAsBytesSync(<int>[1, 2, 3]);
    File('${backupMistakes.path}${Platform.pathSeparator}m1.jpg').writeAsBytesSync(<int>[4, 5]);
    final String backupImagePath = '${backupNotes.path}${Platform.pathSeparator}a.jpg';

    SharedPreferences.setMockInitialValues(<String, Object>{
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'backup-m1'},
        ],
      }),
      'trees': _treeWithImage(backupImagePath),
      'memo_enc_v1': 'backup-memo',
      'theme_mode': 'dark',
    });
    final BackupDraft draft = await buildBackupDraft(
      noteImagesDir: backupNotes.path,
      mistakeImagesDir: backupMistakes.path,
    );
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());

    final Directory currentNotes = Directory('${root.path}${Platform.pathSeparator}current_notes')
      ..createSync(recursive: true);
    final Directory currentMistakes = Directory('${root.path}${Platform.pathSeparator}current_mistakes')
      ..createSync(recursive: true);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-m1'},
          <String, Object?>{'id': 'current-m2'},
        ],
      }),
      'trees': _treeWithImage('${root.path}${Platform.pathSeparator}old${Platform.pathSeparator}a.jpg'),
      'memo_enc_v1': 'current-memo',
      'theme_mode': 'light',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      moduleIds: <String>{'tree', 'mistake'},
      noteImagesDir: currentNotes.path,
      mistakeImagesDir: currentMistakes.path,
      preferences: prefs,
    );

    expect(File('${currentNotes.path}${Platform.pathSeparator}a.jpg').existsSync(), isTrue);
    expect(File('${currentMistakes.path}${Platform.pathSeparator}m1.jpg').existsSync(), isTrue);
    expect(_firstImagePath(prefs.getString('trees') ?? ''), '${currentNotes.path}${Platform.pathSeparator}a.jpg');
    expect(_listCount(prefs.getString('mistake_book_v1'), 'items'), 1);
    expect(prefs.getString('memo_enc_v1'), 'current-memo');
    expect(prefs.getString('theme_mode'), 'light');
    expect(result.modules, <String>{'tree', 'mistake'});
    expect(result.imageCount, 2);
    expect(result.counts, <String, int>{'错题本': 1, '认知树': 1});
  });

  test('选择性恢复：备份里缺这一块时，勾选后清空本机这一块', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_restore_missing_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}notes')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistakes')..createSync(recursive: true);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Map<String, Object?>>[
          <String, Object?>{'id': 'backup-l1'},
          <String, Object?>{'id': 'backup-l2'},
        ],
      }),
    });
    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());

    SharedPreferences.setMockInitialValues(<String, Object>{
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-w1'},
        ],
      }),
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Map<String, Object?>>[
          <String, Object?>{'id': 'current-l1'},
        ],
      }),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      moduleIds: <String>{'work'},
      preferences: prefs,
    );

    expect(prefs.containsKey('work_data_v1'), isFalse);
    expect(_listCount(prefs.getString('ledger_data_v1'), 'entries'), 1);
    expect(result.modules, <String>{'work'});
    expect(result.counts, <String, int>{'工时': 0});
  });

  test('选择性恢复：失败时只回滚选中键，未选键不受影响', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_restore_rollback_');
    final Directory backupNotes = Directory('${root.path}${Platform.pathSeparator}backup_notes')
      ..createSync(recursive: true);
    final Directory backupMistakes = Directory('${root.path}${Platform.pathSeparator}backup_mistakes')
      ..createSync(recursive: true);
    File('${backupNotes.path}${Platform.pathSeparator}a.jpg').writeAsBytesSync(<int>[1, 2, 3]);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'trees': _treeWithImage('${backupNotes.path}${Platform.pathSeparator}a.jpg'),
      'theme_mode': 'dark',
    });
    final BackupDraft draft = await buildBackupDraft(
      noteImagesDir: backupNotes.path,
      mistakeImagesDir: backupMistakes.path,
    );
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());

    SharedPreferences.setMockInitialValues(<String, Object>{'trees': 'current-tree', 'theme_mode': 'light'});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final File badNotesDir = File('${root.path}${Platform.pathSeparator}not_a_directory')..writeAsStringSync('blocked');

    await expectLater(
      BackupService.restore(snapshot, moduleIds: <String>{'tree'}, noteImagesDir: badNotesDir.path, preferences: prefs),
      throwsA(isA<FileSystemException>()),
    );

    expect(prefs.getString('trees'), 'current-tree');
    expect(prefs.getString('theme_mode'), 'light');
  });

  test('选择性恢复：空选直接拒绝', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_restore_empty_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}notes')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistakes')..createSync(recursive: true);
    SharedPreferences.setMockInitialValues(<String, Object>{'memo_key_v1': 'x'});
    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());

    await expectLater(BackupService.restore(snapshot, moduleIds: <String>{}), throwsA(isA<BackupException>()));
  });

  test('格式迁移：v1 的中文标签计数读成 v2 模块 id，未知标签忽略', () {
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(
      _zipManifest(<String, Object?>{
        'schema': kBackupSchema,
        'version': 1,
        'createdAt': '2026-11-01T08:00:00.000',
        'prefs': <String, Object?>{
          'ledger_data_v1': <String, Object?>{
            't': 's',
            'v': jsonEncode(<String, Object?>{
              'entries': <Object?>[
                <String, Object?>{'id': 'l1'},
                <String, Object?>{'id': 'l2'},
              ],
            }),
          },
          'theme_mode': <String, Object?>{'t': 's', 'v': 'dark'},
        },
        'counts': <String, Object?>{'账本': 2, '错题本': 3, '不认识的模块': 9},
        'notes': <Object?>[],
        'mistakes': <Object?>[],
        'missingNoteImages': 0,
      }),
    );

    expect(snapshot.sourceVersion, 1);
    expect(snapshot.formatVersion, 2);
    expect(snapshot.migrated, isTrue);
    expect(snapshot.versionLabel, 'v1 → v2');
    expect(snapshot.moduleCounts['ledger'], 2);
    expect(snapshot.moduleCounts['mistake'], 3);
    expect(snapshot.moduleCounts.containsKey('unknown'), isFalse);
    expect(snapshot.counts['账本'], 2);
    expect(snapshot.counts['错题本'], 3);
    expect(snapshot.counts['便签'], 0);
  });

  test('格式迁移：v1 没有 counts 时按 prefs 重算，恢复仍能写回', () async {
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(
      _zipManifest(<String, Object?>{
        'schema': kBackupSchema,
        'version': 1,
        'createdAt': '2026-11-01T08:00:00.000',
        'prefs': <String, Object?>{
          'ledger_data_v1': <String, Object?>{
            't': 's',
            'v': jsonEncode(<String, Object?>{
              'entries': <Object?>[
                <String, Object?>{'id': 'l1'},
                <String, Object?>{'id': 'l2'},
              ],
            }),
          },
          'work_data_v1': <String, Object?>{
            't': 's',
            'v': jsonEncode(<String, Object?>{
              'shifts': <Object?>[
                <String, Object?>{'id': 'w1'},
              ],
            }),
          },
        },
        'notes': <Object?>[],
        'mistakes': <Object?>[],
      }),
    );

    expect(snapshot.moduleCounts, isEmpty);
    expect(snapshot.counts['账本'], 2);
    expect(snapshot.counts['工时'], 1);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Object?>[
          <String, Object?>{'id': 'old-l1'},
        ],
      }),
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Object?>[
          <String, Object?>{'id': 'old-w1'},
        ],
      }),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      moduleIds: <String>{'ledger'},
      preferences: prefs,
    );

    expect(_listCount(prefs.getString('ledger_data_v1'), 'entries'), 2);
    expect(_listCount(prefs.getString('work_data_v1'), 'shifts'), 1);
    expect(result.counts, <String, int>{'账本': 2});
  });

  test('格式迁移：未来版本明确拒绝，不按当前字段硬读', () {
    expect(
      () => BackupSnapshot.fromZipBytes(
        _zipManifest(<String, Object?>{
          'schema': kBackupSchema,
          'version': 3,
          'prefs': <String, Object?>{
            'theme_mode': <String, Object?>{'t': 's', 'v': 'dark'},
          },
        }),
      ),
      throwsA(isA<BackupException>().having((BackupException e) => e.message, 'message', contains('最高支持 v2'))),
    );
  });

  test('格式迁移：缺版本号直接拒绝', () {
    expect(
      () => BackupSnapshot.fromZipBytes(
        _zipManifest(<String, Object?>{
          'schema': kBackupSchema,
          'prefs': <String, Object?>{
            'theme_mode': <String, Object?>{'t': 's', 'v': 'dark'},
          },
        }),
      ),
      throwsA(isA<BackupException>().having((BackupException e) => e.message, 'message', contains('没有版本号'))),
    );
  });

  test('恢复范围覆盖全部备份键，且没有重复归属', () {
    final List<String> keys = <String>[
      for (final BackupModule module in kBackupModules)
        for (final String key in module.prefKeys) key,
    ];
    expect(keys.toSet().length, keys.length);
    expect(keys.toSet(), kBackupPrefKeys.toSet());
    expect(kAllBackupModuleIds.length, kBackupModules.length);
  });
}

Uint8List _zipManifest(Map<String, Object?> manifest, {Map<String, List<int>> files = const <String, List<int>>{}}) {
  final Archive archive = Archive();
  final List<int> manifestBytes = utf8.encode(jsonEncode(manifest));
  archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));
  for (final MapEntry<String, List<int>> entry in files.entries) {
    archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  final List<int>? encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('zip encode failed');
  return Uint8List.fromList(encoded);
}

int _listCount(String? raw, String field) {
  if (raw == null || raw.isEmpty) return 0;
  final Object? decoded = jsonDecode(raw);
  if (decoded is Map && decoded[field] is List) return (decoded[field] as List<Object?>).length;
  return 0;
}

String _treeWithImage(String imagePath) {
  return jsonEncode(<Map<String, Object?>>[
    <String, Object?>{
      'id': 'tree1',
      'name': '认知树',
      'nodes': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'n1',
          'type': 'file',
          'title': '带图的便签',
          'content':
              '#xunji:doc:2:${jsonEncode(<String, Object?>{
                'b': <Map<String, Object?>>[
                  <String, Object?>{'t': 'i', 'p': imagePath},
                ],
              })}',
          'children': <Object?>[],
        },
      ],
    },
  ]);
}

String _firstImagePath(String trees) {
  final Object? decoded = jsonDecode(trees);
  if (decoded is! List) return '';
  for (final Object? tree in decoded) {
    if (tree is! Map) continue;
    final Object? nodes = tree['nodes'];
    if (nodes is List) {
      for (final Object? node in nodes) {
        if (node is! Map) continue;
        final String content = (node['content'] as String?) ?? '';
        const String prefix = '#xunji:doc:2:';
        if (!content.startsWith(prefix)) continue;
        final Object? doc = jsonDecode(content.substring(prefix.length));
        if (doc is Map && doc['b'] is List) {
          for (final Object? block in doc['b'] as List<Object?>) {
            if (block is Map && block['t'] == 'i') return (block['p'] as String?) ?? '';
          }
        }
      }
    }
  }
  return '';
}
