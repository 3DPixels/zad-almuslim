import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/widgets/app_dialog.dart';
import 'package:project_azkar/widgets/dua_card.dart';
import 'package:project_azkar/utils/app_colors.dart';

import 'cubits/azkar_cubit.dart';

/// Scrollable list view of azkar filtered between remaining and completed items.
class AzkarList extends StatelessWidget {
  /// Optional queue forwarded to [DuaCard] so in-flight exit animations commit on pop.
  final List<VoidCallback>? pendingActions;

  const AzkarList({super.key, this.pendingActions});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: const PageStorageKey<String>('list_tab'),
      slivers: [
        // Choice Chips
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
            child: ListChoiceChips(),
          ),
        ),

        // List View Container (only rebuilds when filter mode or item count changes)
        BlocSelector<AzkarCubit, AzkarState, ({bool showRead, int completed, int total})>(
          selector: (state) => (
            showRead: state.showReadList,
            completed: state.completedZekr,
            total: state.totalZekr,
          ),
          builder: (context, listMeta) {
            final state = context.read<AzkarCubit>().state;
            final displayItems = listMeta.showRead ? state.readItems : state.unreadItems;

            if (displayItems.isEmpty) {
              return SliverFillRemaining(
                child: !listMeta.showRead
                    ? const Row(
                        spacing: 5,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('تم الانتهاء من الأذكار!'),
                          Icon(Icons.check_circle_outline),
                        ],
                      )
                    : const Center(child: Text('لا توجد أذكار مقروءة')),
              );
            }

            return SliverList.builder(
              itemCount: displayItems.length,
              itemBuilder: (context, index) {
                final initialItem = displayItems[index];
                return BlocSelector<AzkarCubit, AzkarState, ZekrStateItem>(
                  key: ObjectKey(initialItem.supplication),
                  selector: (state) => state.items.firstWhere(
                    (e) => e.supplication == initialItem.supplication,
                    orElse: () => initialItem,
                  ),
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
                        onTap: () => context.read<AzkarCubit>().decrementCount(item.supplication),
                        onUndo: () => context.read<AzkarCubit>().undoCount(item.supplication),
                        onSkip: () => context.read<AzkarCubit>().skipZekr(item.supplication),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}

/// Filter chips (`أذكار باقية` / `تمت قراءتها`) and optional "Restore All" button.
class ListChoiceChips extends StatelessWidget {
  /// Creates the filter chip row for [AzkarList].
  const ListChoiceChips({super.key});

  /// Prompts the user for confirmation before restoring all read items back to unread.
  Future<void> _confirmRestoreAll(BuildContext context) async {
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
      context.read<AzkarCubit>().restoreAllRead();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.select(
      (AzkarCubit cubit) =>
          (showReadList: cubit.state.showReadList, hasReadItems: cubit.state.completedZekr > 0),
    );

    return Row(
      children: [
        ChoiceChip(
          label: const Text('أذكار باقية'),
          selected: !data.showReadList,
          onSelected: (_) => context.read<AzkarCubit>().toggleList(false),
          selectedColor: AppColors.primary.withValues(alpha: 0.2),
          checkmarkColor: AppColors.primary,
          backgroundColor: AppColors.darkGreenSurface,
        ),
        const SizedBox(width: 12),
        ChoiceChip(
          label: const Text('تمت قراءتها'),
          selected: data.showReadList,
          onSelected: (_) => context.read<AzkarCubit>().toggleList(true),
          selectedColor: AppColors.primary.withValues(alpha: 0.2),
          checkmarkColor: AppColors.primary,
          backgroundColor: AppColors.darkGreenSurface,
        ),
        const Spacer(),
        if (data.hasReadItems)
          IconButton(
            tooltip: 'إعادة الأذكار المقروءة',
            onPressed: () => _confirmRestoreAll(context),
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
