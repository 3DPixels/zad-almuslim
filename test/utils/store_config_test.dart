import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/utils/store_config.dart';

void main() {
  test('default StoreConfig targets Google Play with Play Store link', () {
    expect(StoreConfig.current, AppStore.googlePlay);
    expect(StoreConfig.isHuawei, isFalse);
    expect(StoreConfig.hasStoreLink, isTrue);
    expect(StoreConfig.storeLabel, 'Google Play');
    expect(
      StoreConfig.storeUrl,
      'https://play.google.com/store/apps/details?id=com.ammarismail.zad_almuslim',
    );
  });

  test('resolveStoreUrl and resolveStoreLabel handle Huawei with and without App ID', () {
    expect(
      StoreConfig.resolveStoreUrl(store: AppStore.googlePlay),
      'https://play.google.com/store/apps/details?id=com.ammarismail.zad_almuslim',
    );
    expect(StoreConfig.resolveStoreLabel(store: AppStore.googlePlay), 'Google Play');

    // Huawei without App ID hides store links
    expect(StoreConfig.resolveStoreUrl(store: AppStore.huawei), isNull);
    expect(StoreConfig.resolveStoreUrl(store: AppStore.huawei, huaweiAppId: '   '), isNull);
    expect(StoreConfig.resolveStoreLabel(store: AppStore.huawei), isNull);

    // Huawei with App ID builds AppGallery link
    expect(
      StoreConfig.resolveStoreUrl(store: AppStore.huawei, huaweiAppId: 'C123456'),
      'https://appgallery.huawei.com/app/C123456',
    );
    expect(
      StoreConfig.resolveStoreLabel(store: AppStore.huawei, huaweiAppId: 'C123456'),
      'AppGallery',
    );
  });
}
