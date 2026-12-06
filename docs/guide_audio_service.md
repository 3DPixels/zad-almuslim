# Audio Playback & `AudioService` Architecture Guide

**Key Files:**
- `lib/services/audio_service.dart` — Reusable app-wide wrapper around `just_audio`
- `lib/main.dart` — Global lazy registration via `RepositoryProvider<AudioService>`
- `lib/utils/app_sounds.dart` — Pure Flutter asset path registry (`adhanShort`, `adhanFull`)
- `lib/utils/enums.dart` — `PrayerNotificationSound` enum holding `label`, `subtitle`, and `assetPath`
- `lib/widgets/prayer_sound_dialog.dart` — Live sound preview consumer in Settings
- `lib/widgets/audio_visualizer_bars.dart` — Decorative 3-bar animated equalizer shown while playing

---

## 1. How `just_audio` Works (with Examples)

`just_audio` (`^0.10.6`) delegates audio decoding and playback to each platform's native engine:
- **Android:** AndroidX Media3 (`ExoPlayer`)
- **iOS:** Apple `AVPlayer`

### Core Concepts in `just_audio`

1. **`AudioPlayer`:** Controller object that loads and controls one audio stream at a time.
2. **Loading a source:**
   - `await player.setAsset('assets/sounds/notifications/adhan_short.mp3')` — bundled Flutter asset
   - `await player.setUrl('https://example.com/audio.mp3')` — remote URL
   - `await player.setFilePath('/path/to/file.mp3')` — file on disk
3. **Playback controls:** `play()`, `pause()`, `stop()`, `seek(Duration)`, `setSpeed(double)`.
4. **`PlayerState` — why it has BOTH `playing` AND `processingState`:**
   - `processingState` only describes the **loader/decoder pipeline** — it does **not** have a `paused` value! Its 5 states are:
     - `idle` — nothing loaded yet, or `stop()` was called.
     - `loading` — decoding audio metadata/headers.
     - `buffering` — waiting for more data (mostly network streams).
     - `ready` — audio is loaded and playable (**both playing AND paused are `ready`!**).
     - `completed` — playback reached the end of the file.
   - `playing` (`bool`) tells you whether playback is **running (`true`) or paused (`false`)**:
     - Actively playing = `processingState == ready` **AND** `playing == true`
     - Paused = `processingState == ready` **AND** `playing == false`
     - Finished = `processingState == completed` (note: `playing` stays `true` here!)

### Standalone `just_audio` Example

```dart
import 'package:just_audio/just_audio.dart';

final player = AudioPlayer();

// Load bundled asset and play
await player.setAsset('assets/sounds/notifications/adhan_short.mp3');
player.play();

// Pause, adjust speed, resume
await player.pause();
await player.setSpeed(1.25);
player.play();

// Listen for completion
player.playerStateStream.listen((state) {
  if (state.processingState == ProcessingState.completed) {
    print('Finished!');
  }
});

// Release native ExoPlayer / AVPlayer resources when permanently done
await player.dispose();
```

---

## 2. Why We Wrapped `just_audio` in `AudioService`

