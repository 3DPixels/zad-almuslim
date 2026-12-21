import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/cubits/prayer_times_cubit.dart';
import 'package:project_azkar/pages/settings/cubits/settings_cubit.dart';
import 'package:project_azkar/pages/settings/notification_settings_page.dart';
import 'package:project_azkar/pages/settings/settings_view.dart';
import 'package:project_azkar/pages/settings/widgets/notification_behaviour_selector.dart';
import 'package:project_azkar/services/adhan_service.dart';
import 'package:project_azkar/services/audio_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/services/location_service.dart';
import 'package:project_azkar/services/notification_scheduler.dart';
import 'package:project_azkar/services/notification_service.dart';
import 'package:project_azkar/utils/app_sounds.dart';
import 'package:project_azkar/utils/enums.dart';
import 'package:project_azkar/widgets/audio_visualizer_bars.dart';

/// TEST DOUBLE: In-memory [AudioService] recording raw-resource previews and lifecycle calls.
class _FakeAudioService implements AudioService {
  final StreamController<void> _completedController = StreamController<void>.broadcast();
  final List<String> playedRawResources = [];
  int stopCalls = 0;
  int disposeCalls = 0;
  bool _playing = false;

  @override
  Stream<void> get onCompletedStream => _completedController.stream;

  @override
  bool get isPlaying => _playing;

  @override
  Future<bool> playAsset(String assetPath, {double speed = 1.0}) async {
    _playing = true;
    return true;
  }

  @override
  Future<bool> playRawResource(String resourceName, {double speed = 1.0}) async {
    playedRawResources.add(resourceName);
    _playing = true;
    return true;
  }

  @override
  Future<void> play() async {
    _playing = true;
  }

  @override
  Future<void> pause() async {
    _playing = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _playing = false;
  }

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    disposeCalls++;
    _playing = false;
    await _completedController.close();
  }

  /// Closes the test stream controller during harness teardown without incrementing [disposeCalls].
  Future<void> closeControllerForTest() => _completedController.close();
}

/// TEST DOUBLE: Controllable [NotificationService] stub with optional [scheduleGate]
/// for asserting in-flight loading UI before apply finishes.
class _StubNotificationService extends NotificationService {
  bool hasPermissions = true;
  bool grantOnRequest = true;
  int scheduledCount = 0;
  int cancelCalls = 0;
  Completer<void>? scheduleGate;
  final List<(String?, NotificationBehaviour?, AdhanReciter)> scheduledRecords = [];

  @override
  Future<String> refreshLocalTimezone() async => 'Africa/Cairo';

  @override
  Future<bool> checkPermissions() async => hasPermissions;

  @override
  Future<bool> requestPermissions() async => grantOnRequest;

  @override
  Future<void> cancelAllPendingNotifications() async {
    cancelCalls++;
    if (scheduleGate != null && !scheduleGate!.isCompleted) {
      await scheduleGate!.future;
    }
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
    scheduledCount++;
    scheduledRecords.add((title, notificationBehaviour, reciter));
  }
}

/// TEST HARNESS: Creates cubits inside `testWidgets`'s `FakeAsync` zone so microtasks flush with `pump()`.
class _TestHarness {
  final _FakeAudioService audioService;
  final _StubNotificationService notifService;
  final SettingsCubit settingsCubit;
  final PrayerTimesCubit prayerTimesCubit;

  _TestHarness({
    required this.audioService,
    required this.notifService,
    required this.settingsCubit,
    required this.prayerTimesCubit,
  });

  static const manualCairo = UserLocation(
    latitude: 30.0444,
    longitude: 31.2357,
    city: 'القاهرة',
    country: 'مصر',
    countryCode: 'EG',
    source: LocationSource.manual,
  );

