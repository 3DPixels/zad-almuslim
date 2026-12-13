import 'package:adhan/adhan.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:project_azkar/data/models/preset_location.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/models/prayer_time_model.dart';

import '../../../data/repos/preset_locations_repo.dart';
import '../../../extensions/date_time_extensions.dart';
import '../../../services/adhan_service.dart';
import '../../../services/cache_service.dart';
import '../../../services/location_service.dart';

part 'prayer_times_state.dart';

/// Manages location resolution (cached, GPS, manual), prayer time calculation,
/// post-Adhan Iqamah windows, and background/resume recovery.
class PrayerTimesCubit extends Cubit<PrayerTimesState> {
  /// Matches leading/trailing commas and whitespace when cleaning geocoded city strings.
  static final RegExp _cityEdgeTrimRegex = RegExp(r'^[,،\s]+|[,،\s]+$');

  /// Handles OS location services, permissions, GPS coordinates, and reverse geocoding.
  final LocationService _locationService;

  /// Computes local astronomical prayer times.
  final AdhanService _adhanService;

  final DateTime Function() _nowProvider;
  bool _isFetching = false;
  int _fetchToken = 0;

  /// Timestamp when the active fetch started, used on resume to detect OS-stalled fetches (>= 5s).
  DateTime? _fetchStartedAt;

  /// Creates the cubit (via `BlocProvider` in `main()`) and triggers [initialize] unless [autoInit] is false in tests.
  PrayerTimesCubit(
    this._locationService,
    this._adhanService, {
    DateTime Function()? nowProvider,
    bool autoInit = true,
  }) : _nowProvider = nowProvider ?? DateTime.now,
       super(const PrayerTimesState()) {
    if (autoInit) {
      initialize();
    }
  }

  /// Emits [newState] only if this cubit has not already been disposed.
  ///
  /// Called internally after every async location/prayer calculation step.
  void _safeEmit(PrayerTimesState newState) {
    if (!isClosed) emit(newState);
  }

  /// Loads any cached location immediately, then fetches live GPS unless
  /// the user previously selected a manual location or first-launch permission isn't granted yet.
  ///
  /// Called once automatically from the constructor on app startup (`autoInit: true`).
  Future<void> initialize() async {
    // Persisted GPS or manual location, or null on first launch.
    final cached = CacheService.getUserLocation();
    if (cached != null) {
      final initialState = _buildStateWithPrayers(
        baseState: state.copyWith(
          location: cached,
          locationStatus: cached.source == LocationSource.manual
              ? LocationStatus.success
              : LocationStatus.initial,
        ),
        location: cached,
      ); // Combined initial state holding both cached location and calculated prayers.
      _safeEmit(initialState);

      // Stay in manual mode without querying GPS when the user explicitly picked a city.
      if (cached.source == LocationSource.manual) {
        return;
      }
    } else {
      // On first launch with no saved location, avoid firing the OS permission popup on cold start.
      try {
        final permission = await _locationService.checkPermission();
        if (isClosed) return;
        if (permission != LocationPermission.whileInUse &&
            permission != LocationPermission.always) {
          _safeEmit(state.copyWith(locationStatus: LocationStatus.awaitingSetup));
          return;
        }
      } catch (_) {
        if (!isClosed) {
          _safeEmit(state.copyWith(locationStatus: LocationStatus.awaitingSetup));
        }
        return;
      }
    }

    // Fetch live GPS (either on first launch if already permitted, or to refresh cached GPS).
    await _fetchGpsLocation(isManualRefresh: false);
  }

