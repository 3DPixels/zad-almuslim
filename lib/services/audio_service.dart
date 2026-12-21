import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../utils/app_sounds.dart';

/// Reusable app-wide audio player wrapper around [AudioPlayer] (`just_audio`).
///
/// Designed for both in-app sound previews and future Azkar single-play / autoplay:
/// supports asset loading, play/pause/resume/replay, stop, speed control, and a
/// de-glitched [onCompletedStream] for counted repeats and advancing to the next item.
class AudioService {
  final AudioPlayer _player;

  /// Stream controller for emitting genuine track completion events.
  final StreamController<void> _completedController = StreamController<void>.broadcast();

  /// Subscription to the player's state stream, used for detecting genuine completion events.
  late final StreamSubscription<PlayerState> _stateSub;

  /// Monotonically increasing token preventing stale async `setAsset()` loads
  /// from playing after the user switches tracks, stops playback, or disposes.
  int _requestId = 0;

  /// Suppresses spurious `completed` events emitted by `just_audio` during `stop()` / track switches.
  bool _isTransitioning = false;
  ProcessingState _lastProcessingState = ProcessingState.idle;
  bool _isDisposed = false;

  AudioService({AudioPlayer? player}) : _player = player ?? AudioPlayer() {
    _log('Initialized AudioService');
    _stateSub = _player.playerStateStream.listen(
      (state) {
        final prev = _lastProcessingState;
        _lastProcessingState = state.processingState;

        _log(
          'state -> playing=${state.playing}, '
          'processing=${state.processingState.name} (prev=${prev.name}), '
          'transitioning=$_isTransitioning',
        );

        // Emit completion only on a genuine transition into `completed` while playing,
        // ignoring stale `completed` emissions triggered when calling `stop()` after a finished track.
        if (!_isTransitioning &&
            state.playing &&
            state.processingState == ProcessingState.completed &&
            prev != ProcessingState.completed) {
          _log('Track genuinely completed -> emitting onCompletedStream');
          _completedController.add(
            null,
          ); // Trigger a single event for any listeners (Track completion).
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        _log('playerStateStream error: $error');
      },
    );
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[AudioService] $message');
    }
  }

  /// Emits once whenever the active track genuinely finishes playing to the end.
  Stream<void> get onCompletedStream => _completedController.stream;

  /// Whether audio is currently actively playing (not paused, stopped/idle, or completed).
  bool get isPlaying => _isStateActive(_player.playerState);

  static bool _isStateActive(PlayerState state) {
    return state.playing &&
        state.processingState != ProcessingState.idle &&
        state.processingState != ProcessingState.completed;
  }

  /// Stops any active playback, runs [loadSource], applies [speed], and starts playing.
  ///
  /// Uses [_requestId] to abort stale loads if a newer play or [stop] call arrives mid-load.
  /// Returns `true` if playback started, or `false` if cancelled/failed.
  Future<bool> _playSource(
    Future<void> Function() loadSource, {
    required String sourceLabel,
    double speed = 1.0,
  }) async {
    if (_isDisposed) return false;
    final requestId = ++_requestId;
    _isTransitioning = true;
    _log('play(req=$requestId, source=$sourceLabel, speed=$speed)');

    try {
      await _player.stop();
      if (_isDisposed || requestId != _requestId) {
        _log('play(req=$requestId) cancelled after stop (latest=$_requestId)');
        return false;
      }

      await loadSource();
      if (_isDisposed || requestId != _requestId) {
        _log('play(req=$requestId) cancelled after load (latest=$_requestId)');
        return false;
      }

      await _player.setSpeed(speed);
      if (_isDisposed || requestId != _requestId) {
        _log('play(req=$requestId) cancelled after setSpeed (latest=$_requestId)');
        return false;
      }

      _isTransitioning = false;
      _log('play(req=$requestId) starting playback');
      // Do not await `_player.play()` because its Future only completes once playback ends/stops.
      unawaited(
        _player.play().catchError((Object e) {
          _log('play() error: $e');
        }),
      );
      return true;
    } catch (e) {
      _log('play(req=$requestId) failed: $e');
      return false;
    } finally {
      if (requestId == _requestId) {
        _isTransitioning = false;
      }
    }
  }

  /// Plays a Flutter asset at [assetPath] with optional playback [speed].
  Future<bool> playAsset(String assetPath, {double speed = 1.0}) => _playSource(
    () => _player.setAsset(assetPath),
    sourceLabel: 'asset:$assetPath',
    speed: speed,
  );

  /// Plays an Android `res/raw/` audio clip identified by [resourceName] (no extension).
  Future<bool> playRawResource(String resourceName, {double speed = 1.0}) => _playSource(
    () => _player.setAudioSource(AudioSource.uri(AppSounds.rawResourceUri(resourceName))),
    sourceLabel: 'raw:$resourceName',
    speed: speed,
  );

  /// Starts or resumes playback (rewinding to zero first if the loaded track already completed,
  /// enabling instant counted repeats without reloading the asset).
  Future<void> play() async {
    if (_isDisposed) return;
    _log('play() called (processing=${_player.processingState.name})');
    try {
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      unawaited(
        _player.play().catchError((Object e) {
          _log('play() error: $e');
        }),
      );
    } catch (e) {
      _log('play() failed: $e');
    }
  }

  /// Pauses playback at the current position.
  Future<void> pause() async {
    if (_isDisposed) return;
    _log('pause() called');
    try {
      await _player.pause();
    } catch (e) {
      _log('pause() failed: $e');
    }
  }

  /// Stops playback and cancels any in-flight asset load.
  Future<void> stop() async {
    final requestId = ++_requestId;
    if (_isDisposed) return;
    _isTransitioning = true;
    _log('stop(req=$requestId) called');
    try {
      await _player.stop();
    } catch (e) {
      _log('stop(req=$requestId) failed: $e');
    } finally {
      if (requestId == _requestId) {
        _isTransitioning = false;
      }
    }
  }

  /// Adjusts playback speed (e.g., `0.75`, `1.0`, `1.25`, `1.5`).
  Future<void> setSpeed(double speed) async {
    if (_isDisposed) return;
    _log('setSpeed($speed) called');
    try {
      await _player.setSpeed(speed);
    } catch (e) {
      _log('setSpeed($speed) failed: $e');
    }
  }

  /// Stops playback and releases native audio resources.
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _requestId++;
    _log('dispose() called');
    await _stateSub.cancel();
    await _completedController.close();
    try {
      await _player.stop();
    } catch (_) {}
    await _player.dispose();
  }
}
