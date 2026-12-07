import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:project_azkar/utils/app_fonts.dart';
import 'package:project_azkar/widgets/app_snack_bar.dart';
import 'package:project_azkar/widgets/dua_details_sheet.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models/dua_model.dart';

class DuaCard extends StatefulWidget {
  final DuaModel supplication;
  final Color buttonsColor;
  final Color borderColor;
  final Color bottomColor;
  final Color containerBackgroundColor;

  /// Optional 1-based index label shown when [enableCounter] is `false`.
  final int? duaIndex;

  // Optional parameters for counting functionality
  /// Whether tap-to-count, hold-to-skip, and undo controls are active.
  final bool enableCounter;

  /// Remaining repetitions before completion (`0` when completed).
  final int currentCount;

  /// Target repetitions defined by [supplication].
  final int targetCount;

  final VoidCallback? onTap;
  final VoidCallback? onUndo;
  final VoidCallback? onSkip;

  /// Optional parent-owned queue of in-flight exit-animation commit closures.
  ///
  /// When provided, pending final-tap/skip/undo commits can be flushed
  /// synchronously if the user navigates back before the exit animation ends.
  final List<VoidCallback>? pendingActions;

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

  /// True while the card is fading out prior to collapse.
  bool isFading = false;

  /// True once the card height collapses to zero at the end of exit animation.
  bool isCollapsed = false;

  /// True while the user is holding the card to trigger hold-to-skip feedback.
  bool isLongPressing = false;

  /// Timer tracking the 600ms hold duration before triggering skip.
  Timer? _holdTimer;

  final iconsColor = const Color(0xFF94A3B8);
  final fadeDuration = const Duration(milliseconds: 200);
  final sizeDuration = const Duration(milliseconds: 250);

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  /// Registers [callback] in [DuaCard.pendingActions], animates fade + collapse,
  /// and invokes [callback] exactly once (either after animation or on early pop).
  Future<void> _animateExitAndCommit(VoidCallback? callback, {bool resetLongPress = false}) async {
    // 1. Flag to guarantee `callback` (e.g. cubit.decrementCount) can NEVER run twice.
    bool committed = false;

    // 2. Wrap `callback` in a safe, one-time-use function called `commit`.
    late final VoidCallback commit;
    commit = () {
      if (committed) return; // Already ran? Do nothing.
      committed = true; // Mark as ran.
      widget.pendingActions?.remove(commit); // Remove ourselves from the parent's list.
      callback?.call(); // Actually notify AzkarCubit!
    };

    // 3. Register `commit` with AzkarPage so AzkarPage knows "this card is mid-animation".
    widget.pendingActions?.add(commit);

    // 4. Start fading the card out (200ms).
    setState(() {
      if (resetLongPress) isLongPressing = false;
      isFading = true;
    });
    await Future.delayed(fadeDuration);
    if (!mounted) return; // If page already closed, stop animating (commit already ran via flush!).

    // 5. Collapse the card's height to 0 (250ms).
    setState(() {
      isCollapsed = true;
    });
    await Future.delayed(sizeDuration);
    if (!mounted) return;

    // 6. Normal path (user stayed on page): animation finished, run `commit()` now.
    commit();
  }

  /// Handles card tap: animates exit on final rep (`1 -> 0`) or decrements immediately.
  void _handleTap() {
    if (isFading || isCollapsed) return;

    if (widget.currentCount == 1) {
      _holdTimer?.cancel();
      HapticFeedback.mediumImpact();
      _animateExitAndCommit(widget.onTap);
    } else {
      HapticFeedback.selectionClick();
      widget.onTap?.call();
    }
  }

  /// Handles Undo button tap on a completed card with fade/collapse animation.
  void _handleUndo() {
    if (isFading || isCollapsed) return;
    _animateExitAndCommit(widget.onUndo);
  }

  // --- Hold-to-Skip Logic ---

  /// Starts the hold-to-skip visual shake and 600ms completion timer.
  void _startLongPress() {
    if (isFading || isCollapsed) return;

    // 1. Initial vibration when the half-second hold is registered
    HapticFeedback.selectionClick();

    // 2. Trigger the flutter_animate scale and shake
    setState(() {
      isLongPressing = true;
    });

    // 3. Start a timer matching the animation duration (600ms)
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted || isFading || isCollapsed) return;

