import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studyapp/backup/backup_crypto.dart';
import 'package:studyapp/backup/backup_modules.dart';
import 'package:studyapp/backup/backup_service.dart';
import 'package:studyapp/backup/backup_snapshot.dart';
import 'package:studyapp/memo/data/memo_crypto.dart';

const int _ledgerCount = 5000;
const int _mistakeCount = 2000;
const int _workCount = 1200;
const int _focusCount = 1500;
const int _fitCount = 1200;
const int _memoCount = 500;
const int _treeNodeCount = 2000;
const int _countdownCount = 800;
const int _taxCount = 1200;
const int _noteImageCount = 400;
const int _mistakeImageCount = 200;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('大规模往返：九模块接近上限的数据与 600 张图片不丢字节', () async {
    final Stopwatch watch = Stopwatch()..start();
    final Directory root = await Directory.systemTemp.createTemp('xunji_large_backup_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}notes')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistakes')..createSync(recursive: true);

    final Map<String, List<int>> noteBytes = <String, List<int>>{};
    for (var i = 0; i < _noteImageCount; i++) {
      final String name = 'a${_three(i)}.jpg';
      final List<int> bytes = _imageBytes(i, 2048);
      noteBytes[name] = bytes;
      File('${notes.path}${Platform.pathSeparator}$name').writeAsBytesSync(bytes);
    }
    final Map<String, List<int>> mistakeBytes = <String, List<int>>{};
    for (var i = 0; i < _mistakeImageCount; i++) {
      final String name = 'm${_three(i)}.jpg';
      final List<int> bytes = _imageBytes(i + 777, 1536);
      mistakeBytes[name] = bytes;
      File('${mistakes.path}${Platform.pathSeparator}$name').writeAsBytesSync(bytes);
    }

    final String memoKey = MemoCrypto.newKeyBase64();
    final String ledger = jsonEncode(<String, Object?>{
      'entries': <Map<String, Object?>>[
        for (var i = 0; i < _ledgerCount; i++)
          <String, Object?>{
            'id': 'l$i',
            'amountCents': 100 + i % 9900,
            'category': '餐饮',
            'note': '第 $i 笔流水，商户名与备注占一些字节',
            'date': '2026-10-${(i % 28 + 1).toString().padLeft(2, '0')}',
          },
      ],
    });
    final String mistake = jsonEncode(<String, Object?>{
      'version': 1,
      'items': <Map<String, Object?>>[
        for (var i = 0; i < _mistakeCount; i++)
          <String, Object?>{
            'id': 'm$i',
            'title': '错题 $i：函数与导数综合',
            'subject': '数学',
            'chapter': '函数',
            'wrongCount': i % 6,
            'createdAt': '2026-10-01T08:00:00.000',
          },
      ],
      'reviewLog': <Map<String, Object?>>[
        for (var i = 0; i < 4000; i++)
          <String, Object?>{
            'id': 'r$i',
            'mistakeId': 'm${i % _mistakeCount}',
            'at': '2026-10-10T09:00:00.000',
            'result': 'again',
          },
      ],
    });
    final String work = jsonEncode(<String, Object?>{
      'shifts': <Map<String, Object?>>[
        for (var i = 0; i < _workCount; i++)
          <String, Object?>{
            'id': 'w$i',
            'startedAt': '2026-10-01T08:00:00.000',
            'endedAt': '2026-10-01T18:00:00.000',
            'hourlyCents': 1600,
            'note': '班次 $i',
          },
      ],
    });
    final String focus = jsonEncode(<String, Object?>{
      'sessions': <Map<String, Object?>>[
        for (var i = 0; i < _focusCount; i++)
          <String, Object?>{'id': 'f$i', 'minutes': 25, 'startedAt': '2026-10-01T19:00:00.000', 'tag': '数学'},
      ],
    });
    final String fit = jsonEncode(<String, Object?>{
      'weights': <Map<String, Object?>>[
        for (var i = 0; i < _fitCount; i++)
          <String, Object?>{'id': 'wt$i', 'kg': 62.5 + i % 10 / 10, 'at': '2026-10-01T07:00:00.000'},
      ],
      'workouts': <Map<String, Object?>>[
        for (var i = 0; i < _fitCount; i++)
          <String, Object?>{'id': 'wo$i', 'kind': '跑步', 'minutes': 30, 'at': '2026-10-01T20:00:00.000'},
      ],
    });
    final String memoCipher = MemoCrypto.encrypt(
      jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          for (var i = 0; i < _memoCount; i++)
            <String, Object?>{'id': 'memo$i', 'title': '便签 $i', 'body': '正文占位，长度接近真实便签，用来测试加密后整体体积'},
        ],
      }),
      memoKey,
    );
    final String trees = jsonEncode(<Map<String, Object?>>[
      <String, Object?>{
        'id': 'tree1',
        'name': '大规模认知树',
        'nodes': <Map<String, Object?>>[
          for (var i = 0; i < _treeNodeCount; i++)
            <String, Object?>{
              'id': 'n$i',
              'type': 'file',
              'title': '节点 $i',
              'content': i % 20 == 0
                  ? '#xunji:doc:2:${jsonEncode(<String, Object?>{
                      'b': <Map<String, Object?>>[
                        <String, Object?>{'t': 'i', 'p': '${notes.path}${Platform.pathSeparator}a${_three(i ~/ 20)}.jpg'},
                      ],
                    })}'
                  : '节点 $i 的正文',
              'children': <Object?>[],
            },
        ],
      },
    ]);
    final String countdown = jsonEncode(<String, Object?>{
      'events': <Map<String, Object?>>[
        for (var i = 0; i < _countdownCount; i++)
          <String, Object?>{'id': 'c$i', 'title': '倒计时 $i', 'date': '2027-01-01'},
      ],
    });
    final String tax = jsonEncode(<Map<String, Object?>>[
      for (var i = 0; i < _taxCount; i++)
        <String, Object?>{'id': 'tax$i', 'kind': 'loan', 'amount': 100000, 'years': 20},
    ]);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'mistake_book_v1': mistake,
      'ledger_data_v1': ledger,
      'work_data_v1': work,
      'focus_data_v1': focus,
      'fit_data_v1': fit,
      'memo_key_v1': memoKey,
      'memo_enc_v1': memoCipher,
      'trees': trees,
      'default_tree_id': 'tree1',
      'countdown_data_v1': countdown,
      'tax_records_v1': tax,
      'theme_mode': 'dark',
      'theme_seed': 7,
    });

    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    expect(draft.counts['账本'], _ledgerCount);
    expect(draft.counts['错题本'], _mistakeCount);
    expect(draft.counts['工时'], _workCount);
    expect(draft.counts['专注'], _focusCount);
    expect(draft.counts['体重训练'], _fitCount * 2);
    expect(draft.counts['便签'], _memoCount);
    expect(draft.counts['认知树'], _treeNodeCount);
    expect(draft.counts['倒计时'], _countdownCount);
    expect(draft.counts['计算器'], _taxCount);
    expect(draft.noteImages.length, _noteImageCount);
    expect(draft.mistakeImages.length, _mistakeImageCount);
    expect(draft.missingNoteImages, 0);

    final Uint8List zip = draft.toZipBytes();
    final Uint8List encrypted = BackupCrypto.encrypt(
      zip,
      password: 'large-drill-pass',
      iterations: 10000,
      random: Random(19),
    );
    final File xbk = File('${root.path}${Platform.pathSeparator}large.xbk')..writeAsBytesSync(encrypted);
    final BackupSnapshot snapshot = await BackupService.open(path: xbk.path, password: 'large-drill-pass');

    expect(snapshot.sourceVersion, 2);
    expect(snapshot.formatVersion, 2);
    expect(snapshot.migrated, isFalse);
    expect(snapshot.moduleCounts['ledger'], _ledgerCount);
    expect(snapshot.moduleCounts['mistake'], _mistakeCount);
    expect(snapshot.counts['账本'], _ledgerCount);
    expect(snapshot.counts['错题本'], _mistakeCount);
    expect(snapshot.noteImages.length, _noteImageCount);
    expect(snapshot.mistakeImages.length, _mistakeImageCount);
    expect(encrypted.length, lessThan(64 * 1024 * 1024));
    expect(encrypted.length, greaterThan(zip.length));

    final Directory restoredNotes = Directory('${root.path}${Platform.pathSeparator}restored_notes')
      ..createSync(recursive: true);
    final Directory restoredMistakes = Directory('${root.path}${Platform.pathSeparator}restored_mistakes')
      ..createSync(recursive: true);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences restoredPrefs = await SharedPreferences.getInstance();

    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      noteImagesDir: restoredNotes.path,
      mistakeImagesDir: restoredMistakes.path,
      preferences: restoredPrefs,
    );

    expect(result.counts['账本'], _ledgerCount);
    expect(result.counts['错题本'], _mistakeCount);
    expect(result.imageCount, _noteImageCount + _mistakeImageCount);
    for (final String key in <String>[
      'mistake_book_v1',
      'ledger_data_v1',
      'work_data_v1',
      'focus_data_v1',
      'fit_data_v1',
      'memo_key_v1',
      'memo_enc_v1',
      'default_tree_id',
      'countdown_data_v1',
      'tax_records_v1',
      'theme_mode',
      'theme_seed',
    ]) {
      expect(restoredPrefs.get(key), draft.prefs[key]?['v'], reason: '恢复后 $key 不一致');
    }
    final String expectedTrees = _canonicalTrees((draft.prefs['trees'] as Map<String, dynamic>)['v'] as String);
    final String actualTrees = _canonicalTrees(restoredPrefs.getString('trees') ?? '');
    expect(actualTrees, expectedTrees, reason: '认知树只应改写图片路径');
    for (final MapEntry<String, List<int>> entry in noteBytes.entries) {
      expect(
        File('${restoredNotes.path}${Platform.pathSeparator}${entry.key}').readAsBytesSync(),
        entry.value,
        reason: '便签图片 ${entry.key} 字节不一致',
      );
    }
    for (final MapEntry<String, List<int>> entry in mistakeBytes.entries) {
      expect(
        File('${restoredMistakes.path}${Platform.pathSeparator}${entry.key}').readAsBytesSync(),
        entry.value,
        reason: '错题图片 ${entry.key} 字节不一致',
      );
    }

    watch.stop();
    debugPrint(
      '大规模演练：账本 $_ledgerCount 笔、错题 $_mistakeCount 道、图片 ${_noteImageCount + _mistakeImageCount} 张，'
      'manifest ${zip.length} B，加密后 ${encrypted.length} B，全程 ${watch.elapsedMilliseconds} ms',
    );
    expect(watch.elapsed.inSeconds, lessThan(120));

    await root.delete(recursive: true);
  });

  test('大规模旧格式：v1 清单的 5000 笔账本与 150 张图片能迁移后恢复', () async {
    final Directory root = await Directory.systemTemp.createTemp('xunji_large_v1_');
    final Directory notes = Directory('${root.path}${Platform.pathSeparator}notes')..createSync(recursive: true);
    final Directory mistakes = Directory('${root.path}${Platform.pathSeparator}mistakes')..createSync(recursive: true);
    for (var i = 0; i < 100; i++) {
      File('${notes.path}${Platform.pathSeparator}a${_three(i)}.jpg').writeAsBytesSync(_imageBytes(i, 1024));
    }
    for (var i = 0; i < 50; i++) {
      File('${mistakes.path}${Platform.pathSeparator}m${_three(i)}.jpg').writeAsBytesSync(_imageBytes(i + 99, 768));
    }

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Map<String, Object?>>[
          for (var i = 0; i < _ledgerCount; i++)
            <String, Object?>{'id': 'old-l$i', 'amountCents': 100 + i % 9900, 'note': '旧格式账本第 $i 笔，恢复后必须一笔不少'},
        ],
      }),
      'mistake_book_v1': jsonEncode(<String, Object?>{
        'items': <Map<String, Object?>>[
          for (var i = 0; i < _mistakeCount; i++) <String, Object?>{'id': 'old-m$i', 'title': '旧格式错题 $i'},
        ],
      }),
      'trees': jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'id': 'tree1',
          'name': '旧格式认知树',
          'nodes': <Map<String, Object?>>[
            for (var i = 0; i < _treeNodeCount; i++)
              <String, Object?>{
                'id': 'old-n$i',
                'type': 'file',
                'title': '旧节点 $i',
                'content': i % 20 == 0
                    ? '#xunji:doc:2:${jsonEncode(<String, Object?>{
                        'b': <Map<String, Object?>>[
                          <String, Object?>{'t': 'i', 'p': '${notes.path}${Platform.pathSeparator}a${_three(i ~/ 20)}.jpg'},
                        ],
                      })}'
                    : '旧节点 $i 的正文',
                'children': <Object?>[],
              },
          ],
        },
      ]),
      'countdown_data_v1': jsonEncode(<String, Object?>{
        'events': <Map<String, Object?>>[
          for (var i = 0; i < _countdownCount; i++) <String, Object?>{'id': 'old-c$i', 'title': '旧倒计时 $i'},
        ],
      }),
      'theme_mode': 'dark',
    });

    final BackupDraft draft = await buildBackupDraft(noteImagesDir: notes.path, mistakeImagesDir: mistakes.path);
    expect(draft.counts['账本'], _ledgerCount);
    expect(draft.counts['错题本'], _mistakeCount);
    expect(draft.counts['认知树'], _treeNodeCount);
    expect(draft.noteImages.length, 100);
    expect(draft.mistakeImages.length, 50);

    final Map<String, dynamic> manifest = draft.buildManifest();
    manifest['version'] = 1;
    manifest.remove('moduleCounts');
    manifest['counts'] = <String, int>{
      for (final BackupModule module in kBackupModules)
        if (module.countKey != null) module.countKey!: draft.counts[module.countKey] ?? 0,
    };
    final Uint8List v1Zip = _zipDraft(draft, manifest);
    final BackupSnapshot snapshot = BackupSnapshot.fromZipBytes(v1Zip);

    expect(snapshot.sourceVersion, 1);
    expect(snapshot.formatVersion, 2);
    expect(snapshot.migrated, isTrue);
    expect(snapshot.versionLabel, 'v1 → v2');
    expect(snapshot.moduleCounts['ledger'], _ledgerCount);
    expect(snapshot.moduleCounts['mistake'], _mistakeCount);
    expect(snapshot.counts['账本'], _ledgerCount);
    expect(snapshot.imageCount, 150);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'ledger_data_v1': jsonEncode(<String, Object?>{
        'entries': <Object?>[
          <String, Object?>{'id': 'current-l1'},
        ],
      }),
      'work_data_v1': jsonEncode(<String, Object?>{
        'shifts': <Object?>[
          <String, Object?>{'id': 'current-w1'},
        ],
      }),
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final BackupRestoreResult result = await BackupService.restore(
      snapshot,
      moduleIds: <String>{'ledger'},
      preferences: prefs,
    );

    final Object? restored = jsonDecode(prefs.getString('ledger_data_v1') ?? '');
    expect((restored as Map<String, Object?>)['entries'], hasLength(_ledgerCount));
    expect(_listCount(prefs.getString('work_data_v1'), 'shifts'), 1);
    expect(result.counts, <String, int>{'账本': _ledgerCount});

    await root.delete(recursive: true);
  });
}

