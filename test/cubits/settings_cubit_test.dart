import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/settings/cubits/settings_cubit.dart';
import 'package:project_azkar/services/adhan_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/services/notification_scheduler.dart';
import 'package:project_azkar/services/notification_service.dart';
import 'package:project_azkar/utils/enums.dart';

/// TEST DOUBLE: In-memory [NotificationService] stub recording calls and simulating permissions/errors.
class _StubNotificationService extends NotificationService {
  bool hasPermissions = true;
  bool grantOnRequest = true;
  bool throwOnSchedule = false;
  int scheduledCount = 0;
  int cancelAllPendingCalls = 0;
  int requestPermissionsCalls = 0;
  int? lastScheduledId;
  DateTime? lastScheduledTime;
  final List<NotificationBehaviour?> scheduledBehaviours = [];
  final List<AdhanReciter> scheduledReciters = [];
  final List<(String?, NotificationBehaviour?, AdhanReciter)> scheduledRecords = [];

  @override
  Future<String> refreshLocalTimezone() async => 'Africa/Cairo';

  @override
  Future<bool> checkPermissions() async => hasPermissions;

  @override
  Future<bool> requestPermissions() async {
    requestPermissionsCalls++;
    return grantOnRequest;
  }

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
    NotificationBehaviour? notificationBehaviour,
    AdhanReciter reciter = AdhanReciter.naserAlQattamy,
  }) async {
    if (throwOnSchedule) {
      throw StateError('Simulated schedule failure');
    }
    scheduledCount++;
    lastScheduledId = id;
    lastScheduledTime = time;
    scheduledBehaviours.add(notificationBehaviour);
    scheduledReciters.add(reciter);
    scheduledRecords.add((title, notificationBehaviour, reciter));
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

  const riyadh = UserLocation(
    latitude: 24.7136,
    longitude: 46.6753,
    city: 'الرياض',
    country: 'السعودية',
    countryCode: 'SA',
    source: LocationSource.manual,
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
      distanceBetween: (lat1, lng1, lat2, lng2) => (lat1 == lat2 && lng1 == lng2) ? 0 : 1500000,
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
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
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

  test('applyNotificationSettings with null location when enabling returns missingLocation', () async {
    final cubit = SettingsCubit(scheduler, notif);

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.fullAdhan,
      adhanReciter: AdhanReciter.makah,
      location: null,
    );

    expect(result, NotificationToggleResult.missingLocation);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.systemDefault);
    expect(cubit.state.adhanReciter, AdhanReciter.naserAlQattamy);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('applyNotificationSettings when permissions denied returns permissionDenied', () async {
    notif.grantOnRequest = false;
    final cubit = SettingsCubit(scheduler, notif);

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.nakshabandi,
      location: cairo,
    );

    expect(result, NotificationToggleResult.permissionDenied);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('applyNotificationSettings commits toggles, behaviour, and reciter atomically in one sync', () async {
    final cubit = SettingsCubit(scheduler, notif);

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.fullAdhan,
      adhanReciter: AdhanReciter.makah,
      location: cairo,
    );

    expect(result, NotificationToggleResult.updated);
    expect(cubit.state.prayerNotifications, isTrue);
    expect(cubit.state.morningNightAzkarNotifications, isTrue);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.fullAdhan);
    expect(cubit.state.adhanReciter, AdhanReciter.makah);
    expect(CacheService.getPrayerToggle(), isTrue);
    expect(CacheService.getMorningNightAzkarToggle(), isTrue);
    expect(CacheService.getNotificationBehaviour(), NotificationBehaviour.fullAdhan);
    expect(CacheService.getAdhanReciter(), AdhanReciter.makah);
    expect(notif.cancelAllPendingCalls, 1);
    expect(notif.scheduledCount, 56);

    // Sunrise stays systemDefault; obligatory prayers use fullAdhan + makah.
    final sunrise = notif.scheduledRecords.where((r) => r.$1 == 'الشروق');
    final obligatory = notif.scheduledRecords.where(
      (r) => r.$1 != 'الشروق' && r.$1 != 'أذكار الصباح' && r.$1 != 'أذكار المساء',
    );
    expect(sunrise.length, 7);
    expect(sunrise.every((r) => r.$2 == NotificationBehaviour.systemDefault), isTrue);
    expect(obligatory.length, 35);
    expect(obligatory.every((r) => r.$2 == NotificationBehaviour.fullAdhan), isTrue);
    expect(obligatory.every((r) => r.$3 == AdhanReciter.makah), isTrue);
    await cubit.close();
  });

  test('applyNotificationSettings rolls back all 4 fields in state and cache if scheduling throws', () async {
    final cubit = SettingsCubit(scheduler, notif);
    notif.throwOnSchedule = true;

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.fullAdhan,
      adhanReciter: AdhanReciter.nakshabandi,
      location: cairo,
    );

    expect(result, NotificationToggleResult.error);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isFalse);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.systemDefault);
    expect(cubit.state.adhanReciter, AdhanReciter.naserAlQattamy);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isFalse);
    expect(CacheService.getNotificationBehaviour(), NotificationBehaviour.systemDefault);
    expect(CacheService.getAdhanReciter(), AdhanReciter.naserAlQattamy);
    expect(cubit.state.isBusy, isFalse);
    await cubit.close();
  });

  test('applyNotificationSettings skips scheduling and permission prompt when only behaviour/reciter change while toggles stay OFF', () async {
    final cubit = SettingsCubit(scheduler, notif);

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: false,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.makah,
      location: null,
    );

    expect(result, NotificationToggleResult.updated);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.shortTakbeer);
    expect(cubit.state.adhanReciter, AdhanReciter.makah);
    expect(CacheService.getNotificationBehaviour(), NotificationBehaviour.shortTakbeer);
    expect(CacheService.getAdhanReciter(), AdhanReciter.makah);
    expect(notif.requestPermissionsCalls, 0);
    expect(notif.cancelAllPendingCalls, 0);
    expect(notif.scheduledCount, 0);
    await cubit.close();
  });

  test('turning Prayers OFF keeps Azkar scheduled and updates cache', () async {
    final cubit = SettingsCubit(scheduler, notif);

    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
    notif.scheduledCount = 0;

    final offResult = await cubit.applyNotificationSettings(
      prayerNotifications: false,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );

    expect(offResult, NotificationToggleResult.updated);
    expect(cubit.state.prayerNotifications, isFalse);
    expect(cubit.state.morningNightAzkarNotifications, isTrue);
    expect(CacheService.getPrayerToggle(), isFalse);
    expect(CacheService.getMorningNightAzkarToggle(), isTrue);
    // Re-synced 7 days * 2 azkar = 14
    expect(notif.scheduledCount, 14);
    await cubit.close();
  });

  test('scheduleTestNotification forwards active behaviour & reciter and distinguishes outcomes', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.applyNotificationSettings(
      prayerNotifications: false,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.nakshabandi,
      location: cairo,
    );
    notif.scheduledCount = 0;

    final before = DateTime.now();
    final ok = await cubit.scheduleTestNotification();
    expect(ok, TestNotificationResult.scheduled);
    expect(notif.scheduledCount, 1);
    expect(notif.lastScheduledId, SettingsCubit.testNotificationId);
    expect(notif.scheduledBehaviours.single, NotificationBehaviour.shortTakbeer);
    expect(notif.scheduledReciters.single, AdhanReciter.nakshabandi);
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

  test('updateCalculationMethod persists choice, shows isBusy while rescheduling, and stays quiet when OFF', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.scheduleNotifications(location: null);

    // When notifications are OFF: no busy toggle, no scheduling.
    final offBusyValues = <bool>[];
    final offSub = cubit.stream.listen((s) => offBusyValues.add(s.isBusy));
    await cubit.updateCalculationMethod(CalculationMethod.karachi, location: cairo);
    await offSub.cancel();
    expect(offBusyValues, everyElement(isFalse));
    expect(notif.scheduledCount, 0);

    // Enable notifications, then change calculation method -> raises and clears isBusy around sync.
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
    notif.scheduledCount = 0;

    final onBusyValues = <bool>[];
    final onSub = cubit.stream.listen((s) => onBusyValues.add(s.isBusy));
    await cubit.updateCalculationMethod(null, location: cairo);
    await Future<void>.delayed(Duration.zero);
    await onSub.cancel();

    expect(cubit.state.selectedCalculationMethod, isNull);
    expect(CacheService.getCalculationMethod(), isNull);
    expect(notif.scheduledCount, 42);
    expect(onBusyValues, contains(true));
    expect(cubit.state.isBusy, isFalse);

    await cubit.close();
  });

  test('updateHijriOffset clamps to -2..2, persists choice, and shows isBusy while rescheduling active alarms', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
    notif.scheduledCount = 0;

    final busyValues = <bool>[];
    final sub = cubit.stream.listen((s) => busyValues.add(s.isBusy));
    await cubit.updateHijriOffset(5, location: cairo);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(cubit.state.hijriOffset, 2);
    expect(CacheService.getHijriOffset(), 2);
    expect(notif.scheduledCount, 42);
    expect(busyValues, contains(true));
    expect(cubit.state.isBusy, isFalse);

    notif.scheduledCount = 0;
    await cubit.updateHijriOffset(-9, location: cairo);
    expect(cubit.state.hijriOffset, -2);
    expect(CacheService.getHijriOffset(), -2);
    expect(notif.scheduledCount, 42);

    await cubit.close();
  });

  test('scheduleNotifications toggles isBusy on location-change reschedule but not on valid-fingerprint skip', () async {
    final cubit = SettingsCubit(scheduler, notif);
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
    notif.scheduledCount = 0;

    // Same location (valid fingerprint) -> skipped with zero isBusy emissions.
    final skipBusy = <bool>[];
    final skipSub = cubit.stream.listen((s) => skipBusy.add(s.isBusy));
    await cubit.scheduleNotifications(location: cairo);
    await skipSub.cancel();
    expect(skipBusy, isEmpty);
    expect(notif.scheduledCount, 0);

    // Different city (>= 20 km) -> reschedules and emits isBusy true then false.
    final moveBusy = <bool>[];
    final moveSub = cubit.stream.listen((s) => moveBusy.add(s.isBusy));
    await cubit.scheduleNotifications(location: riyadh);
    await Future<void>.delayed(Duration.zero);
    await moveSub.cancel();
    expect(moveBusy, [true, false]);
    expect(cubit.state.isBusy, isFalse);
    expect(notif.scheduledCount, 42);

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
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: manualCairo,
    );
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
    await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
    expect(notif.scheduledCount, 42);
    expect(CacheService.getScheduleFingerprint(), isNotNull);

    // Enabling Azkar fails mid-sync after alarms were cancelled; Azkar rolls back while Prayer stays ON.
    notif.scheduledCount = 0;
    notif.throwOnSchedule = true;
    final result = await cubit.applyNotificationSettings(
      prayerNotifications: true,
      morningNightAzkarNotifications: true,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
      location: cairo,
    );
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

  test('constructor hydrates calculation method, Hijri offset, behaviour, and reciter synchronously before _init completes', () async {
    await CacheService.cacheCalculationMethod(CalculationMethod.karachi);
    await CacheService.cacheHijriOffset(2);
    await CacheService.cacheNotificationBehaviour(NotificationBehaviour.fullAdhan);
    await CacheService.cacheAdhanReciter(AdhanReciter.makah);

    final cubit = SettingsCubit(scheduler, notif);

    expect(cubit.state.selectedCalculationMethod, CalculationMethod.karachi);
    expect(cubit.state.hijriOffset, 2);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.fullAdhan);
    expect(cubit.state.adhanReciter, AdhanReciter.makah);
    expect(cubit.state.isBusy, isTrue);

    await cubit.scheduleNotifications(location: null);
    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.selectedCalculationMethod, CalculationMethod.karachi);
    expect(cubit.state.hijriOffset, 2);
    expect(cubit.state.notificationBehaviour, NotificationBehaviour.fullAdhan);
    expect(cubit.state.adhanReciter, AdhanReciter.makah);
    await cubit.close();
  });
}
