import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/dua_model.dart';
import 'package:project_azkar/utils/enums.dart';

import '../../../services/azkar_cache_service.dart';
import '../../azkar/models/saved_zekr_entry.dart';

part 'azkar_state.dart';

class AzkarCubit extends Cubit<AzkarState> {
  /// Category time slot represented by this cubit instance.
  final DuaTime duaTime;

  /// Creates an [AzkarCubit] hydrated with any matching saved progress for [duaTime].
  AzkarCubit({required List<DuaModel> initialSupplications, required this.duaTime})
    : super(_hydrateInitialState(initialSupplications, duaTime));

  void _safeEmit(AzkarState newState) {
    if (!isClosed) emit(newState);
  }

  /// Builds the initial [AzkarState] from cached daily progress when available.
  static AzkarState _hydrateInitialState(List<DuaModel> supplications, DuaTime duaTime) {
    final saved = AzkarCacheService.getDailyProgress(duaTime, supplications.length);
    final hasMatchingCache = saved.entries.length == supplications.length;

    final items = List<ZekrStateItem>.generate(supplications.length, (i) {
      final dua = supplications[i];
      if (hasMatchingCache) {
        final entry = saved.entries[i];
        return ZekrStateItem(
          supplication: dua,
          targetCount: dua.reps,
          // Uncompleted zekrs always start fresh at full count
          currentCount: entry.isCompleted ? 0 : dua.reps,
          isCompleted: entry.isCompleted,
          readReps: entry.readReps,
          recountRemaining: dua.reps,
        );
      }
      return ZekrStateItem(
        supplication: dua,
        targetCount: dua.reps,
        currentCount: dua.reps,
        isCompleted: false,
        readReps: 0,
        recountRemaining: dua.reps,
      );
    });

    return AzkarState(items: items);
  }

  /// Persists the current [items] snapshot and adds [lifetimeDelta] to the lifetime total.
  Future<void> _persist(List<ZekrStateItem> items, {int lifetimeDelta = 0}) async {
    final entries = items
        .map((e) => SavedZekrEntry(isCompleted: e.isCompleted, readReps: e.readReps))
        .toList();

    await AzkarCacheService.cacheDailyProgress(duaTime: duaTime, entries: entries);

    if (lifetimeDelta != 0) {
      await AzkarCacheService.addToLifetimeAzkarCount(lifetimeDelta);
    }
  }

  /// Marks an unread [supplication] as completed immediately and credits its full target reps.
  void skipZekr(DuaModel supplication) {
    int skippedReps = 0;

    final updatedItems = state.items.map((item) {
      if (item.supplication == supplication && !item.isCompleted) {
        skippedReps = item.targetCount;
        return item.copyWith(
          currentCount: 0,
          isCompleted: true,
          readReps: item.readReps + item.targetCount,
          recountRemaining: item.targetCount,
        );
      }
      return item;
    }).toList();

    if (skippedReps == 0) return;

    _safeEmit(
      state.copyWith(items: updatedItems, sessionRepsRead: state.sessionRepsRead + skippedReps),
    );
    _persist(updatedItems, lifetimeDelta: skippedReps);
  }

  /// Decrements [supplication] by 1 tap in List view, persisting once it reaches 0.
  void decrementCount(DuaModel supplication) {
    bool didChange = false;
    int completedReps = 0;

    final updatedItems = state.items.map((item) {
      if (item.supplication == supplication && !item.isCompleted && item.currentCount > 0) {
        didChange = true;
        final nextCount = item.currentCount - 1;
        final done = nextCount == 0;

        if (done) {
          completedReps = item.targetCount;
        }

        return item.copyWith(
          currentCount: nextCount,
          isCompleted: done,
          readReps: done ? item.readReps + item.targetCount : item.readReps,
          recountRemaining: done ? item.targetCount : item.recountRemaining,
        );
      }
      return item;
    }).toList();

    if (!didChange) return;

    _safeEmit(
      state.copyWith(items: updatedItems, sessionRepsRead: state.sessionRepsRead + completedReps),
    );

    // Only persist and add to lifetime total once the whole zekr is finished
    if (completedReps > 0) {
      _persist(updatedItems, lifetimeDelta: completedReps);
    }
  }

