import 'package:adhan/adhan.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:project_azkar/data/models/preset_location.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/models/prayer_time_model.dart';

import '../../../services/adhan_service.dart';
import '../../../services/cache_service.dart';
import '../../../services/location_service.dart';

part 'prayer_times_state.dart';

class PrayerTimesCubit extends Cubit<PrayerTimesState> {
  /// Handles OS location services, permissions, GPS coordinates, and reverse geocoding.
  final LocationService _locationService;

  /// Computes local prayer times and formats display strings.
  final AdhanService _adhanService;

  /// Clock seam defaulting to [DateTime.now] in production and injectable in tests.
  final DateTime Function() _nowProvider;

  /// True while a GPS fetch is actively in progress to prevent duplicate parallel fetches.
  bool _isFetching = false;

  /// Monotonically increasing generation ID; invalidates late callbacks from superseded/backgrounded fetches.
  int _fetchToken = 0;

  /// Timestamp when the active fetch started, used on resume to detect OS-stalled fetches (>= 5s).
  DateTime? _fetchStartedAt;

  PrayerTimesCubit(
    this._locationService,
    this._adhanService, {
    /// Optional clock override for deterministic unit tests (defaults to [DateTime.now]).
    DateTime Function()? nowProvider,
    /// Automatically loads cache & starts GPS on construction in production; set false in tests for manual control.
    bool autoInit = true,
  }) : _nowProvider = nowProvider ?? DateTime.now,
       super(const PrayerTimesState()) {
    if (autoInit) {
      initialize();
    }
  }

  void _safeEmit(PrayerTimesState newState) {
    if (!isClosed) emit(newState);
  }

  /// Loads any cached location immediately, then fetches live GPS unless
  /// the user previously selected a manual location.
  Future<void> initialize() async {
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
      );
      _safeEmit(initialState);

