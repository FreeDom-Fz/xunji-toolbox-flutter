import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:studyapp/backup/backup_crypto.dart';

/// 生成一份 manifest v1 的旧格式备份，用来验证新版本的迁移链路。
///
/// 用法：`dart run tool/make_legacy_backup.dart <输出路径>`
/// 默认写到当前目录的 `build40_legacy_v1.xbk`，口令固定为 `legacy123`。
void main(List<String> args) {
  final String output = args.isNotEmpty ? args.first : 'build40_legacy_v1.xbk';
  final Map<String, Object?> manifest = <String, Object?>{
    'schema': 'xunji-full-backup',
    'version': 1,
    'app': '寻烬工具箱',
    'createdAt': '2026-11-14T09:00:00.000',
    'prefs': <String, Object?>{
      'ledger_data_v1': <String, Object?>{
        't': 's',
        'v': jsonEncode(<String, Object?>{
          'entries': <Map<String, Object?>>[
            <String, Object?>{'id': 'legacy-l1', 'amountCents': 1200, 'note': '旧版第一笔'},
            <String, Object?>{'id': 'legacy-l2', 'amountCents': 3400, 'note': '旧版第二笔'},
          ],
        }),
      },
      'mistake_book_v1': <String, Object?>{
        't': 's',
        'v': jsonEncode(<String, Object?>{
          'items': <Map<String, Object?>>[
            <String, Object?>{'id': 'legacy-m1', 'title': '旧版错题'},
          ],
        }),
      },
      'trees': <String, Object?>{
        't': 's',
        'v': jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'id': 'legacy-tree',
            'name': '旧版认知树',
            'nodes': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'legacy-n1',
                'type': 'file',
                'title': '带旧图片的节点',
                'content':
                    '#xunji:doc:2:${jsonEncode(<String, Object?>{
                      'b': <Map<String, Object?>>[
                        <String, Object?>{'t': 'i', 'p': '/sdcard/old/notes/legacy-note.jpg'},
                      ],
                    })}',
                'children': <Object?>[],
              },
            ],
          },
        ]),
      },
      'theme_mode': <String, Object?>{'t': 's', 'v': 'dark'},
    },
    'notes': <Map<String, Object?>>[
      <String, Object?>{'name': 'legacy-note.jpg'},
    ],
    'mistakes': <Object?>[],
    'counts': <String, int>{'错题本': 1, '账本': 2, '工时': 0, '专注': 0, '体重训练': 0, '便签': 0, '认知树': 1, '倒计时': 0, '计算器': 0},
    'missingNoteImages': 0,
  };

  final Archive archive = Archive();
  final List<int> manifestBytes = utf8.encode(jsonEncode(manifest));
  archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));
  final List<int> image = <int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46];
  archive.addFile(ArchiveFile('notes/legacy-note.jpg', image.length, image));

  final List<int>? zip = ZipEncoder().encode(archive);
  if (zip == null || zip.isEmpty) {
    throw StateError('zip encode failed');
  }
  final Uint8List encrypted = BackupCrypto.encrypt(Uint8List.fromList(zip), password: 'legacy123', iterations: 10000);
  final File file = File(output);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(encrypted, flush: true);
  stdout.writeln('已生成 v1 旧格式备份：${file.path}（${encrypted.length} B，口令 legacy123）');
}
