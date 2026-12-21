import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/schedule_fingerprint.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/services/adhan_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/services/notification_scheduler.dart';
import 'package:project_azkar/services/notification_service.dart';
import 'package:project_azkar/utils/enums.dart';

class _ScheduledEntry {
  final int id;
  final String? title;
  final String? body;
  final DateTime time;
  final NotificationBehaviour? notificationBehaviour;
  final AdhanReciter reciter;

  _ScheduledEntry(
    this.id,
    this.title,
    this.body,
    this.time,
    this.notificationBehaviour,
    this.reciter,
  );
}

/// TEST DOUBLE: Records scheduled alarms in memory without invoking platform channels.
class _FakeNotificationService extends NotificationService {
  String fakeTimezone = 'Africa/Cairo';
  bool hasPermissions = true;
  bool grantOnRequest = true;

  final List<_ScheduledEntry> scheduled = [];
  int cancelAllPendingCalls = 0;
  Duration artificialDelay = Duration.zero;
  int? throwOnScheduleCallNumber;
  int _scheduleAttempts = 0;

  @override
  Future<String> refreshLocalTimezone() async => fakeTimezone;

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
    NotificationBehaviour? notificationBehaviour,
    AdhanReciter reciter = AdhanReciter.naserAlQattamy,
  }) async {
    _scheduleAttempts++;
    if (throwOnScheduleCallNumber != null && _scheduleAttempts == throwOnScheduleCallNumber) {
      throw StateError('Simulated mid-batch schedule failure');
    }
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    scheduled.add(_ScheduledEntry(id, title, body, time, notificationBehaviour, reciter));
  }

  void resetLogs() {
    scheduled.clear();
    cancelAllPendingCalls = 0;
    _scheduleAttempts = 0;
  }
}