      if (cached.source == LocationSource.manual) {
        return;
      }
    }

    await _fetchGpsLocation(isManualRefresh: false);
  }

  /// Persists a manually chosen [city] and [country] as [LocationSource.manual],
  /// cancels any pending GPS fetch, and recalculates prayer times immediately.
  Future<void> selectManualLocation({
    required PresetCountry country,
    required PresetCity city,
  }) async {
    // Supersede any in-flight GPS fetch so a late callback never overwrites manual selection.
    _fetchToken++;
    _isFetching = false;
    _fetchStartedAt = null;

    final manualLocation = UserLocation(
      latitude: city.latitude,
      longitude: city.longitude,
      city: city.nameAr,
      country: country.nameAr,
      countryCode: country.code,
      source: LocationSource.manual,
    );

    await CacheService.cacheUserLocation(manualLocation);

    final nextState = _buildStateWithPrayers(
      baseState: state.copyWith(
        locationStatus: LocationStatus.success,
        location: manualLocation,
        isManualRefresh: false,
      ),
      location: manualLocation,
    );
    _safeEmit(nextState);
  }

  /// Runs the GPS permission/position/geocoding pipeline and returns the resulting [LocationStatus].
  /// [isManualRefresh] keeps the pull-to-refresh indicator visible briefly (~900ms)
  /// and marks state so [HomePage] forces a fresh notification schedule sync.
  /// When [preserveManualOnFailure] is true, GPS failures keep the active manual city
  /// in [LocationStatus.success] instead of exposing an error banner/dialog.
  Future<LocationStatus> _fetchGpsLocation({
    required bool isManualRefresh,
    bool preserveManualOnFailure = false,
  }) async {
    if (_isFetching) return LocationStatus.loading;

    final int token = ++_fetchToken;
    _isFetching = true;
    _fetchStartedAt = _nowProvider();

    LocationStatus emitFailure(LocationStatus failureStatus) {
      if (preserveManualOnFailure &&
          state.location?.source == LocationSource.manual) {
        _safeEmit(
          state.copyWith(
            locationStatus: LocationStatus.success,
            isManualRefresh: false,
          ),
        );
      } else {
        _safeEmit(state.copyWith(locationStatus: failureStatus));
      }
      return failureStatus;
    }

    try {
      _safeEmit(
        state.copyWith(
          locationStatus: LocationStatus.loading,
          isManualRefresh: isManualRefresh,
        ),
      );

      // 1. Check Location Service
      final bool serviceEnabled = await _locationService.isServiceEnabled();
      if (isClosed || token != _fetchToken) return LocationStatus.error;
      if (!serviceEnabled) {
        return emitFailure(LocationStatus.serviceDisabled);
      }

      // 2. Check & Request Permissions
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

      // 3. Fetch Position (keep pull-to-refresh spinner visible briefly so UX feels responsive)
      final Position? position;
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

      // 4. Reverse Geocode & Resolve Names
      final Placemark? place = await _locationService.getPlacemark(
        position.latitude,
        position.longitude,
      );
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

      final UserLocation resolvedLocation = await _resolveAndCacheLocation(
        position: position,
        place: place,
        cached: cached,
        isNearCache: isNearCache,
      );
      if (isClosed || token != _fetchToken) return LocationStatus.error;

      // 5. Calculate Prayers & Emit Atomically
      final nextState = _buildStateWithPrayers(
        baseState: state.copyWith(
          locationStatus: LocationStatus.success,
          location: resolvedLocation,
        ),
        location: resolvedLocation,
      );
      _safeEmit(nextState);
      return LocationStatus.success;
    } catch (_) {
      if (!isClosed && token == _fetchToken) {
        return emitFailure(LocationStatus.error);
      }
      return LocationStatus.error;
    } finally {
      if (token == _fetchToken) {
        _isFetching = false;
        _fetchStartedAt = null;
        if (!isClosed && state.isManualRefresh) {
          _safeEmit(state.copyWith(isManualRefresh: false));
        }
      }
    }
  }

  /// Resolves clean city/country/countryCode strings from [place] or nearby [cached] data
  /// and persists valid results to [CacheService].
  Future<UserLocation> _resolveAndCacheLocation({
    required Position position,
    required Placemark? place,
    required UserLocation? cached,
    required bool isNearCache,
  }) async {
    if (place != null) {
      final String rawCity =
          (place.locality != null && place.locality!.trim().isNotEmpty)
          ? place.locality!
          : (place.administrativeArea ?? '');

      String city = rawCity
          .replaceAll('محافظة', '')
          .replaceAll('منطقة', '')
          .replaceAll(RegExp(r'^[,،\s]+|[,،\s]+$'), '')
          .trim();

      if (city.isEmpty) {
        city = (cached != null && isNearCache) ? cached.city : 'موقعك الحالي';
      }

      final String country =
          (place.country != null && place.country!.trim().isNotEmpty)
          ? place.country!.trim()
          : ((cached != null && isNearCache) ? cached.country : 'غير معروف');

      final rawCode = place.isoCountryCode?.trim();
      final String? countryCode = (rawCode != null && rawCode.isNotEmpty)
          ? rawCode.toUpperCase()
          : ((cached != null && isNearCache) ? cached.countryCode : null);

      final resolved = UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        city: city,
        country: country,
        countryCode: countryCode,
        source: LocationSource.gps,
      );
      await CacheService.cacheUserLocation(resolved);
      return resolved;
    }

    if (cached != null && isNearCache) {
      final resolved = cached.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        source: LocationSource.gps,
      );
      await CacheService.cacheUserLocation(resolved);
      return resolved;
    }

    // Geocoding failed AND no nearby cache: use live coords without poisoning cache.
    return UserLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      city: 'موقعك الحالي',
      country: 'غير معروف',
      source: LocationSource.gps,
    );
  }

  /// Recalculates prayer times and current/next prayer state for the active location.
  /// Optional [selectedMethod] overrides the cached calculation method when passed explicitly.
  void calculatePrayers({CalculationMethod? selectedMethod}) {
    final location = state.location;
    if (location == null) return;

    _safeEmit(
      _buildStateWithPrayers(
        baseState: state,
        location: location,
        selectedMethod: selectedMethod,
      ),
    );
  }

  /// Pure helper that computes prayer rows, post-Adhan status, and countdown target
  /// on top of [baseState] so callers can emit location + prayers in one atomic update.
  PrayerTimesState _buildStateWithPrayers({
    required PrayerTimesState baseState,
    required UserLocation location,
    CalculationMethod? selectedMethod,
  }) {
    final now = _nowProvider();
    final effectiveSelectedMethod =
        selectedMethod ?? CacheService.getCalculationMethod();

    final todayPrayers = _adhanService.getPrayersForDate(
      location.latitude,
      location.longitude,
      location.country,
      now,
      selectedMethod: effectiveSelectedMethod,
    );

    final List<PrayerTimeModel> allPrayers = [
      PrayerTimeModel(
        name: 'صلاة الفجر',
        timeString: _adhanService.formatTime(todayPrayers.fajr),
        time: todayPrayers.fajr,
      ),
      PrayerTimeModel(
        name: 'صلاة الشروق',
        timeString: _adhanService.formatTime(todayPrayers.sunrise),
        time: todayPrayers.sunrise,
      ),
      PrayerTimeModel(
        name: 'صلاة الظهر',
        timeString: _adhanService.formatTime(todayPrayers.dhuhr),
        time: todayPrayers.dhuhr,
      ),
      PrayerTimeModel(
        name: 'صلاة العصر',
        timeString: _adhanService.formatTime(todayPrayers.asr),
        time: todayPrayers.asr,
      ),
      PrayerTimeModel(
        name: 'صلاة المغرب',
        timeString: _adhanService.formatTime(todayPrayers.maghrib),
        time: todayPrayers.maghrib,
      ),
      PrayerTimeModel(
        name: 'صلاة العشاء',
        timeString: _adhanService.formatTime(todayPrayers.isha),
        time: todayPrayers.isha,
      ),
    ];

    final Prayer currentPrayer = todayPrayers.currentPrayerByDateTime(now);
    final Prayer nextPrayer = todayPrayers.nextPrayerByDateTime(now);

    bool isPostAdhan = false;
    DateTime? timerTarget;
    int activeListIndex = -1;
    String currentPrayerName = '';

    // Check Iqamah window (25 mins)
    if (currentPrayer != Prayer.none && currentPrayer != Prayer.sunrise) {
      final currentPrayerTime = todayPrayers.timeForPrayer(currentPrayer);
      if (currentPrayerTime != null &&
          now.difference(currentPrayerTime).inMinutes < 25) {
        final idx = allPrayers.indexWhere((p) => p.time == currentPrayerTime);
        if (idx >= 0 && idx < allPrayers.length) {
          isPostAdhan = true;
          timerTarget = currentPrayerTime;
          activeListIndex = idx;
          currentPrayerName = allPrayers[idx].name;
        }
      }
    }

    if (!isPostAdhan) {
      if (nextPrayer == Prayer.none) {
        // After Isha -> reset day, target tomorrow's Fajr
        final tomorrowDate = DateTime(now.year, now.month, now.day + 1);
        final tomorrow = _adhanService.getPrayersForDate(
          location.latitude,
          location.longitude,
          location.country,
          tomorrowDate,
          selectedMethod: effectiveSelectedMethod,
        );
        timerTarget = tomorrow.fajr;
        activeListIndex = 0;
        currentPrayerName = 'صلاة الفجر';
      } else {
        timerTarget = todayPrayers.timeForPrayer(nextPrayer);
        final idx = allPrayers.indexWhere((p) => p.time == timerTarget);
        if (idx >= 0 && idx < allPrayers.length) {
          activeListIndex = idx;
          currentPrayerName = allPrayers[idx].name;
        }
      }
    }

    final updatedList = allPrayers.asMap().entries.map((entry) {
      final int idx = entry.key;
      final PrayerTimeModel p = entry.value;

      bool passed = false;
      bool current = false;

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
    }).toList();

    return baseState.copyWith(
      prayers: updatedList,
      timerTarget: timerTarget,
      isPostAdhan: isPostAdhan,
      currentPrayerIndex: activeListIndex,
      currentPrayerName: currentPrayerName,
    );
  }

  /// Pull-to-refresh or explicit retry to fetch live GPS and force schedule sync.
  /// If currently in manual mode and GPS fails, preserves the manual location.
  Future<LocationStatus> refreshLocation() async {
    return _fetchGpsLocation(
      isManualRefresh: true,
      preserveManualOnFailure: state.location?.source == LocationSource.manual,
    );
  }

  /// Explicitly switches back to live GPS from [LocationPickerSheet] (or retries GPS).
  /// Preserves any existing manual location if GPS is unavailable.
  Future<LocationStatus> useGpsLocation() async {
    return _fetchGpsLocation(
      isManualRefresh: false,
      preserveManualOnFailure: state.location?.source == LocationSource.manual,
    );
  }

  /// Recovers from stale in-flight fetches, refreshes prayers across day boundaries,
  /// and retries silently if the user enabled location/permissions in Settings.
  Future<void> onAppResumed() async {
    if (isClosed) return;

    if (state.location != null) {
      calculatePrayers();
    }

    if (_isFetching &&
        _fetchStartedAt != null &&
        _nowProvider().difference(_fetchStartedAt!) >=
            const Duration(seconds: 5)) {
      // Supersede stalled fetch so UI never remains stuck in a loading spinner.
      _fetchToken++;
      _isFetching = false;
      _fetchStartedAt = null;

      if (state.location?.source == LocationSource.manual) {
        _safeEmit(
          state.copyWith(
            locationStatus: LocationStatus.success,
            isManualRefresh: false,
          ),
        );
      } else {
        await _fetchGpsLocation(isManualRefresh: false);
      }
      return;
    }

    final isRecoverableError =
        state.locationStatus == LocationStatus.serviceDisabled ||
        state.locationStatus == LocationStatus.permissionDenied ||
        state.locationStatus == LocationStatus.permissionPermanentlyDenied;

    if (!_isFetching &&
        state.location?.source != LocationSource.manual &&
        isRecoverableError) {
      final enabled = await _locationService.isServiceEnabled();
      final permission = await _locationService.checkPermission();
      if (isClosed) return;

      if (enabled &&
          (permission == LocationPermission.whileInUse ||
              permission == LocationPermission.always)) {
        await _fetchGpsLocation(isManualRefresh: false);
      }
    }
  }
}