String _three(int value) => value.toString().padLeft(3, '0');

Uint8List _zipDraft(BackupDraft draft, Map<String, dynamic> manifest) {
  final Archive archive = Archive();
  final List<int> manifestBytes = utf8.encode(jsonEncode(manifest));
  archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));
  for (final BackupArchiveImage image in draft.noteImages) {
    archive.addFile(ArchiveFile('notes/${image.name}', image.bytes.length, image.bytes));
  }
  for (final BackupArchiveImage image in draft.mistakeImages) {
    archive.addFile(ArchiveFile('mistakes/${image.name}', image.bytes.length, image.bytes));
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

/// 把认知树里图片的绝对路径换成文件名，再整体编码，用于比较除目录前缀外的内容。
String _canonicalTrees(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is! List) return raw;
  for (final Object? tree in decoded) {
    if (tree is Map) _canonicalNodes(tree['nodes']);
  }
  return jsonEncode(decoded);
}

void _canonicalNodes(Object? nodes) {
  if (nodes is! List) return;
  for (final Object? node in nodes) {
    if (node is! Map) continue;
    final Object? content = node['content'];
    if (content is String && content.startsWith('#xunji:doc:2:')) {
      const String prefix = '#xunji:doc:2:';
      final Object? doc = jsonDecode(content.substring(prefix.length));
      if (doc is Map) {
        final Object? blocks = doc['b'];
        if (blocks is List) {
          for (final Object? block in blocks) {
            if (block is Map && block['t'] == 'i') {
              final String path = (block['p'] as String?) ?? '';
              block['p'] = path.split(RegExp(r'[\\/]')).last;
            }
          }
        }
        node['content'] = '$prefix${jsonEncode(doc)}';
      }
    }
    _canonicalNodes(node['children']);
  }
}

List<int> _imageBytes(int seed, int length) {
  return <int>[for (var i = 0; i < length; i++) (seed * 31 + i * 7) & 0xFF];
}
