import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 全量备份的加密容器。
///
/// 文件结构是「固定头 + 一段 AES-GCM 密文」，不做任何明文元数据：
///
/// ```
/// magic      4 B   "XJBK"
/// version    1 B   1
/// kdf        1 B   1 = PBKDF2-HMAC-SHA256
/// iterations 4 B   大端
/// salt      16 B
/// nonce     12 B
/// ciphertext …     AES-256-GCM（含 16 B tag）
/// ```
///
/// 头部同时作为 GCM 的附加认证数据，改版本、改迭代次数、换 salt / nonce
/// 都会直接认证失败，不会静默解出一份错数据。
///
/// 口令不落盘、不做「找回」：忘记就只剩穷举。UI 必须把这件事写清楚。
class BackupCrypto {
  BackupCrypto._();

  static const int version = 1;
  static const int kdfPbkdf2HmacSha256 = 1;

  /// 100k 在手机上大约几百毫秒，够挡住随手猜，又不至于让导出卡死。
  static const int defaultIterations = 100000;

  static const int saltLength = 16;
  static const int nonceLength = 12;
  static const int keyLength = 32;
  static const int tagBits = 128;

  static const List<int> _magic = <int>[0x58, 0x4A, 0x42, 0x4B]; // XJBK
  static const int headerLength = 4 + 1 + 1 + 4 + saltLength + nonceLength;

  /// 明文 → 加密文件字节
  static Uint8List encrypt(
    Uint8List plain, {
    required String password,
    int iterations = defaultIterations,
    Random? random,
  }) {
    final String trimmed = password;
    if (trimmed.isEmpty) {
      throw BackupCryptoException(BackupCryptoError.emptyPassword, _s('口令不能为空', 'The password cannot be empty'));
    }
    final Random rnd = random ?? Random.secure();
    final Uint8List salt = _randomBytes(saltLength, rnd);
    final Uint8List nonce = _randomBytes(nonceLength, rnd);
    final Uint8List header = _buildHeader(iterations: iterations, salt: salt, nonce: nonce);
    final Uint8List key = _deriveKey(password: trimmed, salt: salt, iterations: iterations);
    final GCMBlockCipher cipher = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), tagBits, nonce, header));
    final Uint8List encrypted = cipher.process(plain);
    final Uint8List result = Uint8List(headerLength + encrypted.length);
    result.setRange(0, headerLength, header);
    result.setRange(headerLength, result.length, encrypted);
    return result;
  }

  /// 加密文件字节 → 明文；口令不对 / 文件被改 / 版本不认识都抛异常
  static Uint8List decrypt(Uint8List bytes, {required String password}) {
    if (password.isEmpty) {
      throw BackupCryptoException(BackupCryptoError.emptyPassword, _s('口令不能为空', 'The password cannot be empty'));
    }
    if (bytes.length < headerLength + tagBits ~/ 8) {
      throw BackupCryptoException(BackupCryptoError.malformed, _s('备份文件不完整', 'This backup file is incomplete'));
    }
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) {
        throw BackupCryptoException(BackupCryptoError.malformed, _s('这不是寻烬的全量备份文件', 'This is not an Xunji full backup file'));
      }
    }
    final int fileVersion = bytes[4];
    if (fileVersion != version) {
      throw BackupCryptoException(
        BackupCryptoError.unsupportedVersion,
        _s('这个备份是 version $fileVersion，当前版本只认 version $version', 'This backup is version $fileVersion; this build only reads version $version'),
      );
    }
    final int kdf = bytes[5];
    if (kdf != kdfPbkdf2HmacSha256) {
      throw BackupCryptoException(BackupCryptoError.unsupportedVersion, _s('不认识的密钥派生方式', 'Unknown key derivation method'));
    }
    final int iterations = _readUint32(bytes, 6);
    if (iterations < 10000 || iterations > 1000000) {
      throw BackupCryptoException(BackupCryptoError.malformed, _s('备份头里的迭代次数不合理', 'The iteration count in the backup header is out of range'));
    }
    final Uint8List salt = Uint8List.sublistView(bytes, 10, 10 + saltLength);
    final Uint8List nonce = Uint8List.sublistView(bytes, 10 + saltLength, headerLength);
    final Uint8List header = Uint8List.sublistView(bytes, 0, headerLength);
    final Uint8List cipherText = Uint8List.sublistView(bytes, headerLength);

    final Uint8List key = _deriveKey(password: password, salt: salt, iterations: iterations);
    final GCMBlockCipher cipher = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), tagBits, nonce, header));
    try {
      return cipher.process(cipherText);
    } on InvalidCipherTextException {
      throw BackupCryptoException(BackupCryptoError.wrongPasswordOrCorrupt, _s('口令不对，或者备份文件被改坏了', 'The password is wrong, or the backup file was altered'));
    } catch (_) {
      throw BackupCryptoException(BackupCryptoError.wrongPasswordOrCorrupt, _s('口令不对，或者备份文件被改坏了', 'The password is wrong, or the backup file was altered'));
    }
  }

  static Uint8List _buildHeader({required int iterations, required Uint8List salt, required Uint8List nonce}) {
    final Uint8List header = Uint8List(headerLength);
    header.setRange(0, 4, _magic);
    header[4] = version;
    header[5] = kdfPbkdf2HmacSha256;
    _writeUint32(header, 6, iterations);
    header.setRange(10, 10 + saltLength, salt);
    header.setRange(10 + saltLength, headerLength, nonce);
    return header;
  }

  static Uint8List _deriveKey({required String password, required Uint8List salt, required int iterations}) {
    final PBKDF2KeyDerivator derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, keyLength));
    return derivator.process(Uint8List.fromList(utf8.encode(password)));
  }

  static Uint8List _randomBytes(int length, Random random) {
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }

  static int _readUint32(Uint8List bytes, int offset) {
    return (bytes[offset] << 24) | (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3];
  }

  static void _writeUint32(Uint8List bytes, int offset, int value) {
    bytes[offset] = (value >> 24) & 0xFF;
    bytes[offset + 1] = (value >> 16) & 0xFF;
    bytes[offset + 2] = (value >> 8) & 0xFF;
    bytes[offset + 3] = value & 0xFF;
  }
}

enum BackupCryptoError { emptyPassword, malformed, unsupportedVersion, wrongPasswordOrCorrupt }

class BackupCryptoException implements Exception {
  const BackupCryptoException(this.code, this.message);

  final BackupCryptoError code;
  final String message;

  @override
  String toString() => message;
}
