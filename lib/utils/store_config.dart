/// Supported Android distribution stores for compile-time `--dart-define=STORE=...` builds.
enum AppStore { googlePlay, huawei }

/// Compile-time store configuration driven by `--dart-define=STORE=google|huawei`
/// and optional `--dart-define=HUAWEI_APP_ID=C...`.
sealed class StoreConfig {
  static const String _rawStore = String.fromEnvironment('STORE', defaultValue: 'google');
  static const String _huaweiAppId = String.fromEnvironment('HUAWEI_APP_ID', defaultValue: '');
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ammarismail.zad_almuslim';

  /// Active target store for this build (`googlePlay` by default).
  static AppStore get current =>
      _rawStore.toLowerCase() == 'huawei' ? AppStore.huawei : AppStore.googlePlay;

  /// True when compiled for Huawei AppGallery (`--dart-define=STORE=huawei`).
  static bool get isHuawei => current == AppStore.huawei;

  /// Public store listing URL, or `null` when hidden (e.g., Huawei without `HUAWEI_APP_ID`).
  static String? get storeUrl => resolveStoreUrl(store: current, huaweiAppId: _huaweiAppId);

  /// Display label for the store button, or `null` when [storeUrl] is unavailable.
  static String? get storeLabel => resolveStoreLabel(store: current, huaweiAppId: _huaweiAppId);

  /// Whether store-linked UI (Rate, Share, Store button) should be visible.
  static bool get hasStoreLink => storeUrl != null;

  /// Resolves the store listing URL for [store] and [huaweiAppId].
  static String? resolveStoreUrl({required AppStore store, String huaweiAppId = ''}) {
    switch (store) {
      case AppStore.googlePlay:
        return _playStoreUrl;
      case AppStore.huawei:
        final trimmed = huaweiAppId.trim();
        if (trimmed.isEmpty) return null;
        return 'https://appgallery.huawei.com/app/$trimmed';
    }
  }

  /// Resolves the store button label for [store] and [huaweiAppId].
  static String? resolveStoreLabel({required AppStore store, String huaweiAppId = ''}) {
    switch (store) {
      case AppStore.googlePlay:
        return 'Google Play';
      case AppStore.huawei:
        return huaweiAppId.trim().isEmpty ? null : 'AppGallery';
    }
  }
}
