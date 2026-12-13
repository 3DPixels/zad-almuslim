import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:project_azkar/data/models/preset_location.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/cubits/prayer_times_cubit.dart';
import 'package:project_azkar/services/adhan_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/services/location_service.dart';

class _FakeLocationService extends LocationService {
  bool serviceEnabled = true;
  LocationPermission checkPermResult = LocationPermission.whileInUse;
  LocationPermission requestPermResult = LocationPermission.whileInUse;
  Position? positionResult;
  Placemark? placemarkResult;

  Completer<Position?>? pendingPositionCompleter;
  Completer<LocationPermission>? pendingPermissionCompleter;
  int getCurrentPositionCalls = 0;
  int requestPermissionCalls = 0;
  bool throwOnCheckPermission = false;
  bool throwOnIsServiceEnabled = false;

  @override
  Future<bool> isServiceEnabled() async {
    if (throwOnIsServiceEnabled) throw Exception('platform error');
    return serviceEnabled;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    if (throwOnCheckPermission) throw Exception('platform error');
    return checkPermResult;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    if (pendingPermissionCompleter != null) {
      return pendingPermissionCompleter!.future;
    }
    return requestPermResult;
  }

  @override
  Future<Position?> getCurrentPosition() async {
    getCurrentPositionCalls++;
    if (pendingPositionCompleter != null) {
      return pendingPositionCompleter!.future;
    }
    return positionResult;
  }

  @override
  Future<Placemark?> getPlacemark(double lat, double lng) async =>
      placemarkResult;
}