  static Future<_TestHarness> pumpSettingsApp(WidgetTester tester) async {
    CacheService.initForTesting();
    await CacheService.cacheUserLocation(manualCairo);

    final audioService = _FakeAudioService();
    final notifService = _StubNotificationService();
    final scheduler = NotificationScheduler(
      AdhanService(),
      notifService,
      nowProvider: () => DateTime(2026, 6, 1, 0, 5),
      distanceBetween: (_, _, _, _) => 0,
    );
    final settingsCubit = SettingsCubit(scheduler, notifService);
    final prayerTimesCubit = PrayerTimesCubit(
      LocationService(),
      AdhanService(),
      nowProvider: () => DateTime(2026, 6, 1, 0, 5),
      autoInit: false,
    );
    await prayerTimesCubit.initialize();
    await settingsCubit.scheduleNotifications(location: manualCairo);

    await tester.pumpWidget(
      RepositoryProvider<AudioService>.value(
        value: audioService,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<SettingsCubit>.value(value: settingsCubit),
            BlocProvider<PrayerTimesCubit>.value(value: prayerTimesCubit),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: SettingsPage()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    return _TestHarness(
      audioService: audioService,
      notifService: notifService,
      settingsCubit: settingsCubit,
      prayerTimesCubit: prayerTimesCubit,
    );
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settingsCubit.close();
    await prayerTimesCubit.close();
    await audioService.closeControllerForTest();
  }
}

void main() {
  testWidgets('SettingsPage navigates to NotificationSettingsPage and keeps main toggles extracted', (
    tester,
  ) async {
    final h = await _TestHarness.pumpSettingsApp(tester);
    try {
      expect(find.text('الإشعارات'), findsOneWidget);
      expect(find.text('تفعيل إشعارات الصلاة'), findsNothing);
      expect(find.text('أذكار الصباح والمساء'), findsNothing);

      await tester.tap(find.text('الإشعارات'));
      await tester.pumpAndSettle();

      expect(find.byType(NotificationSettingsPage), findsOneWidget);
      expect(find.byType(NotificationBehaviourSelector), findsOneWidget);
      expect(find.text('إعدادات الإشعارات'), findsOneWidget);
      expect(find.text('تفعيل إشعارات الصلاة'), findsOneWidget);
      expect(find.text('أذكار الصباح والمساء'), findsOneWidget);
      expect(find.text('صوت المؤذن'), findsOneWidget);

      // Leaving without unsaved changes pops immediately with no dialog.
      await tester.tap(find.byIcon(Icons.arrow_back_ios));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationSettingsPage), findsNothing);
      expect(find.text('تغييرات غير محفوظة'), findsNothing);
    } finally {
      await h.dispose(tester);
    }
  });

