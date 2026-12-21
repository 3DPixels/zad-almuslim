/// Android `res/raw/` resource names (without file extension) for Adhan notification clips.
abstract class AppSounds {
  static const String adhanNaserAlQattamy = 'adhan_naser_alqattamy';
  static const String adhanNaserAlQattamyShort = 'adhan_naser_alqattamy_short';

  static const String adhanMakah = 'adhan_makah';
  static const String adhanMakahShort = 'adhan_makah_short';

  static const String adhanNakshabandi = 'adhan_nakshabandi';
  static const String adhanNakshabandiShort = 'adhan_nakshabandi_short';

  /// Builds the `android.resource:///raw/<name>` URI for playing a `res/raw/` clip directly.
  static Uri rawResourceUri(String resourceName) =>
      Uri.parse('android.resource:///raw/$resourceName');
}
