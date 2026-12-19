/// Unified models used by all 5 built-in live TV providers
/// (DramaLive, Ayman TV, Ostora, General TV, Elahmad).
class BuiltinCategory {
  final String id;
  final String name;
  final String logo;
  final String url;
  final String type;
  final bool isSubCategory;
  final bool isFolder;

  const BuiltinCategory({
    required this.id,
    required this.name,
    this.logo = '',
    this.url = '',
    this.type = 'cat',
    this.isSubCategory = false,
    this.isFolder = false,
  });
}

class BuiltinStreamSource {
  final String label;
  final String url;
  final Map<String, String> headers;
  final String? drmScheme;
  final String? drmLicense;

  const BuiltinStreamSource({
    required this.label,
    required this.url,
    this.headers = const {},
    this.drmScheme,
    this.drmLicense,
  });
}

class BuiltinChannel {
  final String id;
  final String name;
  final String logo;
  final String categoryId;
  final String? rawSource;
  final String? rawAgent;
  final List<BuiltinStreamSource> presetSources;

  const BuiltinChannel({
    required this.id,
    required this.name,
    this.logo = '',
    this.categoryId = '',
    this.rawSource,
    this.rawAgent,
    this.presetSources = const [],
  });
}

class BuiltinCategoryPage {
  final List<BuiltinCategory> subCategories;
  final List<BuiltinChannel> channels;

  const BuiltinCategoryPage({
    this.subCategories = const [],
    this.channels = const [],
  });
}

class BuiltinVodItem {
  final String id;
  final String name;
  final String poster;
  final String year;
  final String rating;
  final String genre;
  final String plot;
  final bool isSeries;
  final String source; // shoffree | wecima

  const BuiltinVodItem({
    required this.id,
    required this.name,
    this.poster = '',
    this.year = '',
    this.rating = '',
    this.genre = '',
    this.plot = '',
    this.isSeries = false,
    this.source = 'shoffree',
  });
}

class BuiltinVodEpisode {
  final String id;
  final String title;
  final int seasonNum;
  final int episodeNum;
  final String poster;

  const BuiltinVodEpisode({
    required this.id,
    required this.title,
    this.seasonNum = 1,
    this.episodeNum = 1,
    this.poster = '',
  });
}
