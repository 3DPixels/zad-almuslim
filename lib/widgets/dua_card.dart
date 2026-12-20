import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:project_azkar/pages/azkar/controllers/pending_actions_controller.dart';
import 'package:project_azkar/utils/app_fonts.dart';
import 'package:project_azkar/widgets/dua_card_actions.dart';

import '../data/models/dua_model.dart';

/// Expandable supplication card used in both `AzkarList` (with counter/skip/undo)
/// and `MoodsList` (read-only numbered card).
class DuaCard extends StatefulWidget {
  final DuaModel supplication;
  final Color buttonsColor;
  final Color borderColor;
  final Color bottomColor;
  final Color containerBackgroundColor;

  /// Optional 1-based index label shown when [enableCounter] is `false`.
  final int? duaIndex;

  /// Whether tap-to-count, hold-to-skip, and undo controls are active.
  final bool enableCounter;

  /// Remaining repetitions before completion (`0` when completed).
  final int currentCount;

  /// Target repetitions defined by [supplication].
  final int targetCount;

  final VoidCallback? onTap;
  final VoidCallback? onUndo;
  final VoidCallback? onSkip;

  /// Optional parent-owned controller tracking in-flight exit-animation commit closures.
  ///
  /// Allows pending final-tap/skip/undo commits to flush synchronously before navigating
  /// back, switching tabs, toggling filter chips, or restoring items.
  final PendingActionsController? pendingActions;

  const DuaCard({
    super.key,
    required this.supplication,
    required this.buttonsColor,
    required this.borderColor,
    required this.bottomColor,
    required this.containerBackgroundColor,
    this.duaIndex,
    this.enableCounter = false,
    this.currentCount = 0,
    this.targetCount = 0,
    this.onTap,
    this.onUndo,
    this.onSkip,
    this.pendingActions,
  });

  @override
  State<DuaCard> createState() => _DuaCardState();
}

class _DuaCardState extends State<DuaCard> {
  // bool isPlaying = false;

  /// Fade-out duration for the first phase of the card exit animation.
  static const _fadeDuration = Duration(milliseconds: 200);

  /// Height-collapse duration for the second phase of the card exit animation.
  static const _sizeDuration = Duration(milliseconds: 250);

  /// Hold duration after long-press starts before triggering hold-to-skip.
  static const _holdSkipDuration = Duration(milliseconds: 600);

  /// True while the card is fading out prior to collapse.
  bool _isFading = false;

  /// True once the card height collapses to zero at the end of exit animation.
  bool _isCollapsed = false;

  /// True while the user is holding the card to trigger hold-to-skip visual shake.
  bool _isLongPressing = false;

  /// Timer tracking the 600ms hold duration before triggering skip.
  Timer? _holdTimer;

  /// Cancellable timer driving the two-phase fade -> collapse exit animation.
  Timer? _exitTimer;

  /// Active uncommitted exit callback, flushed on dispose if the card scrolls offscreen.
  VoidCallback? _activeCommit;

  /// Whether an exit animation is currently underway (blocks further taps/gestures).
  bool get _isExiting => _isFading || _isCollapsed;

  @override
  void dispose() {
    _holdTimer?.cancel();
    _exitTimer?.cancel();

    // If this card unmounted mid-exit (e.g., scrolled offscreen before 450ms elapsed),
    // commit asynchronously via microtask so the tap isn't lost and no state mutates during build.
    final pending = _activeCommit;
    if (pending != null) {
      _activeCommit = null;
      widget.pendingActions?.remove(pending);
      scheduleMicrotask(pending);
    }

    super.dispose();
  }

  /// Registers [callback] in [DuaCard.pendingActions], animates fade + collapse,
  /// and guarantees [callback] runs exactly once (after animation, on parent flush, or on dispose).
  void _animateExitAndCommit(VoidCallback? callback, {bool resetLongPress = false}) {
    // 1. One-shot guard: guarantees `callback` (e.g., cubit.decrementCount) can NEVER execute twice,
    //    even if both a parent flush (`flushAll`) and a timer/dispose try to invoke it.
    bool committed = false;

    // 2. Declare `commit` first with `late final` so the closure body can reference itself
    //    when comparing `_activeCommit == commit` and removing itself from `pendingActions`.
    late final VoidCallback commit;
    commit = () {
      if (committed) return; // Already committed? Ignore duplicate calls.
      committed = true; // Lock immediately before doing anything else.
      _exitTimer?.cancel(); // Stop any pending fade/collapse step if flushed early.
      if (_activeCommit == commit) _activeCommit = null; // Clear state reference to this commit.
      widget.pendingActions?.remove(commit); // Unregister from the parent's pending list.
      callback?.call(); // Finally notify AzkarCubit (decrement / skip / undo).
    };

    // 3. Save a reference on this card state (used if `dispose()` runs mid-animation)
    //    and register with the parent controller so Back / tab-switch / chip-switch can flush it.
    _activeCommit = commit;
    widget.pendingActions?.add(commit);

    // 4. Phase 1: start fading the card out (AnimatedOpacity animates over 200ms).
    setState(() {
      if (resetLongPress) _isLongPressing = false;
      _isFading = true;
    });

    // 5. Schedule Phase 2 after the 200ms fade finishes (cancelling any prior timer first).
    _exitTimer?.cancel();
    _exitTimer = Timer(_fadeDuration, () {
      if (!mounted) return;
      // Phase 2: collapse the card's height to 0 (AnimatedSize animates over 250ms).
      setState(() => _isCollapsed = true);

      // 6. Schedule the final commit after the 250ms collapse finishes.
      _exitTimer = Timer(_sizeDuration, () {
        if (!mounted) return;
        // Normal path (user stayed on the list): animation finished, commit now.
        commit();
      });
    });
  }

