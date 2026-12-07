import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:reel_text/reel_text.dart';

import 'cubits/azkar_cubit.dart';
import 'widgets/azkar_single_card.dart';

/// Swipeable card-by-card azkar view with central tap counter and flanking Undo/Skip controls.
class AzkarSingle extends StatefulWidget {
  /// Whether this tab is currently visible in the parent tab switcher.
  final bool isActive;

  const AzkarSingle({super.key, this.isActive = true});

  @override
  State<AzkarSingle> createState() => _AzkarSingleState();
}

class _AzkarSingleState extends State<AzkarSingle> {
  late final PageController _pageController;
  int _currentIndex = 0;
  bool _isAutoAdvancing = false;

  /// Generation token invalidating stale `nextPage` animations on swipe or tab switch.
  int _advanceToken = 0;

  @override
  void initState() {
    super.initState();
    final items = context.read<AzkarCubit>().state.items;
    final firstUnread = items.indexWhere((e) => !e.isCompleted);
    _currentIndex = firstUnread != -1 ? firstUnread : 0;

    _pageController = PageController(initialPage: _currentIndex, viewportFraction: 0.88);
  }

  @override
  void didUpdateWidget(covariant AzkarSingle oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.isActive && !widget.isActive) {
      // Clear auto-advance lock when TickerMode pauses animations on tab exit.
      _advanceToken++;
      _isAutoAdvancing = false;
      return;
    }

    if (!oldWidget.isActive && widget.isActive) {
      final items = context.read<AzkarCubit>().state.items;
      if (items.isEmpty) return;

      final safeIndex = _currentIndex.clamp(0, items.length - 1);
      if (items[safeIndex].isCompleted) {
        final firstUnread = items.indexWhere((e) => !e.isCompleted);
        if (firstUnread != -1 && firstUnread != safeIndex) {
          _advanceToken++;
          _isAutoAdvancing = false;
          _currentIndex = firstUnread;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _pageController.hasClients) {
              _pageController.jumpToPage(firstUnread);
            }
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _jumpToPage(int targetIndex) {
    _advanceToken++;
    _isAutoAdvancing = false;
    setState(() => _currentIndex = targetIndex);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(targetIndex);
    }
  }

  void _onPageChanged(int newIndex) {
    final previousIndex = _currentIndex;
    _advanceToken++;
    setState(() {
      _currentIndex = newIndex;
      _isAutoAdvancing = false;
    });
    // Reset recount counter on the card we just left so revisiting starts fresh.
    context.read<AzkarCubit>().resetRecount(previousIndex);
  }

  Future<void> _advanceToNextCard(int fromIndex, int totalCount) async {
    if (fromIndex >= totalCount - 1 || !_pageController.hasClients) return;
    final token = ++_advanceToken;
    _isAutoAdvancing = true;
    await _pageController.nextPage(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
    if (mounted && token == _advanceToken) {
      _isAutoAdvancing = false;
    }
  }

  Future<void> _onCounterTap(int totalCount) async {
    if (_isAutoAdvancing) return;

    final cubit = context.read<AzkarCubit>();
    final index = _currentIndex;
    final willAutoAdvance = index < totalCount - 1;
    final hitZero = cubit.decrementSingleCount(index, willAutoAdvance: willAutoAdvance);

    if (hitZero) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }

    // Auto-advance immediately unless this is the last card or all azkar just completed.
    if (hitZero && cubit.state.unreadItems.isNotEmpty && willAutoAdvance) {
      await _advanceToNextCard(index, totalCount);
    }
  }

  Future<void> _onSkipTap(ZekrStateItem item, int totalCount) async {
    if (_isAutoAdvancing || item.isCompleted) return;
    HapticFeedback.mediumImpact();

    final cubit = context.read<AzkarCubit>();
    final index = _currentIndex;
    cubit.skipZekr(item.supplication);

    if (cubit.state.unreadItems.isNotEmpty && index < totalCount - 1) {
      await _advanceToNextCard(index, totalCount);
    }
  }

  void _onUndoTap(ZekrStateItem item) {
    if (_isAutoAdvancing) return;
    if (!item.isCompleted && item.currentCount == item.targetCount) return;

    HapticFeedback.selectionClick();
    context.read<AzkarCubit>().undoCount(item.supplication);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AzkarCubit, AzkarState>(
      listenWhen: (previous, current) => previous.completedZekr > 0 && current.completedZekr == 0,
      listener: (context, state) {
        if (state.items.isNotEmpty) {
          _jumpToPage(0);
        }
      },
      child: BlocBuilder<AzkarCubit, AzkarState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return const Center(
              child: Text('لا توجد أذكار', style: TextStyle(fontSize: 18, color: Colors.white70)),
            );
          }

          final safeIndex = _currentIndex.clamp(0, state.items.length - 1);
          final currentItem = state.items[safeIndex];
          final canUndo =
              currentItem.isCompleted || currentItem.currentCount != currentItem.targetCount;
          final canSkip = !currentItem.isCompleted;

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
                      itemCount: state.items.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) {
                        final item = state.items[index];

                        return AnimatedBuilder(
                          animation: _pageController,
                          builder: (context, child) {
                            double page = safeIndex.toDouble();
                            if (_pageController.position.hasContentDimensions) {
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
                              child: AzkarSingleCard(
                                supplication: item.supplication,
                                isCompleted: item.isCompleted,
                                cardNumber: index + 1,
                                totalCards: state.items.length,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Undo, Counter, and Skip Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 28,
                    children: [
                      _SideActionButton(
                        icon: Icons.undo_rounded,
                        label: 'تراجع',
                        enabled: canUndo,
                        onTap: () => _onUndoTap(currentItem),
                      ),
                      GestureDetector(
                        onTap: () => _onCounterTap(state.items.length),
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
                        enabled: canSkip,
                        flipIconInRtl: true,
                        onTap: () => _onSkipTap(currentItem, state.items.length),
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
              ),
            ),
          );
        },
      ),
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
