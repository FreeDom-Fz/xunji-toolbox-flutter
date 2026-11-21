import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

/// 哈希工具的计算层。文本直接算，文件按 64 KB 分块流式喂给摘要器，
/// 不把整份文件读进内存；取消时抛 [HashCancelledException]，页面按取消处理。
enum HashAlgorithm { md5, sha1, sha256, sha512 }

extension HashAlgorithmX on HashAlgorithm {
  String get label {
    switch (this) {
      case HashAlgorithm.md5:
        return 'MD5';
      case HashAlgorithm.sha1:
        return 'SHA-1';
      case HashAlgorithm.sha256:
        return 'SHA-256';
      case HashAlgorithm.sha512:
        return 'SHA-512';
    }
  }

  String get note {
    switch (this) {
      case HashAlgorithm.md5:
      case HashAlgorithm.sha1:
        return _en ? 'Integrity check only' : '仅用于完整性校验';
      case HashAlgorithm.sha256:
      case HashAlgorithm.sha512:
        return '';
    }
  }

  Hash get hash {
    switch (this) {
      case HashAlgorithm.md5:
        return md5;
      case HashAlgorithm.sha1:
        return sha1;
      case HashAlgorithm.sha256:
        return sha256;
      case HashAlgorithm.sha512:
        return sha512;
    }
  }
}

typedef HashProgress = void Function(int read, int total);

class HashEngine {
  HashEngine._();

  static String hashText(String text, HashAlgorithm algorithm) {
    return algorithm.hash.convert(utf8.encode(text)).toString();
  }

  static String hashBytes(List<int> bytes, HashAlgorithm algorithm) {
    return algorithm.hash.convert(bytes).toString();
  }

  /// 分块读文件。total 为 0 时进度按已读字节显示，页面自行处理。
  static Future<String> hashFile(
    File file,
    HashAlgorithm algorithm, {
    HashProgress? onProgress,
    bool Function()? isCancelled,
  }) async {
    final int total = await file.length();
    Digest? digest;
    final ByteConversionSink input = algorithm.hash.startChunkedConversion(
      ChunkedConversionSink<Digest>.withCallback((List<Digest> values) {
        if (values.isNotEmpty) digest = values.last;
      }),
    );
    int read = 0;
    try {
      await for (final List<int> chunk in file.openRead()) {
        if (isCancelled?.call() ?? false) {
          throw const HashCancelledException();
        }
        input.add(chunk);
        read += chunk.length;
        onProgress?.call(read, total);
      }
      input.close();
    } catch (_) {
      // 取消或读取失败时把 sink 关掉，避免摘要器留着半截状态
      try {
        input.close();
      } catch (_) {}
      rethrow;
    }
    final Digest? result = digest;
    if (result == null) throw HashException(_en ? 'No digest was produced' : '摘要计算没有结果');
    return result.bytes.map((int byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// 期望值去空格、统一小写；粘贴时带空格或大写都能对上。
  static String normalizeExpected(String raw) => raw.replaceAll(RegExp(r'\s+'), '').toLowerCase();

  static bool matches(String expected, String actual) {
    final String normalized = normalizeExpected(expected);
    return normalized.isNotEmpty && normalized == actual.toLowerCase();
  }
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class HashException implements Exception {
  const HashException(this.message);

  final String message;

  @override
  String toString() => message;
}

class HashCancelledException implements Exception {
  const HashCancelledException();

  @override
  String toString() => _en ? 'Cancelled' : '已取消';
}

/// Uint8List 在 isolate / 平台通道里偶尔以只读视图出现，这里只做类型收口。
Uint8List asBytes(List<int> bytes) => bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
