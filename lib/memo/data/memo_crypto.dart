import 'dart:convert';
import 'dart:math';

import 'package:encrypt/encrypt.dart' as enc;

import '../../i18n/app_language.dart';

FormatException _fmt(String zh, String en) =>
    FormatException(LanguageStore.instance.isEnglish ? en : zh);

/// 便签数据的 AES 加密：整份 JSON 加密后再落盘
///
/// - 密钥是首启随机生成的 32 字节（AES-256），与密文一起放在本机
///   SharedPreferences 的不同键里；
/// - 每次加密随机 16 字节 IV（CBC 模式要求 IV 不可复用），IV 与密文一起存，
///   所以同一份内容两次加密结果不同；
/// - 密钥与密文同在本机 prefs 里，这层加密防的是「数据文件被单独抽走、被别的
///   程序顺手读走」，不是防拿到整机存储的攻击者 —— 需要更强保护的场景以后再
///   接 Android Keystore，不在这里假装它是更强的保护。
class MemoCrypto {
  MemoCrypto._();

  static const int keyLength = 32;

  /// 新密钥：32 字节随机 → base64
  static String newKeyBase64() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(
      keyLength,
      (_) => random.nextInt(256),
    );
    return base64Encode(bytes);
  }

  /// 明文 JSON → `{"v":1,"iv":"…","data":"…"}`
  static String encrypt(String plain, String keyBase64) {
    final enc.Key key = enc.Key.fromBase64(keyBase64);
    final enc.IV iv = enc.IV.fromSecureRandom(16);
    final enc.Encrypter encrypter = enc.Encrypter(
      enc.AES(key, mode: enc.AESMode.cbc),
    );
    final enc.Encrypted encrypted = encrypter.encrypt(plain, iv: iv);
    return jsonEncode(<String, Object?>{
      'v': 1,
      'iv': iv.base64,
      'data': encrypted.base64,
    });
  }

  /// 密文包 → 明文 JSON；密钥不对或数据被改坏时抛 FormatException
  static String decrypt(String payload, String keyBase64) {
    final Object? decoded = jsonDecode(payload);
    if (decoded is! Map) throw _fmt('加密数据格式不对', 'The encrypted data is malformed');
    final String ivText = (decoded['iv'] as String?) ?? '';
    final String dataText = (decoded['data'] as String?) ?? '';
    if (ivText.isEmpty || dataText.isEmpty) {
      throw _fmt('加密数据不完整', 'The encrypted data is incomplete');
    }
    final enc.Key key = enc.Key.fromBase64(keyBase64);
    final enc.Encrypter encrypter = enc.Encrypter(
      enc.AES(key, mode: enc.AESMode.cbc),
    );
    try {
      return encrypter.decrypt64(dataText, iv: enc.IV.fromBase64(ivText));
    } catch (error) {
      throw _fmt('解密失败：$error', 'Cannot decrypt the data: $error');
    }
  }
}
