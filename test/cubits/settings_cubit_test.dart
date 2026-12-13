import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/settings/cubits/settings_cubit.dart';
import 'package:project_azkar/services/adhan_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/services/notification_scheduler.dart';
import 'package:project_azkar/services/notification_service.dart';
import 'package:project_azkar/utils/enums.dart';

class _StubNotificationService extends NotificationService {
  bool hasPermissions = true;
  bool grantOnRequest = true;
  bool throwOnSchedule = false;
  int scheduledCount = 0;
  int cancelAllPendingCalls = 0;
  int? lastScheduledId;
  DateTime? lastScheduledTime;
  final List<PrayerNotificationSound?> scheduledSounds = [];
  final List<(String?, PrayerNotificationSound?)> scheduledRecords = [];

  @override
  Future<String> refreshLocalTimezone() async => 'Africa/Cairo';

  @override
  Future<bool> checkPermissions() async => hasPermissions;

  @override
  Future<bool> requestPermissions() async => grantOnRequest;

  @override
  Future<void> cancelAllPendingNotifications() async {
    cancelAllPendingCalls++;
  }

  @override
  Future<void> scheduleZoned({
    String? title,
    String? body,
    required int id,
    required DateTime time,
    PrayerNotificationSound? sound,
  }) async {
    if (throwOnSchedule) {
      throw StateError('Simulated schedule failure');
    }
    scheduledCount++;
    lastScheduledId = id;
    lastScheduledTime = time;
    scheduledSounds.add(sound);
    scheduledRecords.add((title, sound));
  }
}

