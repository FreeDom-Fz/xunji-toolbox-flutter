import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyapp/hash_tool/engine/hash_engine.dart';

void main() {
  test('文本摘要对标准向量', () {
    expect(HashEngine.hashText('abc', HashAlgorithm.md5), '900150983cd24fb0d6963f7d28e17f72');
    expect(HashEngine.hashText('abc', HashAlgorithm.sha1), 'a9993e364706816aba3e25717850c26c9cd0d89d');
    expect(
      HashEngine.hashText('abc', HashAlgorithm.sha256),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      HashEngine.hashText('abc', HashAlgorithm.sha512),
      'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
      '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
    );
  });

  test('期望值去掉空格、忽略大小写', () {
    expect(HashEngine.normalizeExpected(' BA78 16BF\n8F01 '), 'ba7816bf8f01');
    expect(HashEngine.matches('BA7816BF8F01CFEA', 'ba7816bf8f01cfea'), isTrue);
    expect(HashEngine.matches('  ', 'ba7816bf8f01cfea'), isFalse);
    expect(HashEngine.matches('ba7816bf8f01cfeb', 'ba7816bf8f01cfea'), isFalse);
  });

  test('文件按块读出的摘要与整块一致，进度能到文件末尾', () async {
    final Directory dir = await Directory.systemTemp.createTemp('xunji_hash_');
    try {
      final File file = File('${dir.path}${Platform.pathSeparator}blob.bin');
      final List<int> bytes = <int>[for (int i = 0; i < 200 * 1024; i++) (i * 31 + 7) % 251];
      await file.writeAsBytes(bytes, flush: true);

      int lastRead = 0;
      int lastTotal = 0;
      final String streamed = await HashEngine.hashFile(
        file,
        HashAlgorithm.sha256,
        onProgress: (int read, int total) {
          lastRead = read;
          lastTotal = total;
        },
      );
      expect(streamed, HashEngine.hashBytes(bytes, HashAlgorithm.sha256));
      expect(lastRead, bytes.length);
      expect(lastTotal, bytes.length);
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('取消后抛取消异常，不返回半截摘要', () async {
    final Directory dir = await Directory.systemTemp.createTemp('xunji_hash_cancel_');
    try {
      final File file = File('${dir.path}${Platform.pathSeparator}blob.bin');
      await file.writeAsBytes(List<int>.filled(1024 * 1024, 9), flush: true);
      await expectLater(
        HashEngine.hashFile(file, HashAlgorithm.sha512, isCancelled: () => true),
        throwsA(isA<HashCancelledException>()),
      );
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
