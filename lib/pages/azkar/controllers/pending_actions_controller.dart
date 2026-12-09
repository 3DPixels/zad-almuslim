import 'package:flutter/foundation.dart';

/// Tracks in-flight exit-animation commit callbacks registered by animating `DuaCard`s.
///
/// Lets `AzkarPage` and `AzkarList` commit pending taps, skips, or undos synchronously
/// before leaving the screen, switching tabs, toggling filter chips, or restoring all items.
class PendingActionsController {
  /// Currently active one-shot commit closures waiting for their exit animation to finish.
  final List<VoidCallback> _actions = [];

  /// Registers a card's one-shot [commit] callback when its exit animation starts.
  void add(VoidCallback commit) => _actions.add(commit);

  /// Unregisters a card's [commit] callback once it has executed or been handed off on dispose.
  void remove(VoidCallback commit) => _actions.remove(commit);

  /// Synchronously executes and clears all pending commit callbacks.
  void flushAll() {
    if (_actions.isEmpty) return;
    // Copy before iterating because each commit removes itself from the list.
    final snapshot = List<VoidCallback>.of(_actions);
    _actions.clear();
    for (final commit in snapshot) {
      commit();
    }
  }
}
