import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../../i18n/app_language.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 保险箱的逐条加密：PBKDF2-HMAC-SHA256 派生一把解锁密钥，
/// 每条记录用独立的 96 位 nonce 走 AES-256-GCM。
///
/// 与全量备份的区别是密钥只派生一次、在解锁期间缓存；每条记录换 nonce，
/// 标题和标签留在盘上供列表使用，用户名 / 密码 / 备注全部在密文里。
class VaultCrypto {
  VaultCrypto._();

  static const int version = 1;
  static const int defaultIterations = 100000;
  static const int saltLength = 16;
  static const int nonceLength = 12;
  static const int keyLength = 32;
  static const int tagBits = 128;

  static const String _checkValue = 'xunji-vault-v1';
  static final Uint8List _aad = Uint8List.fromList(<int>[0x58, 0x4A, 0x56, 0x31]); // XJV1

  static String newSalt() => base64Encode(_randomBytes(saltLength, Random.secure()));

  static Uint8List deriveKey(String password, String salt, {int iterations = defaultIterations}) {
    if (password.isEmpty) {
      throw VaultCryptoException(VaultCryptoError.emptyPassword, _s('主密码不能为空', 'Master password cannot be empty'));
    }
    if (iterations < 1000 || iterations > 1000000) {
      throw VaultCryptoException(VaultCryptoError.malformed, _s('迭代次数不合理', 'Unsupported iteration count'));
    }
    final Uint8List saltBytes = _decodeSalt(salt);
    final PBKDF2KeyDerivator derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(saltBytes, iterations, keyLength));
    return derivator.process(Uint8List.fromList(utf8.encode(password)));
  }

  /// 加密一段明文，返回 `base64(nonce + ciphertext + tag)`。
  static String encryptText(String plain, Uint8List key) {
    final Uint8List nonce = _randomBytes(nonceLength, Random.secure());
    final GCMBlockCipher cipher = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), tagBits, nonce, _aad));
    final Uint8List encrypted = cipher.process(Uint8List.fromList(utf8.encode(plain)));
    final Uint8List packed = Uint8List(nonceLength + encrypted.length);
    packed.setRange(0, nonceLength, nonce);
    packed.setRange(nonceLength, packed.length, encrypted);
    return base64Encode(packed);
  }

  static String decryptText(String payload, Uint8List key) {
    final Uint8List packed;
    try {
      packed = base64Decode(payload);
    } catch (_) {
      throw VaultCryptoException(VaultCryptoError.malformed, _s('记录格式坏了', 'The record format is broken'));
    }
    if (packed.length < nonceLength + tagBits ~/ 8) {
      throw VaultCryptoException(VaultCryptoError.malformed, _s('记录不完整', 'The record is incomplete'));
    }
    final Uint8List nonce = Uint8List.sublistView(packed, 0, nonceLength);
    final Uint8List cipherText = Uint8List.sublistView(packed, nonceLength);
    final GCMBlockCipher cipher = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), tagBits, nonce, _aad));
    try {
      final Uint8List plain = cipher.process(cipherText);
      return utf8.decode(plain);
    } on InvalidCipherTextException {
      throw VaultCryptoException(
        VaultCryptoError.wrongKeyOrCorrupt,
        _s('主密码不对，或者记录被改坏了', 'Wrong master password, or the record has been corrupted'),
      );
    } catch (_) {
      throw VaultCryptoException(
        VaultCryptoError.wrongKeyOrCorrupt,
        _s('主密码不对，或者记录被改坏了', 'Wrong master password, or the record has been corrupted'),
      );
    }
  }

  /// 主密码校验块：用同一把密钥加密固定串，解锁时解出来比对。
  static String makeVerifier(Uint8List key) => encryptText(_checkValue, key);

  static bool matchesVerifier(String verifier, Uint8List key) {
    try {
      return decryptText(verifier, key) == _checkValue;
    } on VaultCryptoException {
      return false;
    }
  }

  static Uint8List _decodeSalt(String salt) {
    try {
      final Uint8List bytes = base64Decode(salt);
      if (bytes.length != saltLength) {
        throw VaultCryptoException(VaultCryptoError.malformed, _s('salt 长度不对', 'The salt has the wrong length'));
      }
      return bytes;
    } on VaultCryptoException {
      rethrow;
    } catch (_) {
      throw VaultCryptoException(VaultCryptoError.malformed, _s('salt 读不出来', 'The salt cannot be read'));
    }
  }

  static Uint8List _randomBytes(int length, Random random) {
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }
}

enum VaultCryptoError { emptyPassword, malformed, wrongKeyOrCorrupt }

class VaultCryptoException implements Exception {
  const VaultCryptoException(this.code, this.message);

  final VaultCryptoError code;
  final String message;

  @override
  String toString() => message;
}
