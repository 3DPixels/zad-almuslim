import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:reel_text/reel_text.dart';

import '../../extensions/num_extension.dart';
import '../../utils/app_colors.dart';

/// Celebration screen shown when the user completes all azkar in a category.
class CompletionPage extends StatefulWidget {
  /// Display title of the completed category (e.g., `أذكار الصباح`).
  final String categoryTitle;

  /// Total repetitions belonging to the completed azkar category.
  final int totalRead;

  /// Repetitions credited during this visit, used to animate the lifetime
  /// `ReelText` roll-up without re-writing cache.
  final int addedInSession;

  const CompletionPage({
    super.key,
    required this.categoryTitle,
    required this.totalRead,
    this.addedInSession = 0,
  });

  @override
  State<CompletionPage> createState() => _CompletionPageState();
}

class _CompletionPageState extends State<CompletionPage> {
  /// Delay before rolling the lifetime total upward so the user sees the transition.
  static const _rollUpDelay = Duration(milliseconds: 600);

  /// Animated lifetime count currently displayed by [ReelText].
  late int _displayedLifetimeCount;

  /// Final lifetime total read from cache at page initialization.
  late final int _targetLifetimeTotal;

  /// Cancellable timer driving the delayed roll-up animation.
  Timer? _rollUpTimer;

  @override
  void initState() {
    super.initState();
    // Lifetime total is already persisted synchronously by AzkarCubit as each zekr finishes.
    _targetLifetimeTotal = AzkarCacheService.getLifetimeAzkarCount();

    // Start ReelText at the pre-session lifetime count so it animates upward cleanly.
    _displayedLifetimeCount = (_targetLifetimeTotal - widget.addedInSession).clamp(
      0,
      _targetLifetimeTotal,
    );

    if (_displayedLifetimeCount < _targetLifetimeTotal) {
      _rollUpTimer = Timer(_rollUpDelay, () {
        if (!mounted) return;
        setState(() => _displayedLifetimeCount = _targetLifetimeTotal);
      });
    }
  }

  @override
  void dispose() {
    _rollUpTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline, size: 100, color: AppColors.primary),
                const SizedBox(height: 24),
                const Text(
                  'تقبل الله!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  'أتممت ${widget.categoryTitle} • ${widget.totalRead.toArabic()} ذكراً وتكبيراً',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, color: Colors.white70),
                ),
                const SizedBox(height: 16),
                // Wrap prevents horizontal overflow at large OS font scales or high lifetime counts.
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    const Text(
                      'مجموع أذكارك الكلي:',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    ReelText(
                      _displayedLifetimeCount.toArabic(),
                      options: const ReelTextOptions(duration: Duration(milliseconds: 600)),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('العودة للرئيسية'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
