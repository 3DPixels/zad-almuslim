import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:reel_text/reel_text.dart';

import 'cubits/azkar_cubit.dart';
import 'widgets/azkar_single_card.dart';

/// Swipeable card-by-card azkar view with central tap counter and flanking Undo/Skip controls.
class AzkarSingle extends StatefulWidget {
  /// Previously viewed card index passed by `AzkarPage` to restore position across tab switches.
  final int? initialIndex;

  /// Notifies `AzkarPage` whenever the centered card index changes so it can be restored later.
  final ValueChanged<int>? onIndexChanged;

  const AzkarSingle({super.key, this.initialIndex, this.onIndexChanged});

  @override
  State<AzkarSingle> createState() => _AzkarSingleState();
}

class _AzkarSingleState extends State<AzkarSingle> {
  /// Controls horizontal carousel swiping and deterministic auto-advance transitions.
  late final PageController _pageController;

  /// Currently centered card index in [PageView].
  int _currentIndex = 0;

  /// True while an auto-advance page animation is in progress (blocks extra taps).
  bool _isAutoAdvancing = false;

  /// Generation token invalidating stale `animateToPage` callbacks after manual swipes.
  int _advanceToken = 0;

  @override
  void initState() {
    super.initState();
    final items = context.read<AzkarCubit>().state.items;
    _currentIndex = _resolveStartingIndex(items);
    widget.onIndexChanged?.call(_currentIndex);

    _pageController = PageController(initialPage: _currentIndex, viewportFraction: 0.88);
  }

