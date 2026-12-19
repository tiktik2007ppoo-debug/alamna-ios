/// Normalizes Arabic & Latin text for forgiving instant search.
class SearchNormalizer {
  SearchNormalizer._();

  static final RegExp _diacritics = RegExp(r'[\u064B-\u065F\u0670\u0640]');

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(_diacritics, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[ىئ]'), 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool matches(String haystack, String query) {
    final q = normalize(query);
    if (q.isEmpty) return true;
    return normalize(haystack).contains(q);
  }
}