      // 4. If they held it the whole time, trigger heavy vibration and skip!
      HapticFeedback.heavyImpact();
      _handleSkip();
    });
  }

  /// Cancels an active hold-to-skip gesture when the user lifts or moves away early.
  void _cancelLongPress() {
    // If user lets go early, cancel the timer and reset the scale/shake
    _holdTimer?.cancel();
    if (isLongPressing) {
      setState(() {
        isLongPressing = false;
      });
    }
  }

  /// Stops the hold shake and animates the card out before committing [DuaCard.onSkip].
  void _handleSkip() {
    if (isFading || isCollapsed) return;
    _animateExitAndCommit(widget.onSkip, resetLongPress: true);
  }

  @override
  Widget build(BuildContext context) {
    final bool canTap = widget.enableCounter && widget.currentCount > 0;

    return AnimatedSize(
      duration: sizeDuration,
      curve: Curves.easeInOut,
      child: isCollapsed
          ? const SizedBox(width: double.infinity, height: 0)
          : AnimatedOpacity(
              duration: fadeDuration,
              opacity: isFading ? 0 : 1,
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
                                            if (!(widget.supplication.benefit.isEmpty &&
                                                widget.supplication.source.isEmpty))
                                              Divider(thickness: 1, color: widget.borderColor),
                                            if (widget.supplication.benefit.isNotEmpty)
                                              Text(
                                                widget.supplication.benefit,
                                                maxLines: 3,
                                                overflow: .ellipsis,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodyLarge?.copyWith(color: iconsColor),
                                              ),
                                            if (widget.supplication.source.isNotEmpty)
                                              TextButton.icon(
                                                onPressed: () {
                                                  showModalBottomSheet(
                                                    context: context,
                                                    backgroundColor:
                                                        widget.containerBackgroundColor,
                                                    showDragHandle: true,
                                                    isScrollControlled: true,
                                                    builder: (context) => DuaDetailsSheet(
                                                      source: widget.supplication.source,
                                                      benefit:
                                                          widget.supplication.benefitSource ??
                                                          widget.supplication.benefit,
                                                      buttonsColor: widget.buttonsColor,
                                                    ),
                                                  );
                                                },
                                                style: TextButton.styleFrom(
                                                  foregroundColor: widget.buttonsColor,
                                                  textStyle: Theme.of(context).textTheme.bodyMedium
                                                      ?.copyWith(
                                                        fontFamily: AppFonts.notoSans,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                ),
                                                label: Text(widget.supplication.source),
                                                icon: const Icon(Icons.menu_book),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Bottom container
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
                                      // IconButton(
                                      //   onPressed: () {},
                                      //   icon: const Icon(Icons.favorite_border),
                                      //   color: iconsColor,
                                      // ),
                                      IconButton(
                                        onPressed: () async {
                                          await Clipboard.setData(
                                            ClipboardData(text: widget.supplication.dua),
                                          );
                                          if (!context.mounted) return;
                                          AppSnackBar.show(
                                            context: context,
                                            message: 'تم نسخ الدعاء',
                                            icon: Icons.copy_rounded,
                                            duration: const Duration(seconds: 3),
                                          );
                                        },
                                        icon: const Icon(Icons.copy_rounded),
                                        color: iconsColor,
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          final String originalText =
                                              widget.supplication.benefit.isNotEmpty
                                              ? '${widget.supplication.dua} - ${widget.supplication.benefit}'
                                              : widget.supplication.dua;
                                          // \u200F is the Unicode Right-to-Left Mark
                                          // It forces the receiving app's text editor to treat the string as RTL
                                          final String textToShare = '\u200F$originalText';
                                          SharePlus.instance.share(
                                            ShareParams(title: 'Dua share', text: textToShare),
                                          );
                                        },
                                        icon: const Icon(Icons.share),
                                        color: iconsColor,
                                      ),
                                      const Spacer(),

                                      // The 3 States Logic
                                      if (!widget.enableCounter)
                                        // State 1: Counter disabled (Standard view for rest of app)
                                        Text(
                                          'Dua #${widget.duaIndex ?? 1}',
                                          style: TextStyle(
                                            color: iconsColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 15,
                                          ),
                                        )
                                      else if (widget.currentCount == 0)
                                        // State 3: Counter enabled, but count is 0 (Show Undo)
                                        TextButton.icon(
                                          onPressed: _handleUndo,
                                          icon: const Icon(Icons.undo),
                                          label: const Text('تراجع'),
                                          style: TextButton.styleFrom(
                                            foregroundColor: widget.buttonsColor,
                                          ),
                                        )
                                      else
                                        // State 2: Counter enabled, count > 0 (Show Progress)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: widget.buttonsColor.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '${widget.currentCount} / ${widget.targetCount}',
                                            style: TextStyle(
                                              color: widget.buttonsColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                          .animate(target: isLongPressing ? 1 : 0)
                          .scale(
                            end: const Offset(1.05, 1.05),
                            duration: 500.ms,
                            curve: Curves.easeOut,
                          )
                          .shake(
                            hz: 5,
                            offset: Offset(3, 3),
                            rotation: 0.01, // Adds a slight tilt to the shake
                            duration: 500.ms,
                          ),
                ),
              ),
            ),
    );
  }
}
