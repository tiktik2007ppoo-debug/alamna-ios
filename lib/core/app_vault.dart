/// Central configuration vault ported from Android's `AppSecurityVault` /
/// `generateEncryptedVault` so every built-in provider uses the exact same
/// endpoints and protocol parameters.
class AppVault {
  AppVault._();

  static const Map<String, String> _values = {
    'CLOUDFLARE_BASE_URL': 'https://alammna.us.ci',
    'OSTORA_BASE_URL':
        'https://4if16snmumghp0i4cj4f82c2uhsxh55ptay3rsk03zl9vznzwg.sa050.shop/api/v6.2',
    'OSTORA_HEADER_ID': 'c0fc0d759097ebae',
    'DRAMA_BASE_URL':
        'http://main.backendcoreapi.com/api/live/livedrama/v13.0.0/',
    'DRAMA_FALLBACK_LIVE_URL':
        'http://live.publicdataroute.cc/api/live/livedrama/v13.0.0/',
    'DRAMA_FALLBACK_REDIRECT_URL':
        'http://redirect.publicdataroute.cc/redirect/',
    'GN_FIRESTORE_URL':
        'https://firestore.googleapis.com/v1/projects/api-genral/databases/(default)/documents/settings/app_v3_1',
    'GN_BLOGSPOT_URL': 'https://posta13.blogspot.com/p/httpsk8500.html',
    'GN_FALLBACK_HOST': 'https://koralive.lol',
    'GN_API_AES_SECRET': 'yNPSFW@;Au,!ir%2',
    'GN_AGHMOUR_XOR_KEY':
        '12hBSGGppKSN(6ZVGSZ0jsJZTQtvzdbzun43FVAZ873HHBDQZ9JQ365FA0_b',
    'GN_APP_SHA1': '29CA406BCB43A33B2FECBD228BDDC7A1E11E772D',
    'GN_APP_PKG': 'com.genraltvpro.app',
    'GN_YACINE_XOR_PREFIX': 'c!xZj+N9&G@Ev@vw',
    'GN_BRIGHTCOVE_EDGE_PREFIX':
        'https://edge.api.brightcove.com/playback/v1/accounts/6057955906001/videos/ref%3A',
    'ELAHMAD_API_BASE_URL':
        'https://new.elahmad.lol/aghmdev/elahmad_tv/v3/0/api/',
    'ELAHMAD_FALLBACK_URL':
        'https://elahmad-tv.com/aghmdev/elahmad_tv/v3/0/api/',
    'ELAHMAD_CERT_SHA1': 'E404353443FB03A54702D53E2C7563D791D92559',
    'ELAHMAD_PKG_NAME': 'com.elahmad.player',
    'ELAHMAD_APK_SIZE': '47450568',
    'ELAHMAD_KEY_LEGACY': 'DGfgrtYrhFGHRyG_GyujFGE_RRT',
    'ELAHMAD_KEY_LXD0': 'nzawy2u4ytrlytflnwux',
    'AYMAN_API_BASE_URL': 'https://aymantvapp.xyz/aghmourdev/aymane/api',
    'AYMAN_CERT_SHA1': '8B386198FC463C122BACDBEBBF8AE906C99A3B37',
    'AYMAN_PKG_NAME': 'com.tv.aymane.app',
    'AYMAN_XOR_KEY': '8hhsgv653ST,LSKys78HSBQYTZJm.jiz',
    'AGHMDEV_API_UA': 'WINDROID_MOVIES_API V1.0, Android',
    'AGHMDEV_REFERER': 'https://th3pr0andro.blogspot.com',
    'YACINE_DEFAULT_HOST': 'https://def90.ycnapi.com',
    'FIREBASE_DB_URL': 'https://max-pro-d00ef-default-rtdb.firebaseio.com',
    'WECIMA_API_URL': 'https://wecima.bar/api.php',
    'WECIMA_APP_KEY': 'sv_x9k2m7p4q8n3r6t1w5y0z',
  };

  static String get(String key) => _values[key] ?? '';
}
