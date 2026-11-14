import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:studyapp/backup/backup_crypto.dart';

/// 生成一份接近 13.6 MB 的 v2 备份，用来在设备上复测大文件导出 / 解包。
///
/// 用法：`dart run tool/make_stress_backup.dart <输出路径>`
/// 口令固定为 `stress123`，内容为 693 张 20 KB 的随机图片。
void main(List<String> args) {
  final String output = args.isNotEmpty ? args.first : 'build40_stress_13mb.xbk';
  final Random random = Random(7);
  final Archive archive = Archive();
  final List<Map<String, Object?>> notes = <Map<String, Object?>>[];
  for (var i = 0; i < 693; i++) {
    final Uint8List bytes = Uint8List(20 * 1024);
    for (var j = 0; j < bytes.length; j++) {
      bytes[j] = random.nextInt(256);
    }
    final String name = 'stress_$i.jpg';
    notes.add(<String, Object?>{'name': name});
    archive.addFile(ArchiveFile('notes/$name', bytes.length, bytes));
  }

  final Map<String, Object?> manifest = <String, Object?>{
    'schema': 'xunji-full-backup',
    'version': 2,
    'app': '寻烬工具箱',
    'createdAt': '2026-11-14T19:00:00.000',
    'prefs': <String, Object?>{
      'theme_mode': <String, Object?>{'t': 's', 'v': 'dark'},
    },
    'notes': notes,
    'mistakes': <Object?>[],
    'moduleCounts': <String, int>{
      'mistake': 0,
      'ledger': 0,
      'work': 0,
      'focus': 0,
      'fit': 0,
      'memo': 693,
      'tree': 0,
      'countdown': 0,
      'tax': 0,
    },
    'missingNoteImages': 0,
  };
  final List<int> manifestBytes = utf8.encode(jsonEncode(manifest));
  archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));

  final List<int>? zip = ZipEncoder().encode(archive);
  if (zip == null || zip.isEmpty) throw StateError('zip encode failed');
  final Uint8List encrypted = BackupCrypto.encrypt(Uint8List.fromList(zip), password: 'stress123');
  final File file = File(output);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(encrypted, flush: true);
  stdout.writeln('已生成大备份：${file.path}（${encrypted.length} B，693 张图片，口令 stress123）');
}
