import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';

/// Pure-Dart port of Yacine TV crypto & response decoder (`YacineCrypto`).
/// Kept available for legacy compatibility; List 2 primarily uses `AymanService`.
class YacineCrypto {
  YacineCrypto._();

  static const String _apiKey = 'c!xZj+N9&G@Ev@vw';

  static String? decodeResponse(String rawBody, String timestampHeader) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) return trimmed;
    try {
      final decoded = CryptoUtils.safeBase64Decode(trimmed);
      final keyBytes = utf8.encode('$_apiKey$timestampHeader');
      final out = CryptoUtils.xorBytes(decoded, keyBytes);
      return utf8.decode(out);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> fetchDecodedJson(String path) async {
    final host = AppVault.get('YACINE_DEFAULT_HOST');
    final ts = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final url = '${host.endsWith('/') ? host.substring(0, host.length - 1) : host}/${path.replaceFirst(RegExp(r'^/+'), '')}';
    try {
      final res = await http.get(
        Uri.parse(url),
        headers: const {'User-Agent': 'okhttp/4.12.0'},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final tHdr = res.headers['t'] ?? ts;
      final dec = decodeResponse(utf8.decode(res.bodyBytes), tHdr);
      if (dec == null) return null;
      final json = jsonDecode(dec);
      return json is Map<String, dynamic> ? json : null;
    } catch (_) {
      return null;
    }
  }
}
