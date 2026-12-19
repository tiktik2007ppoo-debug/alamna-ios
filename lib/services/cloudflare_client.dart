import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import '../core/storage_service.dart';

/// Cross-platform Cloudflare Pages client matching the Android app's
/// `CloudflareApiClient` including transparent AES-256-GCM decryption,
/// ETag caching, and offline fallback.
class CloudflareClient {
  CloudflareClient._();

  static const String baseUrl = 'https://alammna.us.ci';
  static const int _xorMask = 0x7D;
  static const List<int> _maskedKeyBytes = [
    233, 85, 82, 20, 216, 97, 93, 83, 158, 1, 119, 213, 198, 36, 37, 162,
    80, 183, 201, 74, 243, 245, 184, 93, 113, 33, 141, 42, 124, 80, 122, 59,
  ];

  static final AesGcm _aesGcm = AesGcm.with256bits();

  static Uint8List _getMasterKeyBytes() {
    return Uint8List.fromList(
      _maskedKeyBytes.map((b) => (b ^ _xorMask) & 0xFF).toList(),
    );
  }

  static String buildUrl(String pathOrName) {
    final trimmed = pathOrName.trim();
    if (trimmed.toLowerCase().startsWith('http://') ||
        trimmed.toLowerCase().startsWith('https://')) {
      return trimmed;
    }
    return '$baseUrl/${trimmed.replaceFirst(RegExp(r'^/+'), '')}';
  }

  static String cleanContent(String input) {
    return input
        .replaceAll('\u2060', '')
        .replaceAll('\uFEFF', '')
        .replaceAll('\u200B', '')
        .trim();
  }

  /// Transparently decrypts `{ "nonce": "...", "data": "..." }` AES-256-GCM envelopes.
  static Future<String> decryptAes256Gcm(String input) async {
    final trimmed = cleanContent(input);
    if (!trimmed.startsWith('{') ||
        (!trimmed.contains('"nonce"') && !trimmed.contains('"data"'))) {
      return trimmed;
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return trimmed;

      final nonceB64 = (decoded['nonce'] ?? '').toString();
      final dataB64 = (decoded['data'] ?? '').toString();
      if (nonceB64.isEmpty || dataB64.isEmpty) return trimmed;

      final nonce = base64Decode(nonceB64.replaceAll(RegExp(r'\s+'), ''));
      final combined = base64Decode(dataB64.replaceAll(RegExp(r'\s+'), ''));
      if (combined.length <= 16) return trimmed;

      final cipherText = combined.sublist(0, combined.length - 16);
      final macBytes = combined.sublist(combined.length - 16);

      final secretKey = SecretKey(_getMasterKeyBytes());
      final secretBox = SecretBox(
        cipherText,
        nonce: nonce,
        mac: Mac(macBytes),
      );

      final plainBytes = await _aesGcm.decrypt(
        secretBox,
        secretKey: secretKey,
      );
      return cleanContent(utf8.decode(plainBytes));
    } catch (_) {
      return trimmed;
    }
  }

  static Future<String?> fetchFile(
    String pathOrName, {
    bool forceRefresh = false,
  }) async {
    final storage = StorageService.instance;
    final key = pathOrName.trim().split('/').last;
    final url = buildUrl(pathOrName);

    final headers = <String, String>{
      'User-Agent': 'AlammnaPlus/3.5.6 (Flutter)',
    };
    if (!forceRefresh) {
      final etag = await storage.getCachedCloudflareEtag(key);
      if (etag != null && etag.isNotEmpty) {
        headers['If-None-Match'] = etag;
      }
    }

    try {
      final res = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 304) {
        return await storage.getCachedCloudflareContent(key);
      }

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final rawBody = utf8.decode(res.bodyBytes);
        final decrypted = await decryptAes256Gcm(rawBody);
        await storage.cacheCloudflareFile(key, decrypted, res.headers['etag']);
        return decrypted;
      }
    } catch (_) {
      // Fallback to offline cache below
    }

    return await storage.getCachedCloudflareContent(key);
  }
}
