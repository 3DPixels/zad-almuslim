import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/widgets/app_dialog.dart';
import 'package:project_azkar/widgets/dua_card.dart';

import 'controllers/pending_actions_controller.dart';
import 'cubits/azkar_cubit.dart';

/// Filterable list tab showing either remaining (`أذكار باقية`) or completed (`تمت قراءتها`) azkar,
/// with a horizontal Material shared-axis transition when switching filters.
class AzkarList extends StatelessWidget {
  /// Optional controller forwarded to [DuaCard] and [ListChoiceChips] so in-flight
  /// exit animations commit cleanly before filter switches, restores, or pops.
  final PendingActionsController? pendingActions;

  /// Optional callback invoked when the user switches filter chips (used by `AzkarPage`
  /// to expand a collapsed title when switching into a short or empty filtered list).
  final VoidCallback? onFilterChanged;

  const AzkarList({super.key, this.pendingActions, this.onFilterChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Filter chips + optional Restore All action
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          child: ListChoiceChips(pendingActions: pendingActions, onFilterChanged: onFilterChanged),
        ),

        // Animated filter switch (rebuilds transition only when `showReadList` flips)
        Expanded(
          child: BlocSelector<AzkarCubit, AzkarState, bool>(
            selector: (state) => state.showReadList,
            builder: (context, showRead) {
              return PageTransitionSwitcher(
                duration: const Duration(milliseconds: 260),
                // Forward (`false`) when moving from Remaining -> Completed, reverse (`true`) when going back.
                reverse: !showRead,
                transitionBuilder: (child, primaryAnimation, secondaryAnimation) {
                  return SharedAxisTransition(
                    animation: primaryAnimation,
                    secondaryAnimation: secondaryAnimation,
                    transitionType: SharedAxisTransitionType.horizontal,
                    // Keep transparent so the page's dark-green background shows cleanly with no flash.
                    fillColor: Colors.transparent,
                    child: child,
                  );
                },
                child: _AzkarFilteredList(
                  key: ValueKey<bool>(showRead),
                  showRead: showRead,
                  pendingActions: pendingActions,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Scrollable list for one filter side (either remaining or completed items).
class _AzkarFilteredList extends StatelessWidget {
  /// Whether this list displays completed items (`true`) or remaining items (`false`).
  final bool showRead;

  /// Optional controller forwarded to each [DuaCard].
  final PendingActionsController? pendingActions;

  const _AzkarFilteredList({super.key, required this.showRead, this.pendingActions});

  @override
  Widget build(BuildContext context) {
    // Capture the cubit once from this stable context so card callbacks never look up
    // a deactivated per-item BlocSelector context after unmount.
    final cubit = context.read<AzkarCubit>();

    // Rebuild the list structure ONLY when items move between remaining and completed.
    return BlocSelector<AzkarCubit, AzkarState, int>(
      selector: (state) => state.completedZekr,
      builder: (context, _) {
        final state = cubit.state;

        if (state.items.isEmpty) {
          return const Center(child: Text('لا توجد أذكار'));
        }

        final displayItems = showRead ? state.readItems : state.unreadItems;

        if (displayItems.isEmpty) {
          return Center(
            child: !showRead
                ? const Row(
                    spacing: 5,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [Text('تم الانتهاء من الأذكار!'), Icon(Icons.check_circle_outline)],
                  )
                : const Text('لا توجد أذكار مقروءة'),
          );
        }

        return ListView.builder(
          key: PageStorageKey<String>(showRead ? 'read_list' : 'unread_list'),
          // Bottom inset lets the final card scroll clear of system gesture navigation bars.
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          itemCount: displayItems.length,
          itemBuilder: (context, index) {
            // Use each item's canonical index for O(1) selection and cubit mutations.
            final itemIndex = displayItems[index].index;
            return BlocSelector<AzkarCubit, AzkarState, ZekrItem>(
              key: ValueKey<int>(itemIndex),
              selector: (state) => state.items[itemIndex],
              builder: (context, item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: DuaCard(
                    supplication: item.supplication,
                    buttonsColor: AppColors.primary,
                    borderColor: AppColors.primary.withValues(alpha: 0.15),
                    bottomColor: AppColors.darkGreenNavBarBG,
                    containerBackgroundColor: AppColors.darkGreenSurface,
                    enableCounter: true,
                    currentCount: item.currentCount,
                    targetCount: item.targetCount,
                    pendingActions: pendingActions,
                    onTap: () => cubit.decrementCount(itemIndex),
                    onUndo: () => cubit.undoCount(itemIndex),
                    onSkip: () => cubit.skipZekr(itemIndex),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Filter chips (`أذكار باقية` / `تمت قراءتها`) and optional "Restore All" button.
class ListChoiceChips extends StatelessWidget {
  /// Optional controller flushed before switching lists or restoring all items.
  final PendingActionsController? pendingActions;

  /// Optional callback fired when switching between filter chips.
  final VoidCallback? onFilterChanged;

  const ListChoiceChips({super.key, this.pendingActions, this.onFilterChanged});

  /// Switches between remaining (`false`) and completed (`true`) lists after flushing animations.
  void _selectFilter(AzkarCubit cubit, bool showRead) {
    if (cubit.state.showReadList == showRead) return;
    pendingActions?.flushAll();
    cubit.toggleList(showRead);
    onFilterChanged?.call();
  }

  /// Prompts the user for confirmation before restoring all read items back to unread.
  Future<void> _confirmRestoreAll(BuildContext context, AzkarCubit cubit) async {
    final confirmed = await AppDialog.show<bool>(
      context,
      icon: Icons.restart_alt_rounded,
      iconColor: AppColors.primary,
      title: 'إعادة جميع الأذكار',
      content:
          'سيتم إعادة جميع الأذكار المقروءة إلى قائمة الأذكار الباقية مع الاحتفاظ بمجموعك الكلي.',
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
          ),
          child: const Text('إعادة الكل'),
        ),
      ],
    );

    if (confirmed == true && context.mounted) {
      pendingActions?.flushAll();
      cubit.restoreAllRead();
      onFilterChanged?.call();
    }
  }

  /// Builds a consistently styled filter [ChoiceChip].
  Widget _buildChip({required String label, required bool selected, required VoidCallback onTap}) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary.withValues(alpha: 0.2),
      checkmarkColor: AppColors.primary,
      backgroundColor: AppColors.darkGreenSurface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AzkarCubit>();
    final data = context.select(
      (AzkarCubit c) =>
          (showReadList: c.state.showReadList, hasReadItems: c.state.completedZekr > 0),
    );

    return Row(
      children: [
        _buildChip(
          label: 'أذكار باقية',
          selected: !data.showReadList,
          onTap: () => _selectFilter(cubit, false),
        ),
        const SizedBox(width: 12),
        _buildChip(
          label: 'تمت قراءتها',
          selected: data.showReadList,
          onTap: () => _selectFilter(cubit, true),
        ),
        const Spacer(),
        if (data.hasReadItems)
          IconButton(
            tooltip: 'إعادة الأذكار المقروءة',
            onPressed: () => _confirmRestoreAll(context, cubit),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.darkGreenSurface,
              foregroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
            ),
            icon: const Icon(Icons.restart_alt_rounded, size: 20),
          ),
      ],
    );
  }
}
