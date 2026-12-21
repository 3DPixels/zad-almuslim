import 'package:material_ui/material_ui.dart';

import '../../../utils/app_colors.dart';
import '../../../utils/enums.dart';

/// Inline 3-option segmented selector for choosing [NotificationBehaviour].
class NotificationBehaviourSelector extends StatelessWidget {
  final NotificationBehaviour selected;
  final bool isBusy;
  final ValueChanged<NotificationBehaviour> onSelected;

  const NotificationBehaviourSelector({
    super.key,
    required this.selected,
    required this.isBusy,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const Text(
            'صوت إشعارات الصلاة',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          IgnorePointer(
            ignoring: isBusy,
            child: Opacity(
              opacity: isBusy ? 0.5 : 1,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.darkPageBG,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.darkBorder),
                ),
                child: Row(
                  spacing: 4,
                  children: NotificationBehaviour.values.map((option) {
                    final isSelected = option == selected;
                    return Expanded(
                      child: Material(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.16)
                            : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.55)
                                : Colors.transparent,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onSelected(option),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                option.label,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected ? AppColors.primary : Colors.white70,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          Text(
            selected.subtitle,
            style: const TextStyle(fontSize: 12, color: AppColors.hint),
          ),
        ],
      ),
    );
  }
}