void main() {
  const cairo = UserLocation(
    latitude: 30.0444,
    longitude: 31.2357,
    city: 'القاهرة',
    country: 'مصر',
    countryCode: 'EG',
    source: LocationSource.gps,
  );

  late _StubNotificationService notif;
  late NotificationScheduler scheduler;

  setUp(() {
    CacheService.initForTesting();
    notif = _StubNotificationService();
    scheduler = NotificationScheduler(
      AdhanService(),
      notif,
      nowProvider: () => DateTime(2026, 6, 1, 0, 5),
      distanceBetween: (_, _, _, _) => 0,
    );
  });

  test('_init loads cached toggles and calculation method when permissions and location exist', () async {
    await CacheService.cacheUserLocation(cairo);
    await CacheService.cachePrayerToggle(true);
    await CacheService.cacheMorningNightAzkarToggle(true);
    await CacheService.cacheCalculationMethod(CalculationMethod.umm_al_qura);

    final cubit = SettingsCubit(scheduler, notif);
    await cubit.scheduleNotifications(location: cairo);

    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.prayerNotifications, isTrue);
    expect(cubit.state.morningNightAzkarNotifications, isTrue);
    expect(cubit.state.selectedCalculationMethod, CalculationMethod.umm_al_qura);
    expect(notif.scheduledCount, 56);
    await cubit.close();
  });

  test('_init resets cached toggles to false when no location is cached even if permissions are granted', () async {
    await CacheService.cachePrayerToggle(true);
    await CacheService.cacheMorningNightAzkarToggle(true);
    notif.hasPermissions = true;

    final cubit = SettingsCubit(scheduler, notif);
    await cubit.scheduleNotifications(location: null);

    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isFalse);
    expect(notif.cancelAllPendingCalls, greaterThanOrEqualTo(1));
    expect(notif.scheduledCount, 0);
    await cubit.close();
  });

  test('_init disables cached toggles and cancels alarms if OS permissions were revoked', () async {
    await CacheService.cacheUserLocation(cairo);
    await CacheService.cachePrayerToggle(true);
    await CacheService.cacheMorningNightAzkarToggle(true);
    notif.hasPermissions = false;

    final cubit = SettingsCubit(scheduler, notif);
    await cubit.scheduleNotifications(location: cairo);

    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isFalse);
    expect(notif.cancelAllPendingCalls, greaterThanOrEqualTo(1));
    expect(notif.scheduledCount, 0);
    await cubit.close();
  });

  test('scheduleNotifications resets ON toggles when OS permissions are revoked on resume', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.togglePrayerNotifications(true, location: cairo);
    await cubit.toggleMorningNightAzkar(true, location: cairo);
    expect(cubit.state.prayerNotifications, isTrue);
    expect(cubit.state.morningNightAzkarNotifications, isTrue);

    notif.hasPermissions = false;
    notif.cancelAllPendingCalls = 0;
    await cubit.scheduleNotifications(location: cairo);

    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isFalse);
    expect(notif.cancelAllPendingCalls, greaterThanOrEqualTo(1));
    await cubit.close();
  });

  test('toggling notifications ON with null location returns missingLocation', () async {
    final cubit = SettingsCubit(scheduler, notif);

    final prayerResult = await cubit.togglePrayerNotifications(true, location: null);
    final azkarResult = await cubit.toggleMorningNightAzkar(true, location: null);

    expect(prayerResult, NotificationToggleResult.missingLocation);
    expect(azkarResult, NotificationToggleResult.missingLocation);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('toggling notifications ON when permissions denied returns permissionDenied', () async {
    notif.grantOnRequest = false;
    final cubit = SettingsCubit(scheduler, notif);

    final prayerResult = await cubit.togglePrayerNotifications(true, location: cairo);
    final azkarResult = await cubit.toggleMorningNightAzkar(true, location: cairo);

    expect(prayerResult, NotificationToggleResult.permissionDenied);
    expect(azkarResult, NotificationToggleResult.permissionDenied);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('toggle rolls back state and cache and clears isBusy if scheduling throws', () async {
    final cubit = SettingsCubit(scheduler, notif);
    notif.throwOnSchedule = true;

    final result = await cubit.togglePrayerNotifications(true, location: cairo);

    expect(result, NotificationToggleResult.error);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('toggling Prayers OFF keeps Azkar scheduled and updates cache', () async {
    final cubit = SettingsCubit(scheduler, notif);

    await cubit.togglePrayerNotifications(true, location: cairo);
    await cubit.toggleMorningNightAzkar(true, location: cairo);
    notif.scheduledCount = 0;

    final offResult = await cubit.togglePrayerNotifications(false, location: cairo);

    expect(offResult, NotificationToggleResult.updated);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isTrue);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isTrue);
    // Re-synced 7 days * 2 azkar = 14
    expect(notif.scheduledCount, 14);
    await cubit.close();
  });

  test('scheduleTestNotification distinguishes scheduled, permissionDenied, and platform error', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.updatePrayerNotificationSound(PrayerNotificationSound.shortTakbeer, location: cairo);
    notif.scheduledCount = 0;

    final before = DateTime.now();
    final ok = await cubit.scheduleTestNotification();
    expect(ok, TestNotificationResult.scheduled);
    expect(notif.scheduledCount, 1);
    expect(notif.lastScheduledId, SettingsCubit.testNotificationId);
    expect(notif.scheduledSounds.single, PrayerNotificationSound.shortTakbeer);
    expect(notif.lastScheduledTime!.difference(before).inSeconds, inInclusiveRange(4, 6));

    notif.hasPermissions = false;
    final denied = await cubit.scheduleTestNotification();
    expect(denied, TestNotificationResult.permissionDenied);

    notif.hasPermissions = true;
    notif.throwOnSchedule = true;
    final error = await cubit.scheduleTestNotification();
    expect(error, TestNotificationResult.error);
    await cubit.close();
  });

  test('updateCalculationMethod persists choice and reschedules active alarms', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.togglePrayerNotifications(true, location: cairo);
    notif.scheduledCount = 0;

    await cubit.updateCalculationMethod(CalculationMethod.karachi, location: cairo);
    expect(cubit.state.selectedCalculationMethod, CalculationMethod.karachi);
    expect(CacheService.getCalculationMethod(), CalculationMethod.karachi);
    expect(notif.scheduledCount, 42);

    // Reset back to Auto (null)
    notif.scheduledCount = 0;
    await cubit.updateCalculationMethod(null, location: cairo);
    expect(cubit.state.selectedCalculationMethod, isNull);
    expect(CacheService.getCalculationMethod(), isNull);
    expect(notif.scheduledCount, 42);

    await cubit.close();
  });

  test(
    'updateHijriOffset clamps to -2..2, persists choice, and reschedules active alarms',
    () async {
      final cubit = SettingsCubit(scheduler, notif);
      await cubit.togglePrayerNotifications(true, location: cairo);
      notif.scheduledCount = 0;

      await cubit.updateHijriOffset(2, location: cairo);
      expect(cubit.state.hijriOffset, 2);
      expect(CacheService.getHijriOffset(), 2);
      expect(notif.scheduledCount, 42);

      notif.scheduledCount = 0;
      await cubit.updateHijriOffset(-2, location: cairo);
      expect(cubit.state.hijriOffset, -2);
      expect(CacheService.getHijriOffset(), -2);
      expect(notif.scheduledCount, 42);

      await cubit.close();
    },
  );

  test('updateHijriOffset clamps out-of-range offsets in both state and cache', () async {
    final cubit = SettingsCubit(scheduler, notif);

    await cubit.updateHijriOffset(5, location: cairo);
    expect(cubit.state.hijriOffset, 2);
    expect(CacheService.getHijriOffset(), 2);

    await cubit.updateHijriOffset(-9, location: cairo);
    expect(cubit.state.hijriOffset, -2);
    expect(CacheService.getHijriOffset(), -2);

    await cubit.close();
  });

  test('scheduleNotifications refills a manual-location schedule once fewer than 3 days remain', () async {
    DateTime now = DateTime(2026, 6, 1, 0, 5);
    final rollingScheduler = NotificationScheduler(
      AdhanService(),
      notif,
      nowProvider: () => now,
      distanceBetween: (_, _, _, _) => 0,
    );
    const manualCairo = UserLocation(
      latitude: 30.0444,
      longitude: 31.2357,
      city: 'القاهرة',
      country: 'مصر',
      countryCode: 'EG',
      source: LocationSource.manual,
    );

    final cubit = SettingsCubit(rollingScheduler, notif);
    await cubit.togglePrayerNotifications(true, location: manualCairo);
    expect(notif.scheduledCount, 42);

    // Day 3 (4 days left in 7-day batch): fingerprint still valid -> skipped.
    notif.scheduledCount = 0;
    now = DateTime(2026, 6, 3, 0, 5);
    await cubit.scheduleNotifications(location: manualCairo);
    expect(notif.scheduledCount, 0);

    // Day 6 (1 day left < 3): fingerprint expired -> refills full 7-day batch.
    now = DateTime(2026, 6, 6, 0, 5);
    await cubit.scheduleNotifications(location: manualCairo);
    expect(notif.scheduledCount, 42);

    await cubit.close();
  });

  test('updatePrayerNotificationSound persists selection and reschedules prayers when ON', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.togglePrayerNotifications(true, location: cairo);
    notif.scheduledCount = 0;
    notif.scheduledSounds.clear();
    notif.scheduledRecords.clear();

    await cubit.updatePrayerNotificationSound(
      PrayerNotificationSound.shortTakbeer,
      location: cairo,
    );
    expect(cubit.state.prayerNotificationSound, PrayerNotificationSound.shortTakbeer);
    expect(CacheService.getPrayerNotificationSound(), PrayerNotificationSound.shortTakbeer);
    expect(notif.scheduledCount, 42);
    // Sunrise ('الشروق') intentionally stays systemDefault since it is not an Adhan prayer.
    final shortSunrise = notif.scheduledRecords.where((r) => r.$1 == 'الشروق');
    final shortObligatory = notif.scheduledRecords.where((r) => r.$1 != 'الشروق');
    expect(shortSunrise.length, 7);
    expect(shortSunrise.every((r) => r.$2 == PrayerNotificationSound.systemDefault), isTrue);
    expect(shortObligatory.length, 35);
    expect(shortObligatory.every((r) => r.$2 == PrayerNotificationSound.shortTakbeer), isTrue);

    notif.scheduledCount = 0;
    notif.scheduledSounds.clear();
    notif.scheduledRecords.clear();
    await cubit.updatePrayerNotificationSound(
      PrayerNotificationSound.fullAdhan,
      location: cairo,
    );
    expect(cubit.state.prayerNotificationSound, PrayerNotificationSound.fullAdhan);
    expect(CacheService.getPrayerNotificationSound(), PrayerNotificationSound.fullAdhan);
    expect(notif.scheduledCount, 42);
    final fullSunrise = notif.scheduledRecords.where((r) => r.$1 == 'الشروق');
    final fullObligatory = notif.scheduledRecords.where((r) => r.$1 != 'الشروق');
    expect(fullSunrise.length, 7);
    expect(fullSunrise.every((r) => r.$2 == PrayerNotificationSound.systemDefault), isTrue);
    expect(fullObligatory.length, 35);
    expect(fullObligatory.every((r) => r.$2 == PrayerNotificationSound.fullAdhan), isTrue);

    await cubit.close();
  });

  test('fresh install and OFF toggles perform zero cancel or schedule calls on startup and resume', () async {
    // 1. Fresh install with permissions denied and no location.
    notif.hasPermissions = false;
    final freshCubit = SettingsCubit(scheduler, notif);
    await freshCubit.scheduleNotifications(location: null);
    expect(notif.cancelAllPendingCalls, 0);
    expect(notif.scheduledCount, 0);
    await freshCubit.close();

    // 2. Android <= 12 scenario: permissions pre-granted + location cached, both toggles OFF.
    await CacheService.cacheUserLocation(cairo);
    notif.hasPermissions = true;
    final offCubit = SettingsCubit(scheduler, notif);
    await offCubit.scheduleNotifications(location: cairo);
    await offCubit.scheduleNotifications(location: cairo);
    expect(notif.cancelAllPendingCalls, 0);
    expect(notif.scheduledCount, 0);
    await offCubit.close();
  });

  test('rollback after scheduling failure clears fingerprint so next resume rebuilds active alarms', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.togglePrayerNotifications(true, location: cairo);
    expect(notif.scheduledCount, 42);
    expect(CacheService.getScheduleFingerprint(), isNotNull);

    // Enabling Azkar fails mid-sync after alarms were cancelled; Azkar rolls back while Prayer stays ON.
    notif.scheduledCount = 0;
    notif.throwOnSchedule = true;
    final result = await cubit.toggleMorningNightAzkar(true, location: cairo);
    expect(result, NotificationToggleResult.error);
    expect(cubit.state.prayerNotifications, isTrue);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(CacheService.getScheduleFingerprint(), isNull);

    // Next non-forced scheduleNotifications (e.g. app resume) rebuilds Prayer alarms cleanly.
    notif.throwOnSchedule = false;
    await cubit.scheduleNotifications(location: cairo);
    expect(notif.scheduledCount, 42);
    expect(CacheService.getScheduleFingerprint(), isNotNull);
    await cubit.close();
  });

  test('constructor hydrates calculation method, Hijri offset, and sound synchronously before _init completes', () async {
    await CacheService.cacheCalculationMethod(CalculationMethod.karachi);
    await CacheService.cacheHijriOffset(2);
    await CacheService.cachePrayerNotificationSound(PrayerNotificationSound.fullAdhan);

    final cubit = SettingsCubit(scheduler, notif);

    // Immediately readable on Frame 1 before async _init() finishes.
    expect(cubit.state.selectedCalculationMethod, CalculationMethod.karachi);
    expect(cubit.state.hijriOffset, 2);
    expect(cubit.state.prayerNotificationSound, PrayerNotificationSound.fullAdhan);
    expect(cubit.state.isBusy, isTrue);

    await cubit.scheduleNotifications(location: null);
    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.selectedCalculationMethod, CalculationMethod.karachi);
    expect(cubit.state.hijriOffset, 2);
    expect(cubit.state.prayerNotificationSound, PrayerNotificationSound.fullAdhan);
    await cubit.close();
  });
}