  /// Persists a manually chosen [city] and [country] as [LocationSource.manual],
  /// cancels any pending GPS fetch, and recalculates prayer times immediately.
  ///
  /// Called when the user taps a city inside `LocationPickerSheet`.
  Future<void> selectManualLocation({
    required PresetCountry country,
    required PresetCity city,
  }) async {
    // 1. Supersede any in-flight GPS fetch so a late callback never overwrites manual selection.
    _fetchToken++;
    _isFetching = false;
    _fetchStartedAt = null;

    // 2. Build and persist the manual UserLocation record.
    final manualLocation = UserLocation(
      latitude: city.latitude,
      longitude: city.longitude,
      city: city.nameAr,
      country: country.nameAr,
      countryCode: country.code,
      source: LocationSource.manual,
    );
    await CacheService.cacheUserLocation(manualLocation);

    // 3. Recalculate prayers and emit success atomically.
    final nextState = _buildStateWithPrayers(
      baseState: state.copyWith(
        locationStatus: LocationStatus.success,
        location: manualLocation,
        isManualRefresh: false,
      ),
      location: manualLocation,
    ); // Updated state with manual location and newly computed prayer times.
    _safeEmit(nextState);
  }

  /// Runs the GPS permission/position/geocoding pipeline and returns the resulting [LocationStatus].
  ///
  /// Called by [initialize], [refreshLocation], [useGpsLocation], and [onAppResumed].
  Future<LocationStatus> _fetchGpsLocation({
    required bool isManualRefresh,
    bool preserveManualOnFailure = false,
  }) async {
    // Guard against duplicate overlapping GPS requests.
    if (_isFetching) return LocationStatus.loading;

    // Register a new fetch generation token; stall timer starts only once GPS acquisition begins
    // so slow user responses on OS permission prompts are never mistaken for stalled GPS calls.
    final int token = ++_fetchToken;
    _isFetching = true;
    _fetchStartedAt = null;

    // Local helper to emit either a preserved manual success state or the raw GPS failure status.
    LocationStatus emitFailure(
      LocationStatus failureStatus, // Specific GPS/permission error encountered.
    ) {
      if (preserveManualOnFailure && state.location?.source == LocationSource.manual) {
        _safeEmit(state.copyWith(locationStatus: LocationStatus.success, isManualRefresh: false));
      } else {
        _safeEmit(state.copyWith(locationStatus: failureStatus, isManualRefresh: false));
      }
      return failureStatus;
    }

    try {
      // Transition UI into loading state (small spinner next to city, or empty placeholder if null).
      _safeEmit(
        state.copyWith(locationStatus: LocationStatus.loading, isManualRefresh: isManualRefresh),
      );

      final bool serviceEnabled = await _locationService.isServiceEnabled();
      if (isClosed || token != _fetchToken) return LocationStatus.error;
      if (!serviceEnabled) {
        return emitFailure(LocationStatus.serviceDisabled);
      }

      LocationPermission permission = await _locationService.checkPermission();
      if (isClosed || token != _fetchToken) return LocationStatus.error;

      if (permission == LocationPermission.denied) {
        permission = await _locationService.requestPermission();
        if (isClosed || token != _fetchToken) return LocationStatus.error;
        if (permission == LocationPermission.denied) {
          return emitFailure(LocationStatus.permissionDenied);
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return emitFailure(LocationStatus.permissionPermanentlyDenied);
      }

      // Start stall-detection clock only for actual GPS/geocoding I/O (after OS permission dialogs).
      _fetchStartedAt = _nowProvider();

      // Fetch GPS coordinates (pair manual pull-to-refresh with a 900ms min spinner duration).
      final Position? position; // Resolved GPS coordinates, or null on timeout/failure.
      if (isManualRefresh) {
        final results = await Future.wait<dynamic>([
          _locationService.getCurrentPosition(),
          Future<void>.delayed(const Duration(milliseconds: 900)),
        ]);
        position = results[0] as Position?;
      } else {
        position = await _locationService.getCurrentPosition();
      }
      if (isClosed || token != _fetchToken) return LocationStatus.error;

      if (position == null) {
        return emitFailure(LocationStatus.error);
      }

      // Reverse-geocode coordinates and resolve city/country/countryCode with nearby cache fallback.
      final Placemark? place = await _locationService.getPlacemark(
        position.latitude,
        position.longitude,
      ); // Arabic geocoded address metadata, or null when offline.
      if (isClosed || token != _fetchToken) return LocationStatus.error;

      final cached = CacheService.getUserLocation();
      final bool isNearCache =
          cached != null &&
          Geolocator.distanceBetween(
                cached.latitude,
                cached.longitude,
                position.latitude,
                position.longitude,
              ) <
              30000;

      final (:location, :shouldCache) = _resolveLocation(
        position: position,
        place: place,
        cached: cached,
        isNearCache: isNearCache,
      );
      // Verify fetch token BEFORE writing to disk so a superseded GPS call can never race manual cache writes.
      if (isClosed || token != _fetchToken) return LocationStatus.error;

      if (shouldCache) {
        await CacheService.cacheUserLocation(location);
        if (isClosed || token != _fetchToken) return LocationStatus.error;
      }

      // Calculate prayers for the resolved location and emit everything atomically.
      final nextState = _buildStateWithPrayers(
        baseState: state.copyWith(locationStatus: LocationStatus.success, location: location),
        location: location,
      );
      _safeEmit(nextState);
      return LocationStatus.success;
    } catch (_) {
      if (!isClosed && token == _fetchToken) {
        return emitFailure(LocationStatus.error);
      }
      return LocationStatus.error;
    } finally {
      // Release fetch lock and clear manual-refresh flag only if this token is still the active fetch.
      if (token == _fetchToken) {
        _isFetching = false;
        _fetchStartedAt = null;
        if (!isClosed && state.isManualRefresh) {
          _safeEmit(state.copyWith(isManualRefresh: false));
        }
      }
    }
  }

  /// Pure helper that resolves clean city/country/countryCode strings from [place] or nearby [cached] data
  /// and indicates whether the resolved record should be persisted to [CacheService].
  ///
  /// Called internally by [_fetchGpsLocation] once GPS coordinates succeed.
  ({UserLocation location, bool shouldCache}) _resolveLocation({
    required Position position, // Live GPS coordinates returned by Geolocator.
    required Placemark? place, // Reverse-geocoded address metadata, or null if offline.
    required UserLocation? cached, // Previously saved location on disk, if any.
    required bool isNearCache, // True when live GPS is < 30 km from cached coordinates.
  }) {
    // Case 1: Online reverse geocoding returned at least one usable address field.
    if (place != null) {
      final String rawCity = (place.locality != null && place.locality!.trim().isNotEmpty)
          ? place.locality!
          : (place.administrativeArea ?? '');

      String city = rawCity
          .replaceAll('محافظة', '')
          .replaceAll('منطقة', '')
          .replaceAll(_cityEdgeTrimRegex, '')
          .trim();

      final String rawCountry = place.country?.trim() ?? '';
      final String? rawCode = place.isoCountryCode?.trim();
      final String? normalizedCode = (rawCode != null && rawCode.isNotEmpty)
          ? rawCode.toUpperCase()
          : null;

      // If the geocoder returned a completely empty Placemark, fall through to the offline
      // fallback chain (nearby cache -> nearest preset city -> non-cached placeholder) so good
      // cached cities on disk are never overwritten.
      if (city.isNotEmpty || rawCountry.isNotEmpty || normalizedCode != null) {
        final nearestFallback = (city.isEmpty || rawCountry.isEmpty || normalizedCode == null) &&
                !(cached != null && isNearCache)
            ? PresetLocationsRepo.findNearestCity(position.latitude, position.longitude)
            : null;

        if (city.isEmpty) {
          city = (cached != null && isNearCache)
              ? cached.city
              : (nearestFallback?.city.nameAr ?? 'موقعك الحالي');
        }

        final String country = rawCountry.isNotEmpty
            ? rawCountry
            : ((cached != null && isNearCache)
                  ? cached.country
                  : (nearestFallback?.country.nameAr ?? 'غير معروف'));

        final String? countryCode =
            normalizedCode ??
            ((cached != null && isNearCache) ? cached.countryCode : nearestFallback?.country.code);

        final hasKnownPlace = city != 'موقعك الحالي' || country != 'غير معروف';
        final resolved = UserLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          city: city,
          country: country,
          countryCode: countryCode,
          source: LocationSource.gps,
        ); // Live GPS location ready to persist when at least city or country is known.
        return (location: resolved, shouldCache: hasKnownPlace);
      }
    }

    // Case 2: Offline, but user is still within 30 km of cached spot -> preserve known names & countryCode.
    if (cached != null && isNearCache) {
      final resolved = cached.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        source: LocationSource.gps,
      ); // Updated coordinates paired with cached city/country/countryCode.
      return (location: resolved, shouldCache: true);
    }

