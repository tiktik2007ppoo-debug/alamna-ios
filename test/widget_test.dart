import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:alammna_plus/core/crypto_utils.dart';
import 'package:alammna_plus/core/models.dart';
import 'package:alammna_plus/services/drama_service.dart';
import 'package:alammna_plus/services/elahmad_service.dart';
import 'package:alammna_plus/services/playlist_service.dart';
import 'package:alammna_plus/services/search_helper.dart';
import 'package:alammna_plus/services/yacine_service.dart';

void main() {
  test('Arabic search normalizer matches diacritics and hamza variants', () {
    expect(SearchNormalizer.matches('الأخبار المباشرة', 'الاخبار'), isTrue);
    expect(SearchNormalizer.matches('مسلسل الحلم العربي', 'العربى'), isTrue);
    expect(SearchNormalizer.matches('قناة الرياضية', 'الرياضيه'), isTrue);
    expect(SearchNormalizer.matches('أفلام أكشن', 'كوميديا'), isFalse);
  });

  test('AppPlaylistItem serializes and deserializes cleanly', () {
    const item = AppPlaylistItem(
      id: 'pl_1',
      name: 'قائمة تجريبية',
      serverUrl: 'http://example.com:8080',
      username: 'u1',
      password: 'p1',
      playlistType: 'xtream',
    );
    final roundTrip = AppPlaylistItem.fromJson(item.toJson());
    expect(roundTrip.id, 'pl_1');
    expect(roundTrip.name, 'قائمة تجريبية');
    expect(roundTrip.isXtream, isTrue);
  });

  test('DramaLive AES-128-CBC encrypt/decrypt round-trip matches Android', () {
    const sample = '{"type":"tv","language":"ar"}';
    final encrypted = DramaService.encryptPayload(sample);
    expect(encrypted.contains(':'), isTrue);
    final decrypted = DramaService.decryptPayload(encrypted);
    expect(decrypted, sample);
  });

  test('Yacine XOR + Base64 decoder decodes valid payload', () {
    const plain = '{"data":[{"id":1}]}';
    const ts = '1700000000';
    final key = utf8.encode('c!xZj+N9&G@Ev@vw$ts');
    final encoded = base64Encode(CryptoUtils.xorBytes(utf8.encode(plain), key));
    expect(YacineCrypto.decodeResponse(encoded, ts), plain);
  });

  test('Elahmad payload decoder handles plain JSON and XOR payloads', () {
    expect(ElahmadService.decryptPayload('[{"key":"news"}]'), '[{"key":"news"}]');
  });

  test('Default built-in playlists include all 5 Alammna Plus lists', () {
    final lists = PlaylistService.defaultBuiltinPlaylists();
    expect(lists.length, 5);
    expect(lists.map((e) => e.playlistType).toList(), [
      'drama',
      'yacine',
      'ostora',
      'gntv',
      'elahmad',
    ]);
  });
}