  /// Picks the starting card when mounting `AzkarSingle`:
  /// - Restores [AzkarSingle.initialIndex] if it is still unread.
  /// - Otherwise jumps to the first unread card (e.g., if the saved card was completed in List).
  /// - If all cards are completed, restores [AzkarSingle.initialIndex] (or `0` on first visit).
  int _resolveStartingIndex(List<ZekrItem> items) {
    if (items.isEmpty) return 0;

    final saved = widget.initialIndex;
    final hasValidSaved = saved != null && saved >= 0 && saved < items.length;
    if (hasValidSaved && !items[saved].isCompleted) {
      return saved;
    }

    final firstUnread = items.indexWhere((e) => !e.isCompleted);
    if (firstUnread != -1) return firstUnread;

    return hasValidSaved ? saved : 0;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Syncs [_currentIndex] when the user swipes or auto-advance settles, resetting recount on the left card.
  void _onPageChanged(int newIndex) {
    if (newIndex == _currentIndex) {
      _isAutoAdvancing = false;
      return;
    }
    final previousIndex = _currentIndex;
    _advanceToken++;
    setState(() {
      _currentIndex = newIndex;
      _isAutoAdvancing = false;
    });
    widget.onIndexChanged?.call(newIndex);
    // Reset recount counter on the card we just left so revisiting starts fresh.
    context.read<AzkarCubit>().resetRecount(previousIndex);
  }

  /// Deterministically animates the carousel from [fromIndex] to the next card.
  Future<void> _advanceToNextCard(int fromIndex, int totalCount) async {
    if (fromIndex >= totalCount - 1 || !_pageController.hasClients) return;
    final token = ++_advanceToken;
    _isAutoAdvancing = true;
    await _pageController.animateToPage(
      fromIndex + 1,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
    if (mounted && token == _advanceToken) {
      _isAutoAdvancing = false;
    }
  }

  /// Handles central counter button taps, decrementing or recounting and auto-advancing when hitting 0.
  Future<void> _onCounterTap(int totalCount) async {
    if (_isAutoAdvancing) return;

    final cubit = context.read<AzkarCubit>();
    final index = _currentIndex.clamp(0, totalCount - 1);
    final hadUnreadBefore = cubit.state.hasUnreadItems;
    final willAutoAdvance = index < totalCount - 1;

    final hitZero = cubit.decrementSingleCount(index, willAutoAdvance: willAutoAdvance);
    // Only suppress auto-advance when this tap just finished the final unread zekr
    // (which triggers CompletionPage). Recounting an already-completed deck still advances.
    final justFinishedAll = hadUnreadBefore && !cubit.state.hasUnreadItems;

    if (hitZero) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }

    if (hitZero && !justFinishedAll && willAutoAdvance) {
      await _advanceToNextCard(index, totalCount);
    }
  }

  /// Skips the currently focused unread card and advances if more cards remain.
  Future<void> _onSkipTap(int index, int totalCount) async {
    if (_isAutoAdvancing) return;
    final cubit = context.read<AzkarCubit>();
    if (cubit.state.items[index].isCompleted) return;

    HapticFeedback.mediumImpact();
    cubit.skipZekr(index);

    if (cubit.state.hasUnreadItems && index < totalCount - 1) {
      await _advanceToNextCard(index, totalCount);
    }
  }

  /// Reverts progress on the currently focused card back to its full repetition count.
  void _onUndoTap(int index) {
    if (_isAutoAdvancing) return;
    final cubit = context.read<AzkarCubit>();
    if (!cubit.state.items[index].canUndo) return;

    HapticFeedback.selectionClick();
    cubit.undoCount(index);
  }

  @override
  Widget build(BuildContext context) {
    // Only read the immutable category length here; per-card completion and active controls
    // subscribe narrowly so taps never rebuild the entire PageView or auto-shrink text.
    final totalCount = context.select((AzkarCubit cubit) => cubit.state.totalZekr);

    if (totalCount == 0) {
      return const Center(
        child: Text('لا توجد أذكار', style: TextStyle(fontSize: 18, color: Colors.white70)),
      );
    }

    final safeIndex = _currentIndex.clamp(0, totalCount - 1);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 16.0, bottom: 20.0),
        child: Column(
          children: [
            // Centered Carousel with Peeking Adjacent Cards
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                padEnds: true,
                itemCount: totalCount,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final supplication = context.read<AzkarCubit>().state.items[index].supplication;

                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, child) {
                      var page = safeIndex.toDouble();
                      if (_pageController.hasClients &&
                          _pageController.position.hasContentDimensions) {
                        page = _pageController.page ?? safeIndex.toDouble();
                      }
                      final distance = (page - index).abs().clamp(0.0, 1.0);
                      final scale = 1.0 - (distance * 0.06);
                      final opacity = 1.0 - (distance * 0.45);

                      return Transform.scale(
                        scale: scale,
                        child: Opacity(opacity: opacity, child: child),
                      );
                    },
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        // Rebuilds this card ONLY when its own `isCompleted` badge/border flips.
                        child: BlocSelector<AzkarCubit, AzkarState, bool>(
                          selector: (state) => state.items[index].isCompleted,
                          builder: (context, isCompleted) {
                            return AzkarSingleCard(
                              supplication: supplication,
                              isCompleted: isCompleted,
                              cardNumber: index + 1,
                              totalCards: totalCount,
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // Bottom Counter, Undo, Skip, and Status Hint (rebuilds only for the active card)
            _AzkarSingleControls(
              index: safeIndex,
              onCounterTap: () => _onCounterTap(totalCount),
              onUndoTap: () => _onUndoTap(safeIndex),
              onSkipTap: () => _onSkipTap(safeIndex, totalCount),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom action cluster (Undo, central ReelText counter, Skip, and status hint)
/// scoped strictly to the currently centered card at [index].
class _AzkarSingleControls extends StatelessWidget {
  /// Index of the currently focused zekr item in `AzkarState.items`.
  final int index;

  final VoidCallback onCounterTap;
  final VoidCallback onUndoTap;
  final VoidCallback onSkipTap;

  const _AzkarSingleControls({
    required this.index,
    required this.onCounterTap,
    required this.onUndoTap,
    required this.onSkipTap,
  });

  @override
  Widget build(BuildContext context) {
    final currentItem = context.select((AzkarCubit cubit) => cubit.state.items[index]);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 28,
          children: [
            _SideActionButton(
              icon: Icons.undo_rounded,
              label: 'تراجع',
              enabled: currentItem.canUndo,
              onTap: onUndoTap,
            ),
            GestureDetector(
              onTap: onCounterTap,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: ReelText(
                  '${currentItem.singleDisplayCount}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            _SideActionButton(
              icon: Icons.skip_next_rounded,
              label: 'تخطي',
              enabled: !currentItem.isCompleted,
              flipIconInRtl: true,
              onTap: onSkipTap,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          currentItem.isCompleted ? 'تمت قراءته • اضغط للإعادة' : 'اضغط للعد',
          style: TextStyle(
            color: currentItem.isCompleted ? AppColors.primary : Colors.white54,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

/// Compact circular action button flanking the central counter for Undo and Skip.
class _SideActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final bool flipIconInRtl;
  final VoidCallback onTap;

  const _SideActionButton({
    required this.icon,
    required this.label,
    required this.enabled,
    this.flipIconInRtl = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    Widget iconWidget = Icon(icon, size: 22, color: AppColors.primary);
    if (flipIconInRtl && isRtl) {
      iconWidget = Transform.flip(flipX: true, child: iconWidget);
    }

    return Opacity(
      opacity: enabled ? 1.0 : 0.32,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Material(
            color: AppColors.darkGreenSurface,
            shape: CircleBorder(
              side: BorderSide(color: AppColors.primary.withValues(alpha: enabled ? 0.28 : 0.12)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: SizedBox(width: 48, height: 48, child: Center(child: iconWidget)),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