  testWidgets(
    'segmented buttons do not play audio, reciter dialog previews matching clip, and Apply saves without popping',
    (tester) async {
      final h = await _TestHarness.pumpSettingsApp(tester);
      try {
        await tester.tap(find.text('الإشعارات'));
        await tester.pumpAndSettle();

        // Initially systemDefault -> reciter tile is disabled.
        final reciterTileBefore = tester.widget<ListTile>(
          find.ancestor(of: find.text('صوت المؤذن'), matching: find.byType(ListTile)),
        );
        expect(reciterTileBefore.enabled, isFalse);

        // Enable switches in draft -> still zero scheduled alarms.
        await tester.tap(find.text('تفعيل إشعارات الصلاة'));
        await tester.pump();
        await tester.tap(find.text('أذكار الصباح والمساء'));
        await tester.pump();
        expect(h.notifService.scheduledCount, 0);

        // Selecting segmented options does NOT play audio.
        await tester.tap(find.text('تكبير قصير'));
        await tester.pump();
        expect(h.audioService.playedRawResources, isEmpty);
        expect(find.byType(AudioVisualizerBars), findsNothing);

        // Reciter dialog previews short clip when shortTakbeer is selected.
        await tester.tap(find.text('صوت المؤذن'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('أذان مكة المكرمة'));
        await tester.pump();
        expect(h.audioService.playedRawResources, [AppSounds.adhanMakahShort]);
        expect(find.byType(AudioVisualizerBars), findsOneWidget);

        // Confirming reciter stops preview and updates draft without scheduling yet.
        await tester.tap(find.text('اختيار'));
        await tester.pumpAndSettle();
        expect(h.audioService.stopCalls, greaterThanOrEqualTo(1));
        expect(find.text('أذان مكة المكرمة'), findsOneWidget);
        expect(h.notifService.scheduledCount, 0);

        // Switching to fullAdhan does NOT play audio on the segmented button.
        await tester.tap(find.text('أذان كامل'));
        await tester.pump();
        expect(h.audioService.playedRawResources, [AppSounds.adhanMakahShort]);

        // Opening reciter dialog under fullAdhan previews full clip.
        await tester.tap(find.text('صوت المؤذن'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('سيد النقشبندي'));
        await tester.pump();
        expect(h.audioService.playedRawResources.last, AppSounds.adhanNakshabandi);
        await tester.tap(find.text('اختيار'));
        await tester.pumpAndSettle();

        // Hold scheduling behind a gate to assert progress indicator while applying.
        final gate = Completer<void>();
        h.notifService.scheduleGate = gate;

        try {
          await tester.tap(find.text('تطبيق'));
          await tester.pump();
          await tester.pump();
          expect(find.byType(LinearProgressIndicator), findsOneWidget);
          expect(find.text('جاري التطبيق...'), findsOneWidget);
        } finally {
          if (!gate.isCompleted) gate.complete();
        }

        // Release scheduling -> applies once, shows confirmation snackbar, and STAYS on page.
        await tester.pumpAndSettle();

        expect(find.byType(NotificationSettingsPage), findsOneWidget);
        expect(find.text('تم حفظ إعدادات الإشعارات'), findsOneWidget);
        expect(h.notifService.cancelCalls, 1);
        expect(h.notifService.scheduledCount, 56);
        expect(h.settingsCubit.state.prayerNotifications, isTrue);
        expect(h.settingsCubit.state.morningNightAzkarNotifications, isTrue);
        expect(h.settingsCubit.state.notificationBehaviour, NotificationBehaviour.fullAdhan);
        expect(h.settingsCubit.state.adhanReciter, AdhanReciter.nakshabandi);
        expect(h.audioService.disposeCalls, 0);

        // Drain AppSnackBar entrance/dismiss timers before popping back.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // Pressing back after Apply now pops immediately with no unsaved dialog.
        await tester.tap(find.byIcon(Icons.arrow_back_ios));
        await tester.pumpAndSettle();
        expect(find.byType(NotificationSettingsPage), findsNothing);
        expect(find.text('تغييرات غير محفوظة'), findsNothing);
      } finally {
        await h.dispose(tester);
      }
    },
  );

  testWidgets(
    'leaving with unsaved changes prompts dialog; discard pops without saving and apply saves then pops',
    (tester) async {
      final h = await _TestHarness.pumpSettingsApp(tester);
      try {
        // --- Case 1: Discard unsaved changes ---
        await tester.tap(find.text('الإشعارات'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('تفعيل إشعارات الصلاة'));
        await tester.pump();
        await tester.tap(find.text('أذان كامل'));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.arrow_back_ios));
        await tester.pumpAndSettle();

        expect(find.text('تغييرات غير محفوظة'), findsOneWidget);
        await tester.tap(find.text('تجاهل'));
        await tester.pumpAndSettle();

        expect(find.byType(NotificationSettingsPage), findsNothing);
        expect(h.settingsCubit.state.prayerNotifications, isFalse);
        expect(
          h.settingsCubit.state.notificationBehaviour,
          NotificationBehaviour.systemDefault,
        );
        expect(h.notifService.scheduledCount, 0);
        expect(h.audioService.disposeCalls, 0);

        // --- Case 2: Apply from unsaved-changes dialog pops back once applied ---
        await tester.tap(find.text('الإشعارات'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('أذكار الصباح والمساء'));
        await tester.pump();

        await tester.tap(find.byIcon(Icons.arrow_back_ios));
        await tester.pumpAndSettle();

        expect(find.text('تغييرات غير محفوظة'), findsOneWidget);
        await tester.tap(
          find.descendant(of: find.byType(AlertDialog), matching: find.text('تطبيق')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NotificationSettingsPage), findsNothing);
        expect(h.settingsCubit.state.morningNightAzkarNotifications, isTrue);
        expect(h.notifService.scheduledCount, 14);
        expect(h.audioService.disposeCalls, 0);
      } finally {
        await h.dispose(tester);
      }
    },
  );

  testWidgets('selecting systemDefault disables reciter tile', (tester) async {
    final h = await _TestHarness.pumpSettingsApp(tester);
    try {
      await tester.tap(find.text('الإشعارات'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('تكبير قصير'));
      await tester.pump();
      final enabledTile = tester.widget<ListTile>(
        find.ancestor(of: find.text('صوت المؤذن'), matching: find.byType(ListTile)),
      );
      expect(enabledTile.enabled, isTrue);

      await tester.tap(find.text('صوت النظام'));
      await tester.pumpAndSettle();

      final disabledTile = tester.widget<ListTile>(
        find.ancestor(of: find.text('صوت المؤذن'), matching: find.byType(ListTile)),
      );
      expect(disabledTile.enabled, isFalse);
    } finally {
      await h.dispose(tester);
    }
  });
}