Wrapping `AudioPlayer` in `lib/services/audio_service.dart` keeps the rest of the app clean and decoupled:
1. **No `just_audio` imports in UI:** Widgets like `PrayerSoundDialog` only depend on `AudioService`.
2. **Clean separation of concerns for Azkar:** `AudioService` is a lean low-level player (`playAsset`, `play`, `pause`, `stop`, `setSpeed`, `onCompletedStream`, `isPlaying`). Feature-specific rules (counting down a Zekr's reps from `10 → 0`, marking it read, finding the next unread Zekr in autoplay) belong in an Azkar Cubit/Controller later that simply calls `AudioService`.
3. **Resetting speed between features:** `playAsset()` defaults `speed = 1.0`, so Azkar running at `1.25x` never leaks speed into Settings previews.
4. **Race-condition safety (`_requestId`):** Rapidly tapping between two tracks cancels any in-flight `setAsset()`.
5. **Centralized error handling & debug logging:** Every call and native stream error is caught and logged via `debugPrint('[AudioService] ...')` in debug mode.

---

## 3. Global Lazy Singleton via `RepositoryProvider` (`lib/main.dart`)

```dart
return RepositoryProvider<AudioService>(
  create: (_) => AudioService(),           // Lazily created on the FIRST context.read<AudioService>()
  dispose: (service) => service.dispose(), // Runs if MyApp is torn down / app closes
  child: MultiBlocProvider(...),
);
```

- **Lifetime:** Created lazily on first `context.read<AudioService>()`, then stays alive as a single shared instance until the app closes. When `stop()` is called, ExoPlayer releases its active `AudioTrack` and decoder buffers, so keeping the lightweight wrapper alive costs negligible memory.
- **Does this prevent instantiating `AudioService()` directly?** Not at the compiler level — the constructor is public (`AudioService({AudioPlayer? player})`) so tests can inject a mock `AudioPlayer`. Keeping creation strictly inside `main.dart`'s `RepositoryProvider` is a clean `flutter_bloc` convention.

---

## 4. Refresher: `StreamController`, `Stream`, and `StreamSubscription`

Think of a Stream like a **doorbell / radio broadcast**:

| Class | Role | Why It Exists Separately |
| :--- | :--- | :--- |
| **`StreamController<void>`** | The **button / transmitter** (`.add(null)`, `.close()`). | Only the **owner** (`AudioService`) should be allowed to ring the bell or shut it down. For `void`, `.add(null)` just means *"event happened!"* (no payload value needed). `.broadcast()` allows multiple listeners over time (essential when a dialog opens, closes, and opens again). |
| **`Stream<void>`** | The **read-only receiver wire** (`controller.stream`). | You **cannot** call `.listen()` directly on a `StreamController` — you listen on `.stream`. Exposing only `Stream<void> get onCompletedStream => _completedController.stream` prevents outside widgets from calling `.add()` or `.close()` on `AudioService`'s internal controller! |
| **`StreamSubscription<T>`** | Your **active listener handle** returned by `.listen(...)`. | Keeps receiving events until you call `.cancel()` in `dispose()` (preventing memory leaks and `setState()` after unmount). |

- `_completedController` + `_stateSub` in `AudioService`: listens to `just_audio`'s raw `playerStateStream`, filters out spurious `stop()`/`completed` glitches, and rings `onCompletedStream` once on genuine completion.
- `_completedSub` in `PrayerSoundDialog`: listens to `onCompletedStream` to hide `AudioVisualizerBars` when the preview ends, and cancels in `dispose()`.

---

## 5. Every Field, Getter, and Method in `AudioService`

### Instance Fields

| Field | Type | Purpose |
| :--- | :--- | :--- |
| `_player` | `AudioPlayer` | Underlying `just_audio` native player (ExoPlayer / AVPlayer). |
| `_completedController` | `StreamController<void>` | Broadcast controller powering `onCompletedStream`. |
| `_stateSub` | `StreamSubscription<PlayerState>` | Internal listener on `_player.playerStateStream` (cancelled in `dispose()`). |
| `_requestId` | `int` | Incrementing ticket number (`++_requestId`) so a newer `playAsset()` or `stop()` cancels any older still-loading `setAsset()`. |
| `_isTransitioning` | `bool` | `true` while `playAsset()` or `stop()` is stopping/loading; suppresses `just_audio`'s stale `completed` emissions during transitions. |
| `_lastProcessingState` | `ProcessingState` | Previous `ProcessingState` used to confirm a fresh transition (`prev != completed → completed`). |
| `_isDisposed` | `bool` | Guards all methods after `dispose()`. |

### Getters

| Getter | Return Type | Purpose |
| :--- | :--- | :--- |
| `onCompletedStream` | `Stream<void>` | Emits once whenever the active track genuinely reaches the end. Drives hiding preview visualizers and decrementing Azkar rep counts / advancing to the next Zekr. |
| `isPlaying` | `bool` | Returns `_isStateActive(_player.playerState)` — `true` only while audio is actively playing (not paused, stopped/idle, or completed). Useful for Play/Pause toggles. |

### Methods

| Method | Signature | Purpose |
| :--- | :--- | :--- |
| `AudioService` | `AudioService({AudioPlayer? player})` | Initializes `_player` and subscribes `_stateSub` to filter genuine completions into `_completedController`. |
| `_log` | `void _log(String message)` | Prints `[AudioService] ...` via `debugPrint` only when `kDebugMode` is `true` (silent in release builds). |
| `_isStateActive` | `static bool _isStateActive(PlayerState state)` | Returns `state.playing && state.processingState != idle && state.processingState != completed`. Needed because `just_audio` leaves `state.playing == true` after completion. |
| `playAsset` | `Future<bool> playAsset(String assetPath, {double speed = 1.0})` | Stops any active track, loads `assetPath`, sets `speed` (default `1.0`), starts playback via `unawaited(_player.play())`, and returns `true` if started or `false` if cancelled/failed. |
| `play` | `Future<void> play()` | Resumes paused audio, or rewinds to `Duration.zero` if `processingState == completed` before playing (enabling instant counted Azkar repeats without reloading the file!). |
| `pause` | `Future<void> pause()` | Pauses playback at the current position. |
| `stop` | `Future<void> stop()` | Increments `_requestId` (cancelling in-flight loads) and stops playback cleanly. |
| `setSpeed` | `Future<void> setSpeed(double speed)` | Changes playback speed live (e.g., `0.75`, `1.0`, `1.25`, `1.5`). |
| `dispose` | `Future<void> dispose()` | Marks `_isDisposed`, cancels `_stateSub`, closes `_completedController`, stops and disposes `_player`. |

---

## 6. `unawaited(...)` and `ProcessingState.completed`

### Why `unawaited(_player.play())`?
In `just_audio`, `_player.play()` returns a `Future<void>` that **stays pending until playback pauses, stops, or finishes** (e.g., 2m 07s for `adhan.mp3`).
- Writing `await _player.play()` would **freeze** `playAsset()` until the whole file finished!
- Writing `_player.play();` works identically at runtime, but wrapping it in `unawaited(...)` (from `dart:async`) satisfies Dart lint rules and clearly signals to future readers: *"Do NOT add `await` here!"*

### Why We Check `ProcessingState.completed` in 3 Places
1. **Constructor (`_stateSub`):** Detects a genuine `ready → completed` end-of-track transition while `state.playing == true` and rings `onCompletedStream`.
2. **`_isStateActive`:** Excludes `completed` because `just_audio` keeps `state.playing == true` even after the audio ends.
3. **`play()`:** Rewinds to `Duration.zero` before calling `_player.play()` because `just_audio` won't replay if the playhead is already parked at the end (`completed`).

---

## 7. The `just_audio` Completion Quirk (Bug Analysis & Fix)

When a track finishes naturally, `just_audio`'s two internal `BehaviorSubject`s sit at `playing = true` and `processingState = completed`. When the user then taps a different track and `playAsset()` calls `_player.stop()`:

```dart
// Inside just_audio's stop():
// Step A: sets _playingSubject = false   (while _processingStateSubject is STILL completed!)
//         -> emits PlayerState(playing: false, processingState: completed)   <-- Stale emission!
// Step B: sets _processingStateSubject = idle
//         -> emits PlayerState(playing: false, processingState: idle)
// Step C: setAsset() + play() -> emits loading -> ready (playing: true)

// Why the old PrayerSoundDialog broke:
//   1. Our old listener saw Step A (completed) AFTER _previewingSound was set to fullAdhan,
//      so it cleared _previewingSound = null (hiding the visualizer).
//   2. Step B (idle) and Step C (ready) arrived 50ms later, but our listener ONLY had logic
//      to HIDE _previewingSound on `completed` — nothing turned it back ON!
//   3. Because _previewingSound was stuck at null, our old `_stopPreview()` skipped `_audioService.stop()`.
```

**Fix:**
1. `AudioService.onCompletedStream` ignores events when `_isTransitioning == true`, `state.playing == false`, or `prev == ProcessingState.completed` — so Step A is 100% suppressed.
2. `PrayerSoundDialog` listens to `onCompletedStream` and tracks `_hasStartedPreview` so Cancel / Apply / System Default / dismiss / Home screen always call `_audioService.stop()` whenever a preview was started.

---

## 8. Case-by-Case Code Walkthroughs

### Case 1: Opening `PrayerSoundDialog` & Tapping "تكبير قصير" (`shortTakbeer`)

```dart
// 1. PrayerSoundDialog.initState():
WidgetsBinding.instance.addObserver(this);                           // Watch Home/Lock lifecycle
_selectedSound = context.read<SettingsCubit>().state.prayerNotificationSound;
_audioService = context.read<AudioService>();                        // Lazy-creates global singleton on 1st use
_completedSub = _audioService.onCompletedStream.listen((_) { ... }); // Hide visualizer when clip ends

// 2. User taps PrayerNotificationSound.shortTakbeer:
_onOptionChanged(PrayerNotificationSound.shortTakbeer);
  setState(() => _selectedSound = PrayerNotificationSound.shortTakbeer);
  _startPreview(PrayerNotificationSound.shortTakbeer);
    final assetPath = sound.assetPath;                               // AppSounds.adhanShort ('assets/.../adhan_short.mp3')
    _hasStartedPreview = true;
    setState(() => _previewingSound = shortTakbeer);                 // Shows 3-bar visualizer
    unawaited(_audioService.playAsset(assetPath).then((started) {    // Plays asset; hides bars if load failed
      if (!started && mounted && _previewingSound == shortTakbeer) {
        setState(() => _previewingSound = null);
      }
    }));

// 3. Inside AudioService.playAsset('assets/.../adhan_short.mp3', speed: 1.0):
final requestId = ++_requestId;                                      // requestId = 1
_isTransitioning = true;
await _player.stop();
await _player.setAsset('assets/.../adhan_short.mp3');
await _player.setSpeed(1.0);
_isTransitioning = false;
unawaited(_player.play().catchError(...));                           // Starts 6s clip without blocking
return true;
```

### Case 2: Rapidly Switching from "تكبير قصير" to "أذان كامل" Mid-Load / Mid-Play

```dart
// Call #1 (shortTakbeer, requestId = 1) is playing or still loading.
// User immediately taps PrayerNotificationSound.fullAdhan:
_onOptionChanged(PrayerNotificationSound.fullAdhan);
  setState(() => _selectedSound = fullAdhan);
  _startPreview(fullAdhan);
    setState(() => _previewingSound = fullAdhan);                    // Visualizer moves to fullAdhan row
    unawaited(_audioService.playAsset('assets/.../adhan.mp3')...);   // Call #2: _requestId becomes 2

// If Call #1 resumes from any await:
//   if (_isDisposed || 1 != 2) return false;                        // Aborts cleanly!
//   Note: Call #1's .then((started=false)) checks `_previewingSound == shortTakbeer` -> FALSE
//   (because _previewingSound is already fullAdhan), so it does NOT hide fullAdhan's visualizer!
// Call #2 finishes stop() -> setAsset() -> setSpeed(1.0) -> play() cleanly.
```

### Case 3: Waiting for "تكبير قصير" (6s) to Finish, Then Tapping "أذان كامل"

```dart
// 1. After 6s, adhan_short.mp3 ends naturally:
//    _stateSub sees: !_isTransitioning (true) && playing (true) && completed && prev=ready
//    -> _completedController.add(null) -> PrayerSoundDialog sets _previewingSound = null (visualizer hides).

// 2. User taps PrayerNotificationSound.fullAdhan:
//    _previewingSound = fullAdhan, _hasStartedPreview = true
//    playAsset() sets _isTransitioning = true -> calls _player.stop()
//    just_audio emits stale PlayerState(playing: false, processingState: completed) -> IGNORED!
//    setAsset('assets/.../adhan.mp3') -> _isTransitioning = false -> _player.play()
//    Full Adhan plays with visualizer ON and stops cleanly on dismiss/Cancel/Apply/Home screen!
```

### Case 4: Re-Tapping Already-Selected Option, System Default, Cancel/Apply, or Home/Lock Screen

```dart
// Re-tapping currently selected radio (toggleable: true passes value == null):
_onOptionChanged(null);
  if (_previewingSound == _selectedSound) _stopPreview();            // Playing -> stop
  else _startPreview(_selectedSound);                                // Silent -> replay (no-op if systemDefault)

// Selecting systemDefault:
_startPreview(PrayerNotificationSound.systemDefault);
  sound.assetPath == null -> _stopPreview();                         // Stops any preview, plays nothing

// Cancel / Apply / Home / Lock / Barrier dismiss:
//   didChangeAppLifecycleState(inactive/paused/hidden) -> _stopPreview()
//   _onCancel() / _onApply()                           -> _stopPreview() -> Navigator.pop(context)
//   dispose()                                          -> if (_hasStartedPreview) _audioService.stop()
//   (NEVER calls _audioService.dispose() because AudioService is shared globally via RepositoryProvider.)
```

### Case 5: Future Reuse — Single Zekr Play & Azkar Autoplay (Azkar Cubit Pattern)

```dart
// Future AzkarAudioCubit (owns rep counting, speed setting, and unread-list iteration;
// AudioService stays a simple player with no Azkar-specific logic):

final audio = context.read<AudioService>();

// 1. User taps Play on a Zekr with remainingReps = 3 (no playlist preloading needed!):
await audio.playAsset(zekr.audioPath, speed: selectedSpeed);

// 2. Tapping the visualizer again toggles pause / resume:
if (audio.isPlaying) {
  await audio.pause();
} else {
  await audio.play();
}

// 3. On each audio completion (listen to audio.onCompletedStream):
remainingReps--;
if (remainingReps > 0) {
  // Asset is ALREADY loaded at ProcessingState.completed -> play() rewinds to 0:00 and replays instantly!
  await audio.play();
} else {
  markZekrAsRead(zekr);
  if (isAutoplayActive) {
    final nextUnread = findNextUnreadZekr();
    if (nextUnread != null) {
      await audio.playAsset(nextUnread.audioPath, speed: selectedSpeed);
    }
  }
}

// 4. Leaving Azkar page (dispose) or tapping a different Zekr:
await audio.stop(); // Dismisses previous Zekr cleanly without tracking old progress
```
