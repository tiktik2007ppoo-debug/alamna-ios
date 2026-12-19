import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';

/// Pure-Dart crypto helpers (AES-128/256-CBC PKCS7, XOR, hex, tolerant Base64)
/// working identically on iOS, Android, macOS, Windows, and unit tests.
class CryptoUtils {
  CryptoUtils._();

  static Uint8List hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'\s+'), '');
    final len = clean.length;
    final out = Uint8List(len ~/ 2);
    for (var i = 0; i < len; i += 2) {
      out[i ~/ 2] = int.parse(clean.substring(i, i + 2), radix: 16);
    }
    return out;
  }

  static String bytesToHexUpper(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write((b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase());
    }
    return sb.toString();
  }

  static String bytesToHexLower(List<int> bytes) =>
      bytesToHexUpper(bytes).toLowerCase();

  static Uint8List xorBytes(List<int> data, List<int> key) {
    if (key.isEmpty) return Uint8List.fromList(data);
    final out = Uint8List(data.length);
    for (var i = 0; i < data.length; i++) {
      out[i] = (data[i] ^ key[i % key.length]) & 0xFF;
    }
    return out;
  }

  static Uint8List safeBase64Decode(String input) {
    var s = input
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final mod = s.length % 4;
    if (mod == 2) {
      s += '==';
    } else if (mod == 3) {
      s += '=';
    } else if (mod == 1) {
      s += '===';
    }
    return Uint8List.fromList(base64Decode(s));
  }

  static Uint8List aesCbcEncrypt(
    Uint8List plainBytes,
    Uint8List keyBytes,
    Uint8List ivBytes,
  ) {
    final cipher = PaddedBlockCipherImpl(
      PKCS7Padding(),
      CBCBlockCipher(AESEngine()),
    );
    cipher.init(
      true,
      PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
        ParametersWithIV<KeyParameter>(KeyParameter(keyBytes), ivBytes),
        null,
      ),
    );
    return cipher.process(plainBytes);
  }

  static Uint8List aesCbcDecrypt(
    Uint8List cipherBytes,
    Uint8List keyBytes,
    Uint8List ivBytes,
  ) {
    final cipher = PaddedBlockCipherImpl(
      PKCS7Padding(),
      CBCBlockCipher(AESEngine()),
    );
    cipher.init(
      false,
      PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
        ParametersWithIV<KeyParameter>(KeyParameter(keyBytes), ivBytes),
        null,
      ),
    );
    return cipher.process(cipherBytes);
  }
}