  /// Decrements the card at [index] in Single view, or cycles `recountRemaining` if already done.
  ///
  /// When [willAutoAdvance] is `false` (e.g., last card), hitting 0 resets `recountRemaining`
  /// to `targetCount` immediately so the counter never stays stuck at 0.
  /// Returns `true` when the counter reaches `0` (either completing or finishing a recount).
  bool decrementSingleCount(int index, {bool willAutoAdvance = true}) {
    if (index < 0 || index >= state.items.length) return false;
    final item = state.items[index];

    bool hitZero = false;
    int completedReps = 0;
    late final ZekrStateItem updatedItem;

    if (!item.isCompleted) {
      final nextCount = (item.currentCount - 1).clamp(0, item.targetCount);
      final done = nextCount == 0;
      hitZero = done;

      if (done) {
        completedReps = item.targetCount;
      }

      updatedItem = item.copyWith(
        currentCount: nextCount,
        isCompleted: done,
        readReps: done ? item.readReps + item.targetCount : item.readReps,
        recountRemaining: done ? (willAutoAdvance ? 0 : item.targetCount) : item.recountRemaining,
      );
    } else {
      // Already completed: allow recounting in Single without adding reps
      final base = item.recountRemaining == 0 ? item.targetCount : item.recountRemaining;
      final nextRecount = (base - 1).clamp(0, item.targetCount);
      hitZero = nextRecount == 0;
      final effectiveRecount = (hitZero && !willAutoAdvance) ? item.targetCount : nextRecount;
      updatedItem = item.copyWith(recountRemaining: effectiveRecount);
    }

    final updatedItems = List<ZekrStateItem>.from(state.items);
    updatedItems[index] = updatedItem;

    _safeEmit(
      state.copyWith(items: updatedItems, sessionRepsRead: state.sessionRepsRead + completedReps),
    );

    if (completedReps > 0) {
      _persist(updatedItems, lifetimeDelta: completedReps);
    }
    return hitZero;
  }

  /// Resets the temporary recount counter on a completed card at [index] after swiping away.
  void resetRecount(int index) {
    if (index < 0 || index >= state.items.length) return;
    final item = state.items[index];
    if (!item.isCompleted || item.recountRemaining == item.targetCount) return;

    final updatedItems = List<ZekrStateItem>.from(state.items);
    updatedItems[index] = item.copyWith(recountRemaining: item.targetCount);
    _safeEmit(state.copyWith(items: updatedItems));
  }

  /// Reverts [supplication] back to unread at full count while preserving credited reps.
  void undoCount(DuaModel supplication) {
    bool didUndo = false;
    final updatedItems = state.items.map((item) {
      if (item.supplication == supplication &&
          (item.isCompleted || item.currentCount != item.targetCount)) {
        didUndo = true;
        return item.copyWith(
          currentCount: item.targetCount,
          isCompleted: false,
          recountRemaining: item.targetCount,
          // Keep readReps intact (do not decrement counted or lifetime reps)
        );
      }
      return item;
    }).toList();

    if (!didUndo) return;
    _safeEmit(state.copyWith(items: updatedItems));
    // Persist the uncompleted status in daily progress; lifetimeDelta stays 0
    _persist(updatedItems);
  }

  /// Resets all completed or partially tapped items back to unread while keeping credited reps.
  void restoreAllRead() {
    final hasAnythingToReset = state.items.any(
      (item) => item.isCompleted || item.currentCount != item.targetCount,
    );
    if (!hasAnythingToReset) return;

    final updatedItems = state.items
        .map(
          (item) => item.copyWith(
            currentCount: item.targetCount,
            isCompleted: false,
            recountRemaining: item.targetCount,
          ),
        )
        .toList();

    _safeEmit(state.copyWith(items: updatedItems, showReadList: false));
    _persist(updatedItems); // lifetimeDelta stays 0
  }

  /// Toggles `AzkarList` between remaining items (`false`) and completed items (`true`).
  void toggleList(bool showRead) {
    _safeEmit(state.copyWith(showReadList: showRead));
  }
}