Position _pos(double lat, double lng) => Position(
  longitude: lng,
  latitude: lat,
  timestamp: DateTime(2026, 6, 1, 10, 0),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late _FakeLocationService fakeLoc;
  late DateTime fakeNow;

  setUp(() {
    CacheService.initForTesting();
    fakeLoc = _FakeLocationService();
    fakeNow = DateTime(2026, 6, 1, 10, 0);
  });

  PrayerTimesCubit createCubit({bool autoInit = false}) => PrayerTimesCubit(
    fakeLoc,
    AdhanService(),
    nowProvider: () => fakeNow,
    autoInit: autoInit,
  );

  test('cold start without cache + GPS success caches location with countryCode', () async {
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'محافظة القاهرة',
      country: 'مصر',
      isoCountryCode: 'eg',
    );

    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location, isNotNull);
    expect(cubit.state.location!.city, 'القاهرة');
    expect(cubit.state.location!.country, 'مصر');
    expect(cubit.state.location!.countryCode, 'EG');
    expect(cubit.state.location!.source, LocationSource.gps);
    expect(cubit.state.prayers.length, 6);

    final cached = CacheService.getUserLocation();
    expect(cached, isNotNull);
    expect(cached!.countryCode, 'EG');
    expect(cached.source, LocationSource.cachedGps);
    await cubit.close();
  });

  test('cold start without cache + GPS disabled keeps location null (no Riyadh fallback)', () async {
    fakeLoc.serviceEnabled = false;
    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.location, isNull);
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);
    expect(cubit.state.prayers, isEmpty);
    await cubit.close();
  });

  test('cold start without cache + permission not granted emits awaitingSetup without prompting OS', () async {
    fakeLoc.checkPermResult = LocationPermission.denied;
    fakeLoc.requestPermResult = LocationPermission.denied;
    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.location, isNull);
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);
    expect(fakeLoc.requestPermissionCalls, 0);

    // User taps GPS button -> prompts and transitions to permissionDenied
    await cubit.useGpsLocation();
    expect(fakeLoc.requestPermissionCalls, 1);
    expect(cubit.state.location, isNull);
    expect(cubit.state.locationStatus, LocationStatus.permissionDenied);
    await cubit.close();

    // Denied forever on cold start also waits quietly until user initiates GPS
    fakeLoc.requestPermissionCalls = 0;
    fakeLoc.checkPermResult = LocationPermission.deniedForever;
    final cubit2 = createCubit();
    await cubit2.initialize();
    expect(cubit2.state.locationStatus, LocationStatus.awaitingSetup);
    expect(fakeLoc.requestPermissionCalls, 0);
    await cubit2.useGpsLocation();
    expect(
      cubit2.state.locationStatus,
      LocationStatus.permissionPermanentlyDenied,
    );
    await cubit2.close();

    fakeLoc.checkPermResult = LocationPermission.whileInUse;
    fakeLoc.positionResult = null;
    final cubit3 = createCubit();
    await cubit3.initialize();
    expect(cubit3.state.location, isNull);
    expect(cubit3.state.locationStatus, LocationStatus.error);
    await cubit3.close();
  });

  test('cold start without cache falls back to awaitingSetup if checkPermission throws', () async {
    fakeLoc.throwOnCheckPermission = true;
    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.location, isNull);
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);

    // Resume recovery also swallows platform errors safely.
    fakeLoc.throwOnIsServiceEnabled = true;
    await expectLater(cubit.onAppResumed(), completes);
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);
    await cubit.close();
  });

  test('onAppResumed recovers automatically from awaitingSetup when permission is granted in settings', () async {
    fakeLoc.checkPermResult = LocationPermission.denied;
    final cubit = createCubit();
    await cubit.initialize();
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);

    // User grants permission in OS settings and returns to app
    fakeLoc.checkPermResult = LocationPermission.whileInUse;
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'القاهرة',
      country: 'مصر',
      isoCountryCode: 'EG',
    );

    await cubit.onAppResumed();
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'القاهرة');
    await cubit.close();
  });

  test('cached GPS location loads immediately before live GPS completes and ignores incomplete cache', () async {
    // Missing user_location_source is ignored cleanly
    CacheService.initForTesting({
      'user_lat': 30.0444,
      'user_lng': 31.2357,
      'user_city': 'القاهرة',
      'user_country': 'مصر',
    });
    expect(CacheService.getUserLocation(), isNull);

    // Complete cached GPS entry loads immediately as cachedGps
    CacheService.initForTesting({
      'user_lat': 30.0444,
      'user_lng': 31.2357,
      'user_city': 'القاهرة',
      'user_country': 'مصر',
      'user_country_code': 'EG',
      'user_location_source': 'gps',
    });
    fakeLoc.serviceEnabled = false; // GPS fails afterwards

    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.location, isNotNull);
    expect(cubit.state.location!.city, 'القاهرة');
    expect(cubit.state.location!.countryCode, 'EG');
    expect(cubit.state.location!.source, LocationSource.cachedGps);
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);
    expect(cubit.state.prayers.length, 6);
    await cubit.close();
  });

  test('offline geocoding matches near cache, falls back to nearest preset city, and avoids overwriting cache when remote', () async {
    await CacheService.cacheUserLocation(
      const UserLocation(
        latitude: 30.0444,
        longitude: 31.2357,
        city: 'القاهرة',
        country: 'مصر',
        countryCode: 'EG',
        source: LocationSource.gps,
      ),
    );
    fakeLoc.placemarkResult = null;

    // 1. Within 30km (~1km away)
    fakeLoc.positionResult = _pos(30.0500, 31.2400);
    final cubit = createCubit();
    await cubit.initialize();
    expect(cubit.state.location!.city, 'القاهرة');
    expect(cubit.state.location!.countryCode, 'EG');
    expect(CacheService.getUserLocation()!.latitude, 30.0500);

    // 2. >30km away near Alexandria while offline: matches nearest preset city & caches it
    fakeLoc.positionResult = _pos(31.2001, 29.9187);
    await cubit.refreshLocation();
    expect(cubit.state.location!.city, 'الإسكندرية');
    expect(cubit.state.location!.country, 'مصر');
    expect(cubit.state.location!.countryCode, 'EG');
    expect(CacheService.getUserLocation()!.city, 'الإسكندرية');

    // 3. Far from any preset city (ocean 0,0) while offline: uses live coords, keeps Alexandria in cache
    fakeLoc.positionResult = _pos(0.0, 0.0);
    await cubit.refreshLocation();
    expect(cubit.state.location!.city, 'موقعك الحالي');
    expect(cubit.state.location!.country, 'غير معروف');
    expect(CacheService.getUserLocation()!.city, 'الإسكندرية');
    await cubit.close();
  });

  test('refreshLocation does not emit LocationStatus.initial and resets isManualRefresh', () async {
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'القاهرة',
      country: 'مصر',
      isoCountryCode: 'EG',
    );
    final cubit = createCubit();
    await cubit.initialize();

    final emittedStatuses = <LocationStatus>[];
    final sub = cubit.stream.listen((s) => emittedStatuses.add(s.locationStatus));

    await cubit.refreshLocation();
    await Future<void>.delayed(Duration.zero);

    expect(emittedStatuses, isNot(contains(LocationStatus.initial)));
    expect(emittedStatuses.first, LocationStatus.loading);
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.isManualRefresh, isFalse);

    await sub.cancel();
    await cubit.close();
  });

  test('onAppResumed supersedes stalled mid-fetch GPS and ignores late stale completion', () async {
    final stalledCompleter = Completer<Position?>();
    fakeLoc.pendingPositionCompleter = stalledCompleter;

    final cubit = createCubit();
    final initFuture = cubit.initialize();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.locationStatus, LocationStatus.loading);

    // User backgrounds app and returns 10 seconds later
    fakeNow = fakeNow.add(const Duration(seconds: 10));
    fakeLoc.pendingPositionCompleter = null;
    fakeLoc.positionResult = _pos(21.4225, 39.8262);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'مكة',
      country: 'السعودية',
      isoCountryCode: 'SA',
    );

    await cubit.onAppResumed();
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'مكة');

    // Late completion of old stalled GPS (Cairo) must be ignored
    stalledCompleter.complete(_pos(30.0444, 31.2357));
    await initFuture;
    expect(cubit.state.location!.city, 'مكة');
    await cubit.close();
  });

  test('onAppResumed recovers automatically after user enables location service', () async {
    fakeLoc.serviceEnabled = false;
    final cubit = createCubit();
    await cubit.initialize();
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);

    // User turns location ON in system settings and returns to app
    fakeLoc.serviceEnabled = true;
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'القاهرة',
      country: 'مصر',
      isoCountryCode: 'EG',
    );

    await cubit.onAppResumed();
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'القاهرة');
    await cubit.close();
  });

  test('post-Adhan 25-minute window and after-Isha day reset work accurately', () async {
    const cairo = UserLocation(
      latitude: 30.0444,
      longitude: 31.2357,
      city: 'القاهرة',
      country: 'مصر',
      countryCode: 'EG',
      source: LocationSource.gps,
    );
    await CacheService.cacheUserLocation(cairo);

    final adhan = AdhanService();
    final dayPrayers = adhan.getPrayersForDate(
      cairo.latitude,
      cairo.longitude,
      DateTime(2026, 6, 1),
      countryCode: cairo.countryCode,
    );

    // 1. 10 minutes after Dhuhr -> isPostAdhan = true, Dhuhr is current
    fakeNow = dayPrayers.dhuhr.add(const Duration(minutes: 10));
    fakeLoc.serviceEnabled = false;
    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.isPostAdhan, isTrue);
    expect(cubit.state.currentPrayerIndex, 2); // Dhuhr
    expect(cubit.state.timerTarget, dayPrayers.dhuhr);
    expect(cubit.state.prayers[0].isPassed, isTrue);
    expect(cubit.state.prayers[2].isCurrent, isTrue);

    // 2. After Isha (23:55) -> day reset, targets tomorrow Fajr, none passed
    fakeNow = DateTime(2026, 6, 1, 23, 55);
    cubit.calculatePrayers();
    expect(cubit.state.isPostAdhan, isFalse);
    expect(cubit.state.currentPrayerIndex, 0);
    expect(cubit.state.prayers.every((p) => !p.isPassed), isTrue);
    expect(cubit.state.prayers[0].isCurrent, isTrue);

    await cubit.close();
  });

  test('selectManualLocation caches manual location, calculates prayers, and cancels in-flight GPS', () async {
    final stalledCompleter = Completer<Position?>();
    fakeLoc.pendingPositionCompleter = stalledCompleter;

    final cubit = createCubit();
    final initFuture = cubit.initialize();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.locationStatus, LocationStatus.loading);

    const uk = PresetCountry(
      code: 'GB',
      nameAr: 'المملكة المتحدة',
      nameEn: 'United Kingdom',
      cities: [],
    );
    const london = PresetCity(
      nameAr: 'لندن',
      nameEn: 'London',
      latitude: 51.5074,
      longitude: -0.1278,
    );

    await cubit.selectManualLocation(country: uk, city: london);

    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.source, LocationSource.manual);
    expect(cubit.state.location!.city, 'لندن');
    expect(cubit.state.location!.countryCode, 'GB');
    expect(cubit.state.prayers.length, 6);

    final cached = CacheService.getUserLocation();
    expect(cached!.source, LocationSource.manual);
    expect(cached.city, 'لندن');

    // Late completion of stalled GPS must NOT overwrite London
    stalledCompleter.complete(_pos(30.0444, 31.2357));
    await initFuture;
    expect(cubit.state.location!.city, 'لندن');
    expect(cubit.state.location!.source, LocationSource.manual);
    await cubit.close();
  });

  test('cold start with cached manual location skips GPS completely', () async {
    await CacheService.cacheUserLocation(
      const UserLocation(
        latitude: 51.5074,
        longitude: -0.1278,
        city: 'لندن',
        country: 'المملكة المتحدة',
        countryCode: 'GB',
        source: LocationSource.manual,
      ),
    );

    final cubit = createCubit();
    await cubit.initialize();

    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.source, LocationSource.manual);
    expect(cubit.state.location!.city, 'لندن');
    expect(cubit.state.prayers.length, 6);
    expect(fakeLoc.getCurrentPositionCalls, 0);
    await cubit.close();
  });

  test('useGpsLocation switches back to GPS on success and preserves manual on failure', () async {
    const manualTokyo = UserLocation(
      latitude: 35.6762,
      longitude: 139.6503,
      city: 'طوكيو',
      country: 'اليابان',
      countryCode: 'JP',
      source: LocationSource.manual,
    );
    await CacheService.cacheUserLocation(manualTokyo);

    final cubit = createCubit();
    await cubit.initialize();

    // 1. Failure preserves manual Tokyo & keeps LocationStatus.success
    fakeLoc.serviceEnabled = false;
    final failOutcome = await cubit.useGpsLocation();
    expect(failOutcome, LocationStatus.serviceDisabled);
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'طوكيو');
    expect(cubit.state.location!.source, LocationSource.manual);

    // 2. Success switches back to GPS Cairo
    fakeLoc.serviceEnabled = true;
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'القاهرة',
      country: 'مصر',
      isoCountryCode: 'EG',
    );
    final successOutcome = await cubit.useGpsLocation();
    expect(successOutcome, LocationStatus.success);
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'القاهرة');
    expect(cubit.state.location!.source, LocationSource.gps);
    expect(CacheService.getUserLocation()!.city, 'القاهرة');

    await cubit.close();
  });

  test('calculatePrayers always reads the latest cached CalculationMethod', () async {
    await CacheService.cacheUserLocation(
      const UserLocation(
        latitude: 30.0444,
        longitude: 31.2357,
        city: 'القاهرة',
        country: 'مصر',
        countryCode: 'EG',
        source: LocationSource.manual,
      ),
    );
    await CacheService.cacheCalculationMethod(CalculationMethod.karachi);

    final cubit = createCubit();
    await cubit.initialize();

    final karachiFajr = cubit.state.prayers.first.time;

    // Reset cache back to Auto (null) and recalculate with zero arguments
    await CacheService.cacheCalculationMethod(null);
    cubit.calculatePrayers();
    final egyptianFajr = cubit.state.prayers.first.time;

    expect(egyptianFajr, isNot(equals(karachiFajr)));
    await cubit.close();
  });

  test('onAppResumed recovers from serviceDisabled once service is enabled even if permission is still denied', () async {
    fakeLoc.serviceEnabled = false;
    fakeLoc.checkPermResult = LocationPermission.denied;
    fakeLoc.requestPermResult = LocationPermission.whileInUse;
    fakeLoc.positionResult = _pos(30.0444, 31.2357);
    fakeLoc.placemarkResult = const Placemark(
      locality: 'القاهرة',
      country: 'مصر',
      isoCountryCode: 'EG',
    );

    final cubit = createCubit();
    await cubit.useGpsLocation();
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);
    expect(fakeLoc.requestPermissionCalls, 0);

    // User turns Location Service ON in Settings and returns to app:
    fakeLoc.serviceEnabled = true;
    await cubit.onAppResumed();

    expect(fakeLoc.requestPermissionCalls, 1);
    expect(cubit.state.locationStatus, LocationStatus.success);
    expect(cubit.state.location!.city, 'القاهرة');
    await cubit.close();
  });

  test('onAppResumed stays at serviceDisabled if location service remains off', () async {
    fakeLoc.serviceEnabled = false;
    fakeLoc.checkPermResult = LocationPermission.denied;

    final cubit = createCubit();
    await cubit.useGpsLocation();
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);

    await cubit.onAppResumed();

    expect(fakeLoc.requestPermissionCalls, 0);
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);
    await cubit.close();
  });

  test('onAppResumed does not auto-request permission while in awaitingSetup', () async {
    fakeLoc.serviceEnabled = true;
    fakeLoc.checkPermResult = LocationPermission.denied;

    final cubit = createCubit();
    await cubit.initialize();
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);

    await cubit.onAppResumed();

    expect(fakeLoc.requestPermissionCalls, 0);
    expect(cubit.state.locationStatus, LocationStatus.awaitingSetup);
    await cubit.close();
  });

  test('onAppResumed does not supersede an active OS permission dialog after 5+ seconds', () async {
    final permissionCompleter = Completer<LocationPermission>();
    fakeLoc.checkPermResult = LocationPermission.denied;
    fakeLoc.pendingPermissionCompleter = permissionCompleter;

    final cubit = createCubit();
    final gpsFuture = cubit.useGpsLocation();
    await Future<void>.delayed(Duration.zero);
    expect(fakeLoc.requestPermissionCalls, 1);

    // User takes 10 seconds to tap Deny on the OS permission dialog, firing AppLifecycleState.resumed.
    fakeNow = fakeNow.add(const Duration(seconds: 10));
    await cubit.onAppResumed();

    // Must not cancel the active prompt or re-prompt a second time.
    expect(fakeLoc.requestPermissionCalls, 1);

    permissionCompleter.complete(LocationPermission.denied);
    final outcome = await gpsFuture;
    expect(outcome, LocationStatus.permissionDenied);
    expect(cubit.state.locationStatus, LocationStatus.permissionDenied);
    expect(fakeLoc.requestPermissionCalls, 1);
    await cubit.close();
  });

  test('failed pull-to-refresh on cached GPS resets isManualRefresh on the failure emission', () async {
    await CacheService.cacheUserLocation(
      const UserLocation(
        latitude: 30.0444,
        longitude: 31.2357,
        city: 'القاهرة',
        country: 'مصر',
        countryCode: 'EG',
        source: LocationSource.gps,
      ),
    );
    fakeLoc.serviceEnabled = false;

    final cubit = createCubit();
    await cubit.initialize();
    expect(cubit.state.locationStatus, LocationStatus.serviceDisabled);

    final emittedStates = <PrayerTimesState>[];
    final sub = cubit.stream.listen(emittedStates.add);

    final outcome = await cubit.refreshLocation();
    await Future<void>.delayed(Duration.zero);

    expect(outcome, LocationStatus.serviceDisabled);
    final failureEmissions = emittedStates
        .where((s) => s.locationStatus == LocationStatus.serviceDisabled)
        .toList();
    expect(failureEmissions, hasLength(1));
    expect(failureEmissions.single.isManualRefresh, isFalse);

    await sub.cancel();
    await cubit.close();
  });

  test('sparse online Placemark falls back to nearest preset or preserves cache without overwriting', () async {
    await CacheService.cacheUserLocation(
      const UserLocation(
        latitude: 30.0444,
        longitude: 31.2357,
        city: 'القاهرة',
        country: 'مصر',
        countryCode: 'EG',
        source: LocationSource.gps,
      ),
    );

    final cubit = createCubit();
    // 1. Empty Placemark near Alexandria (>30km from Cairo, within 100km of preset): uses Alexandria.
    fakeLoc.positionResult = _pos(31.2001, 29.9187);
    fakeLoc.placemarkResult = const Placemark();
    await cubit.initialize();
    expect(cubit.state.location!.city, 'الإسكندرية');
    expect(cubit.state.location!.country, 'مصر');
    expect(cubit.state.location!.countryCode, 'EG');
    expect(CacheService.getUserLocation()!.city, 'الإسكندرية');

    // 2. Empty Placemark far from any preset (ocean 0,0): does NOT overwrite cached Alexandria.
    fakeLoc.positionResult = _pos(0.0, 0.0);
    fakeLoc.placemarkResult = const Placemark();
    await cubit.refreshLocation();
    expect(cubit.state.location!.city, 'موقعك الحالي');
    expect(cubit.state.location!.country, 'غير معروف');
    expect(CacheService.getUserLocation()!.city, 'الإسكندرية');
    await cubit.close();
  });
}