    // Case 2b: Offline / HMS device without Geocoder backend -> match nearest preset city within 100 km.
    final nearestMatch = PresetLocationsRepo.findNearestCity(position.latitude, position.longitude);
    if (nearestMatch != null) {
      final resolved = UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        city: nearestMatch.city.nameAr,
        country: nearestMatch.country.nameAr,
        countryCode: nearestMatch.country.code,
        source: LocationSource.gps,
      );
      return (location: resolved, shouldCache: true);
    }

    // Case 3: Offline and no nearby cache or preset match -> use live coords without overwriting good cache on disk.
    return (
      location: UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        city: 'موقعك الحالي',
        country: 'غير معروف',
        source: LocationSource.gps,
      ),
      shouldCache: false,
    );
  }

  /// Recalculates prayer times and current/next prayer state for the active location
  /// using the latest calculation method and Hijri offset persisted in [CacheService].
  ///
  /// Called by `HomePage`'s `BlocListener<SettingsCubit>` when method/Hijri offset changes,
  /// by `SummaryCard`'s `TimeRemainingContainer.onTimerComplete` when a prayer countdown hits 0,
  /// and by [onAppResumed] to refresh across midnight/background pauses.
  void calculatePrayers() {
    // Skip calculation cleanly when no location exists yet.
    final location = state.location;
    if (location == null) return;

    _safeEmit(_buildStateWithPrayers(baseState: state, location: location));
  }

  /// Pure helper that computes prayer rows, post-Adhan status, and countdown target
  /// on top of [baseState] so callers can emit location + prayers in one atomic update.
  ///
  /// Called by [initialize], [selectManualLocation], [_fetchGpsLocation], and [calculatePrayers].
  PrayerTimesState _buildStateWithPrayers({
    required PrayerTimesState
    baseState, // State envelope carrying the desired locationStatus & location.
    required UserLocation
    location, // Non-null location whose coordinates & countryCode drive prayer calculation.
  }) {
    // 1. Resolve current clock, cached calculation method & Hijri offset, and today's prayer times.
    final now = _nowProvider();
    final effectiveSelectedMethod = CacheService.getCalculationMethod();
    final hijriOffset = CacheService.getHijriOffset();

    final todayPrayers = _adhanService.getPrayersForDate(
      location.latitude,
      location.longitude,
      now,
      countryCode: location.countryCode,
      selectedMethod: effectiveSelectedMethod,
      hijriOffset: hijriOffset,
    );

    // 2. Build the ordered 6-slot UI model list (Fajr through Isha).
    final List<PrayerTimeModel> allPrayers = [
      PrayerTimeModel(
        name: 'صلاة الفجر',
        timeString: todayPrayers.fajr.format12Hour(),
        time: todayPrayers.fajr,
      ),
      PrayerTimeModel(
        name: 'الشروق',
        timeString: todayPrayers.sunrise.format12Hour(),
        time: todayPrayers.sunrise,
      ),
      PrayerTimeModel(
        name: now.weekday == DateTime.friday ? 'صلاة الجمعة' : 'صلاة الظهر',
        timeString: todayPrayers.dhuhr.format12Hour(),
        time: todayPrayers.dhuhr,
      ),
      PrayerTimeModel(
        name: 'صلاة العصر',
        timeString: todayPrayers.asr.format12Hour(),
        time: todayPrayers.asr,
      ),
      PrayerTimeModel(
        name: 'صلاة المغرب',
        timeString: todayPrayers.maghrib.format12Hour(),
        time: todayPrayers.maghrib,
      ),
      PrayerTimeModel(
        name: 'صلاة العشاء',
        timeString: todayPrayers.isha.format12Hour(),
        time: todayPrayers.isha,
      ),
    ];

    // 3. Determine current prayer, next prayer, and whether we are inside the 25-min post-Adhan window.
    final Prayer currentPrayer = todayPrayers.currentPrayerByDateTime(now);
    final Prayer nextPrayer = todayPrayers.nextPrayerByDateTime(
      now,
    ); // Upcoming prayer today, or Prayer.none after Isha.

    bool isPostAdhan = false; // True when within 25 mins after Adhan (excluding Sunrise).
    DateTime? timerTarget; // Target timestamp handed to TimeRemainingContainer.
    int activeListIndex = -1; // Index (0..5) of the active prayer row.

    // Check Iqamah window (25 mins after Adhan for the 5 obligatory prayers).
    if (currentPrayer != Prayer.none && currentPrayer != Prayer.sunrise) {
      final currentPrayerTime = todayPrayers.timeForPrayer(currentPrayer);
      if (currentPrayerTime != null && now.difference(currentPrayerTime).inMinutes < 25) {
        final idx = allPrayers.indexWhere(
          (p) => p.time == currentPrayerTime,
        ); // Matching slot index in allPrayers.
        if (idx >= 0 && idx < allPrayers.length) {
          isPostAdhan = true;
          timerTarget = currentPrayerTime;
          activeListIndex = idx;
        }
      }
    }

    // 4. Outside the post-Adhan window, target either the next prayer today or tomorrow's Fajr after Isha.
    if (!isPostAdhan) {
      if (nextPrayer == Prayer.none) {
        // After Isha -> reset day, target tomorrow's Fajr.
        final tomorrowDate = DateTime(now.year, now.month, now.day + 1);
        final tomorrow = _adhanService.getPrayersForDate(
          location.latitude,
          location.longitude,
          tomorrowDate,
          countryCode: location.countryCode,
          selectedMethod: effectiveSelectedMethod,
          hijriOffset: hijriOffset,
        ); // Tomorrow's calculated prayer times.
        timerTarget = tomorrow.fajr;
        activeListIndex = 0;
      } else {
        timerTarget = todayPrayers.timeForPrayer(nextPrayer);
        final idx = allPrayers.indexWhere(
          (p) => p.time == timerTarget,
        ); // Matching upcoming slot index.
        if (idx >= 0 && idx < allPrayers.length) {
          activeListIndex = idx;
        }
      }
    }

    // 5. Mark each prayer slot as passed or current for SummaryCard styling.
    final updatedList = allPrayers.asMap().entries.map((entry) {
      final int idx = entry.key; // Slot index 0..5.
      final PrayerTimeModel p = entry.value; // Prayer item at index idx.

      bool passed = false; // True if this prayer already happened earlier today.
      bool current = false; // True if this prayer is currently active/upcoming.

      if (isPostAdhan) {
        passed = idx < activeListIndex;
        current = idx == activeListIndex;
      } else if (activeListIndex == 0 && nextPrayer == Prayer.none) {
        // DAY RESET LOGIC: After Isha, none of today's prayers should appear passed.
        passed = false;
        current = idx == 0;
      } else if (activeListIndex >= 0) {
        passed = idx < activeListIndex;
        current = idx == activeListIndex;
      }

      return p.copyWith(isPassed: passed, isCurrent: current);
    }).toList(); // Final prayer rows with UI highlight flags set.

    // Stamp calculated prayer fields onto baseState.
    return baseState.copyWith(
      prayers: updatedList,
      timerTarget: timerTarget,
      isPostAdhan: isPostAdhan,
      currentPrayerIndex: activeListIndex,
    );
  }

  /// Pull-to-refresh or explicit retry to fetch live GPS and force notification schedule sync.
  /// If currently in manual mode and GPS fails, preserves the manual location.
  ///
  /// Called by `Body`'s `CupertinoSliverRefreshControl.onRefresh` when the user pulls down on Home.
  Future<LocationStatus> refreshLocation() async {
    return _fetchGpsLocation(
      isManualRefresh: true,
      preserveManualOnFailure: state.location?.source == LocationSource.manual,
    );
  }

  /// Explicitly switches back to live GPS (or retries GPS). Preserves any existing manual
  /// location if GPS is unavailable.
  ///
  /// Called from the welcome location dialog, `SummaryCard`'s empty-state action buttons,
  /// `SettingsDialogs.showLocationRequired`, and `LocationPickerSheet`'s GPS card.
  Future<LocationStatus> useGpsLocation() async {
    return _fetchGpsLocation(
      isManualRefresh: false,
      preserveManualOnFailure: state.location?.source == LocationSource.manual,
    );
  }

  /// Recovers from stale in-flight fetches, refreshes prayers across day boundaries,
  /// and retries silently if the user enabled location service or permissions in OS Settings.
  ///
  /// Called by `HomePage.didChangeAppLifecycleState` when `AppLifecycleState.resumed` fires.
  Future<void> onAppResumed() async {
    // 1. Exit safely if cubit is already closed.
    if (isClosed) return;

    // 2. Refresh prayers immediately so overnight/long background pauses never show stale flags.
    if (state.location != null) {
      calculatePrayers();
    }

    // 3. Supersede any GPS request that stayed pending >= 5s (likely frozen by OS backgrounding).
    if (_isFetching &&
        _fetchStartedAt != null &&
        _nowProvider().difference(_fetchStartedAt!) >= const Duration(seconds: 5)) {
      _fetchToken++;
      _isFetching = false;
      _fetchStartedAt = null;

      if (state.location?.source == LocationSource.manual) {
        _safeEmit(state.copyWith(locationStatus: LocationStatus.success, isManualRefresh: false));
      } else {
        await _fetchGpsLocation(isManualRefresh: false);
      }
      return;
    }

    // 4. Silently recover if a previous permission/service error (or awaitingSetup) was resolved in OS Settings.
    final isRecoverableError =
        state.locationStatus == LocationStatus.awaitingSetup ||
        state.locationStatus == LocationStatus.serviceDisabled ||
        state.locationStatus == LocationStatus.permissionDenied ||
        state.locationStatus ==
            LocationStatus
                .permissionPermanentlyDenied; // True when user may have fixed GPS in Settings.

    if (!_isFetching && state.location?.source != LocationSource.manual && isRecoverableError) {
      try {
        final enabled = await _locationService
            .isServiceEnabled(); // Re-check OS location toggle silently.
        final permission = await _locationService
            .checkPermission(); // Re-check permission silently (no dialog).
        if (isClosed) return;

        if (enabled &&
            (permission == LocationPermission.whileInUse ||
                permission == LocationPermission.always)) {
          await _fetchGpsLocation(isManualRefresh: false);
        } else if (state.locationStatus == LocationStatus.serviceDisabled && enabled) {
          // On first launch with Location Service OFF, _fetchGpsLocation() exits at serviceDisabled
          // before ever calling requestPermission() (so permission is still `denied`). Once Location
          // Service is turned ON and the user returns, resume fetching so permission + GPS proceed.
          await _fetchGpsLocation(isManualRefresh: false);
        }
      } catch (_) {}
    }
  }
}
