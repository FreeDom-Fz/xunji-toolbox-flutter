import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/backup/backup_crypto.dart';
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

    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(draft.toZipBytes());
    expect(snapshot.counts['便签'], 2);
    expect(snapshot.noteImages.length, 2);
    expect(snapshot.mistakeImages.length, 1);

    final Directory newNotes = Directory('${root.path}${Platform.pathSeparator}note_images_new')
      ..createSync(recursive: true);
    final Directory newMistakes = Directory('${root.path}${Platform.pathSeparator}mistake_images_new')
      ..createSync(recursive: true);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await BackupService.restore(
      snapshot,
      noteImagesDir: newNotes.path,
      mistakeImagesDir: newMistakes.path,
      preferences: prefs,
    );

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
    final BackupSnapshot opened = await BackupService.open(path: file.path, password: 'backup-pass-1');
    expect(opened.imageCount, 0);
    expect(opened.counts['错题本'], 0);
  });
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
