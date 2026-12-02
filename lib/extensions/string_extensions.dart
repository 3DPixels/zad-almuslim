/// Helpers for normalizing Arabic and English text for tolerant search and matching.
extension ArabicNormalizationExtension on String {
  /// Matches Arabic vowel diacritics (tashkeel) and tatweel elongation characters.
  static final RegExp _diacriticsRegex = RegExp(r'[\u064B-\u065F\u0670\u0640]');

  /// Matches all Alef variations (`أ`, `إ`, `آ`, `ٱ`) to unify them to bare `'ا'`.
  static final RegExp _alefRegex = RegExp(r'[أإآٱ]');

  /// Matches consecutive whitespace characters so multi-word queries collapse cleanly.
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// Strips Arabic tashkeel/tatweel, unifies Alef/Taa-Marbuta/Alef-Maksura forms,
  /// lowercases Latin characters, and collapses repeated whitespace.
  String normalizeArabic() {
    // Normalize case, strip diacritics, unify Arabic letter variants, and tidy spacing.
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