void main() {
  const cairoLocation = UserLocation(
    latitude: 30.0444,
    longitude: 31.2357,
    city: 'القاهرة',
    country: 'مصر',
    countryCode: 'EG',
    source: LocationSource.gps,
  );

  late _FakeNotificationService fakeNotif;
  late DateTime fakeNow;
  late double fakeDistance;
  late NotificationScheduler scheduler;

  setUp(() {
    CacheService.initForTesting();
    fakeNotif = _FakeNotificationService();
    fakeNow = DateTime(2026, 6, 1, 0, 5); // 12:05 AM -> all 6 prayers ahead
    fakeDistance = 0;
    scheduler = NotificationScheduler(
      AdhanService(),
      fakeNotif,
      nowProvider: () => fakeNow,
      distanceBetween: (_, _, _, _) => fakeDistance,
    );
  });

  test('schedules 7 days (<=56 notifications) and saves ScheduleFingerprint', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );

    // 7 * 6 prayers (42) + 7 * 2 azkar (14) = 56
    expect(fakeNotif.scheduled.length, 56);
    expect(
      fakeNotif.scheduled.where((e) => e.id >= 1000 && e.id <= 1045).length,
      42,
    );
    expect(
      fakeNotif.scheduled.where((e) => e.id >= 2000 && e.id <= 2014).length,
      14,
    );

    // Every scheduled time must be strictly after fakeNow
    expect(fakeNotif.scheduled.every((e) => e.time.isAfter(fakeNow)), isTrue);

    final fp = CacheService.getScheduleFingerprint();
    expect(fp, isNotNull);
    expect(fp!.lastScheduledDate, '2026-06-07');
    expect(fp.effectiveMethodName, CalculationMethod.egyptian.name);
    expect(fp.timezone, 'Africa/Cairo');
    expect(fp.prayersEnabled, isTrue);
    expect(fp.azkarEnabled, isTrue);
    expect(fp.notificationBehaviourName, NotificationBehaviour.systemDefault.name);
    expect(fp.adhanReciterName, AdhanReciter.naserAlQattamy.name);
  });

  test('skips past prayers on day 0 relative to now', () async {
    fakeNow = DateTime(2026, 6, 1, 23, 50); // After Isha on day 0
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: false,
    );

    // Day 0 prayers are in the past; days 1..6 (6 * 6 = 36) are scheduled
    expect(fakeNotif.scheduled.length, 36);
  });

  test('skips rescheduling and omits onWillReschedule when fingerprint is valid and !force', () async {
    int willRescheduleCalls = 0;
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      onWillReschedule: () => willRescheduleCalls++,
    );
    expect(willRescheduleCalls, 1);
    fakeNotif.resetLogs();

    // Advance 2 days (daysLeft = 4, still in 3..7) and move 5km (<20km)
    fakeNow = DateTime(2026, 6, 3, 10, 0);
    fakeDistance = 5000;

    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      onWillReschedule: () => willRescheduleCalls++,
    );

    expect(willRescheduleCalls, 1);
    expect(fakeNotif.scheduled, isEmpty);
    expect(fakeNotif.cancelAllPendingCalls, 0);
  });

  test('reschedules when method, timezone, distance, toggle, or daysLeft changes', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );

    // 1. Calculation method changed
    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: CalculationMethod.umm_al_qura,
      enablePrayers: true,
      enableAzkar: true,
    );
    expect(fakeNotif.scheduled, isNotEmpty);
    expect(
      CacheService.getScheduleFingerprint()!.effectiveMethodName,
      CalculationMethod.umm_al_qura.name,
    );

    // 2. Timezone changed
    fakeNotif.resetLogs();
    fakeNotif.fakeTimezone = 'Europe/London';
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: CalculationMethod.umm_al_qura,
      enablePrayers: true,
      enableAzkar: true,
    );
    expect(fakeNotif.scheduled, isNotEmpty);
    expect(CacheService.getScheduleFingerprint()!.timezone, 'Europe/London');

    // 3. Distance >= 20km
    fakeNotif.resetLogs();
    fakeDistance = 25000;
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: CalculationMethod.umm_al_qura,
      enablePrayers: true,
      enableAzkar: true,
    );
    expect(fakeNotif.scheduled, isNotEmpty);

    // 4. Hijri offset changed
    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: CalculationMethod.umm_al_qura,
      enablePrayers: true,
      enableAzkar: true,
      hijriOffset: 1,
    );
    expect(fakeNotif.scheduled, isNotEmpty);
    expect(CacheService.getScheduleFingerprint()!.hijriOffset, 1);

    // 5. Days left < 3 (lastScheduledDate is 2026-06-07; on 2026-06-05 daysLeft = 2)
    fakeDistance = 0;
    fakeNow = DateTime(2026, 6, 5, 10, 0);
    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: CalculationMethod.umm_al_qura,
      enablePrayers: true,
      enableAzkar: true,
      hijriOffset: 1,
    );
    expect(fakeNotif.scheduled, isNotEmpty);
    expect(CacheService.getScheduleFingerprint()!.lastScheduledDate, '2026-06-11');
  });

  test('turning Prayers OFF keeps Azkar scheduled and updates fingerprint', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );
    fakeNotif.resetLogs();

    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: false,
      enableAzkar: true,
    );

    expect(fakeNotif.cancelAllPendingCalls, 1);
    expect(fakeNotif.scheduled.length, 14);
    expect(fakeNotif.scheduled.every((e) => e.id >= 2000), isTrue);

    final fp = CacheService.getScheduleFingerprint()!;
    expect(fp.prayersEnabled, isFalse);
    expect(fp.azkarEnabled, isTrue);
  });

  test('location == null cancels everything and clears fingerprint', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );
    fakeNotif.resetLogs();

    await scheduler.sync(
      location: null,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );

    expect(fakeNotif.scheduled, isEmpty);
    expect(fakeNotif.cancelAllPendingCalls, 1);
    expect(CacheService.getScheduleFingerprint(), isNull);
  });

  test('DST calendar-day construction produces 7 distinct consecutive dates', () async {
    // Late evening around classic March DST transition
    fakeNow = DateTime(2026, 3, 27, 23, 55);
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: false,
    );

    // Days 1..6 after 2026-03-27 23:55 -> 6 distinct calendar dates (Mar 28..Apr 2)
    final scheduledDates = fakeNotif.scheduled
        .map((e) => ScheduleFingerprint.formatCalendarDate(e.time))
        .toSet();
    expect(scheduledDates.length, 6);
    expect(
      CacheService.getScheduleFingerprint()!.lastScheduledDate,
      '2026-04-02',
    );
  });

  test('serializes concurrent operations via operation queue', () async {
    fakeNotif.artificialDelay = const Duration(milliseconds: 5);

    await Future.wait([
      scheduler.sync(
        location: cairoLocation,
        selectedMethod: null,
        enablePrayers: true,
        enableAzkar: true,
        force: true,
      ),
      scheduler.sync(
        location: cairoLocation,
        selectedMethod: null,
        enablePrayers: false,
        enableAzkar: false,
        force: true,
      ),
    ]);

    expect(CacheService.getScheduleFingerprint(), isNull);
  });

  test('passes notificationBehaviour and adhanReciter to prayer alarms and invalidates fingerprint on changes', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.makah,
    );

    final prayerEntries = fakeNotif.scheduled.where((e) => e.id >= 1000 && e.id <= 1045);
    final azkarEntries = fakeNotif.scheduled.where((e) => e.id >= 2000 && e.id <= 2014);
    // Sunrise ('الشروق') intentionally stays systemDefault since it is not an Adhan prayer.
    final sunriseEntries = prayerEntries.where((e) => e.title == 'الشروق');
    final obligatoryEntries = prayerEntries.where((e) => e.title != 'الشروق');
    expect(sunriseEntries.length, 7);
    expect(
      sunriseEntries.every((e) => e.notificationBehaviour == NotificationBehaviour.systemDefault),
      isTrue,
    );
    expect(obligatoryEntries.length, 35);
    expect(
      obligatoryEntries.every((e) => e.notificationBehaviour == NotificationBehaviour.shortTakbeer),
      isTrue,
    );
    expect(obligatoryEntries.every((e) => e.reciter == AdhanReciter.makah), isTrue);
    expect(azkarEntries.every((e) => e.notificationBehaviour == null), isTrue);
    expect(
      CacheService.getScheduleFingerprint()!.notificationBehaviourName,
      NotificationBehaviour.shortTakbeer.name,
    );
    expect(
      CacheService.getScheduleFingerprint()!.adhanReciterName,
      AdhanReciter.makah.name,
    );

    // Same behaviour & reciter -> fingerprint still valid -> skip.
    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.makah,
    );
    expect(fakeNotif.scheduled, isEmpty);

    // Different reciter with custom behaviour -> fingerprint invalidated -> reschedules with new reciter.
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.shortTakbeer,
      adhanReciter: AdhanReciter.nakshabandi,
    );
    final reciterObligatory = fakeNotif.scheduled
        .where((e) => e.id >= 1000 && e.id <= 1045 && e.title != 'الشروق');
    expect(reciterObligatory.length, 35);
    expect(reciterObligatory.every((e) => e.reciter == AdhanReciter.nakshabandi), isTrue);

    // Different behaviour -> fingerprint invalidated -> reschedules with new behaviour & reciter.
    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.fullAdhan,
      adhanReciter: AdhanReciter.nakshabandi,
    );
    final updatedPrayers = fakeNotif.scheduled.where((e) => e.id >= 1000 && e.id <= 1045);
    final updatedSunrise = updatedPrayers.where((e) => e.title == 'الشروق');
    final updatedObligatory = updatedPrayers.where((e) => e.title != 'الشروق');
    expect(updatedPrayers.length, 42);
    expect(updatedSunrise.length, 7);
    expect(
      updatedSunrise.every((e) => e.notificationBehaviour == NotificationBehaviour.systemDefault),
      isTrue,
    );
    expect(updatedObligatory.length, 35);
    expect(
      updatedObligatory.every((e) => e.notificationBehaviour == NotificationBehaviour.fullAdhan),
      isTrue,
    );
    expect(updatedObligatory.every((e) => e.reciter == AdhanReciter.nakshabandi), isTrue);
  });

  test('changing adhanReciter does not invalidate fingerprint when notificationBehaviour is systemDefault', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
    );
    fakeNotif.resetLogs();

    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: false,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.makah,
    );

    expect(fakeNotif.scheduled, isEmpty);
    expect(fakeNotif.cancelAllPendingCalls, 0);
  });

  test('LEGACY MIGRATION: pre-v2.4 fingerprint JSON returns null so upgrade auto-reschedules', () {
    final legacyJson = <String, dynamic>{
      'lastScheduledDate': '2026-06-07',
      'latitude': 30.0444,
      'longitude': 31.2357,
      'effectiveMethodName': CalculationMethod.egyptian.name,
      'timezone': 'Africa/Cairo',
      'prayersEnabled': true,
      'azkarEnabled': false,
      'hijriOffset': 0,
      'prayerSoundName': NotificationBehaviour.fullAdhan.name,
    };

    expect(ScheduleFingerprint.tryFromJson(legacyJson), isNull);
  });

  test('mid-batch scheduling failure clears stale ScheduleFingerprint so next sync self-heals', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );
    expect(CacheService.getScheduleFingerprint(), isNotNull);

    fakeNotif.resetLogs();
    fakeNotif.throwOnScheduleCallNumber = 3;

    await expectLater(
      scheduler.sync(
        location: cairoLocation,
        selectedMethod: null,
        enablePrayers: true,
        enableAzkar: true,
        force: true,
      ),
      throwsA(isA<StateError>()),
    );
    expect(CacheService.getScheduleFingerprint(), isNull);

    // Subsequent non-forced sync sees missing fingerprint and rebuilds the full batch.
    fakeNotif.resetLogs();
    fakeNotif.throwOnScheduleCallNumber = null;
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: true,
      enableAzkar: true,
    );
    expect(fakeNotif.scheduled.length, 56);
    expect(CacheService.getScheduleFingerprint(), isNotNull);
  });

  test('changing notificationBehaviour or adhanReciter does not invalidate an Azkar-only ScheduleFingerprint', () async {
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: false,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.systemDefault,
      adhanReciter: AdhanReciter.naserAlQattamy,
    );
    expect(fakeNotif.scheduled.length, 14);

    fakeNotif.resetLogs();
    await scheduler.sync(
      location: cairoLocation,
      selectedMethod: null,
      enablePrayers: false,
      enableAzkar: true,
      notificationBehaviour: NotificationBehaviour.fullAdhan,
      adhanReciter: AdhanReciter.makah,
    );
    expect(fakeNotif.scheduled, isEmpty);
    expect(fakeNotif.cancelAllPendingCalls, 0);
  });
}
