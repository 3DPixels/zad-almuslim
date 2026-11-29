/// Helpers for normalizing Arabic and English text for tolerant search and matching.
extension ArabicNormalizationExtension on String {
  static final RegExp _diacriticsRegex = RegExp(r'[\u064B-\u065F\u0670\u0640]');
  static final RegExp _alefRegex = RegExp(r'[أإآٱ]');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// Strips Arabic tashkeel/tatweel, unifies Alef/Taa-Marbuta/Alef-Maksura forms,
  /// lowercases Latin characters, and collapses repeated whitespace.
  String normalizeArabic() {
    return trim()
        .toLowerCase()
        .replaceAll(_diacriticsRegex, '')
        .replaceAll(_alefRegex, 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(_multiSpaceRegex, ' ')
        .trim();
  }
}