  /// Handles card tap: animates exit on final rep (`1 -> 0`) or decrements immediately.
  void _handleTap() {
    if (_isExiting) return;

    if (widget.currentCount == 1) {
      _holdTimer?.cancel();
      HapticFeedback.mediumImpact();
      _animateExitAndCommit(widget.onTap);
    } else {
      HapticFeedback.selectionClick();
      widget.onTap?.call();
    }
  }

  /// Handles Undo button tap on a completed card with fade/collapse exit animation.
  void _handleUndo() {
    if (_isExiting) return;
    _animateExitAndCommit(widget.onUndo);
  }

  // --- Hold-to-Skip Logic ---

  /// Starts the hold-to-skip visual shake and 600ms completion timer.
  void _startLongPress() {
    if (_isExiting) return;

    HapticFeedback.selectionClick();
    setState(() => _isLongPressing = true);

    _holdTimer?.cancel();
    _holdTimer = Timer(_holdSkipDuration, () {
      if (!mounted || _isExiting) return;
      HapticFeedback.heavyImpact();
      _animateExitAndCommit(widget.onSkip, resetLongPress: true);
    });
  }

  /// Cancels an active hold-to-skip gesture when the user lifts or cancels early.
  void _cancelLongPress() {
    _holdTimer?.cancel();
    if (_isLongPressing) {
      setState(() => _isLongPressing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canTap = widget.enableCounter && widget.currentCount > 0;
    final hasMetadata =
        widget.supplication.benefit.isNotEmpty || widget.supplication.source.isNotEmpty;

    return AnimatedSize(
      duration: _sizeDuration,
      curve: Curves.easeInOut,
      child: _isCollapsed
          ? const SizedBox(width: double.infinity, height: 0)
          : AnimatedOpacity(
              duration: _fadeDuration,
              opacity: _isFading ? 0 : 1,
              curve: Curves.easeInOut,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: GestureDetector(
                  onTap: canTap ? _handleTap : null,
                  onLongPress: canTap ? _startLongPress : null,
                  onLongPressUp: canTap ? _cancelLongPress : null,
                  onLongPressCancel: canTap ? _cancelLongPress : null,
                  child:
                      Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              border: BoxBorder.all(color: widget.borderColor),
                              color: widget.containerBackgroundColor,
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(20.0),
                                  child: Row(
                                    spacing: 16,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Play button
                                      // IconButton.filled(
                                      //   onPressed: () {
                                      //     setState(() {
                                      //       isPlaying = !isPlaying;
                                      //     });
                                      //   },
                                      //   iconSize: 35,
                                      //   style: IconButton.styleFrom(
                                      //     backgroundColor: widget.buttonsColor
                                      //         .withValues(alpha: .1),
                                      //     foregroundColor: widget.buttonsColor,
                                      //   ),
                                      //   icon: Icon(
                                      //     isPlaying
                                      //         ? Icons.pause
                                      //         : Icons.play_arrow_outlined,
                                      //   ),
                                      // ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          spacing: 10,
                                          children: [
                                            Text(
                                              widget.supplication.dua,
                                              style: Theme.of(context).textTheme.titleMedium
                                                  ?.copyWith(fontFamily: AppFonts.notoSans),
                                            ),
                                            if (hasMetadata)
                                              Divider(thickness: 1, color: widget.borderColor),
                                            if (widget.supplication.benefit.isNotEmpty)
                                              Text(
                                                widget.supplication.benefit,
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context).textTheme.bodyLarge
                                                    ?.copyWith(color: duaCardIconsColor),
                                              ),
                                            if (widget.supplication.source.isNotEmpty)
                                              DuaSourceButton(
                                                supplication: widget.supplication,
                                                color: widget.buttonsColor,
                                                sheetBackgroundColor:
                                                    widget.containerBackgroundColor,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Bottom toolbar (Copy, Share + Index / Undo / Counter badge)
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(24),
                                    ),
                                    border: BorderDirectional(
                                      top: BorderSide(color: widget.borderColor),
                                    ),
                                    color: widget.bottomColor,
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                                  child: Row(
                                    children: [
                                      DuaCopyShareButtons(supplication: widget.supplication),
                                      const Spacer(),
                                      _buildTrailingStatus(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                          .animate(target: _isLongPressing ? 1 : 0)
                          .scale(
                            end: const Offset(1.05, 1.05),
                            duration: 500.ms,
                            curve: Curves.easeOut,
                          )
                          .shake(
                            hz: 5,
                            offset: const Offset(3, 3),
                            rotation: 0.01,
                            duration: 500.ms,
                          ),
                ),
              ),
            ),
    );
  }

  /// Builds the trailing badge on the bottom bar based on counter mode and remaining reps:
  /// 1. Counter disabled -> read-only index (`Dua #N`)
  /// 2. Completed (`currentCount == 0`) -> Undo button
  /// 3. In progress (`currentCount > 0`) -> Remaining/target pill
  Widget _buildTrailingStatus() {
    if (!widget.enableCounter) {
      return Text(
        'Dua #${widget.duaIndex ?? 1}',
        style: const TextStyle(color: duaCardIconsColor, fontWeight: FontWeight.w600, fontSize: 15),
      );
    }

    if (widget.currentCount == 0) {
      return TextButton.icon(
        onPressed: _handleUndo,
        icon: const Icon(Icons.undo),
        label: const Text('تراجع'),
        style: TextButton.styleFrom(foregroundColor: widget.buttonsColor),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: widget.buttonsColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${widget.currentCount} / ${widget.targetCount}',
        style: TextStyle(color: widget.buttonsColor, fontWeight: FontWeight.bold, fontSize: 15),
      ),
    );
  }
}
