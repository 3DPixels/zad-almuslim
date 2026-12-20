import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../utils/app_colors.dart';
import '../cubits/azkar_cubit.dart';

/// Displays the category completion counter (`completed/total`) and animated progress bar.
class DailyProgressWidget extends StatelessWidget {
  const DailyProgressWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final canPersistDaily = context.read<AzkarCubit>().duaTime.canPersistDaily;

    // Rebuilds ONLY when completed count (or total) changes.
    final data = context.select(
      (AzkarCubit cubit) => (completed: cubit.state.completedZekr, total: cubit.state.totalZekr),
    );
    final progress = data.total == 0 ? 0.0 : data.completed / data.total;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(canPersistDaily ? 'التقدم اليومي' : 'التقدم'),
            Text('${data.completed}/${data.total}'),
          ],
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: progress),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          builder: (context, animatedValue, child) {
            return LinearProgressIndicator(
              value: animatedValue,
              backgroundColor: AppColors.darkGreenSurface,
              color: AppColors.primary,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
            );
          },
        ),
      ],
    );
  }
}
