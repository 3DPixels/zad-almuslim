import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/data/repos/azkar/zekr_repo.dart';
import 'package:project_azkar/extensions/num_extension.dart';
import 'package:project_azkar/pages/azkar/azkar_page.dart';
import 'package:project_azkar/pages/azkar/models/cached_category_progress.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:project_azkar/utils/app_icons.dart';
import 'package:project_azkar/utils/enums.dart';
import 'package:project_azkar/widgets/app_snack_bar.dart';

import '../models/card_pallete_model.dart';
import 'gradient_card.dart';

/// Immutable visual and category metadata for a Home screen azkar shortcut card.
class _AzkarCardData {
  final String title;
  final String subtitle;
  final IconData? icon;
  final String? iconPath;
  final CardPalette palette;
  final DuaTime duaTime;

  const _AzkarCardData({
    required this.title,
    required this.subtitle,
    this.icon,
    this.iconPath,
    required this.palette,
    required this.duaTime,
  });
}

/// Static compile-time configuration for the 2x2 Home azkar category grid.
const List<_AzkarCardData> _azkarCards = [
  _AzkarCardData(
    title: 'أذكار الصباح',
    subtitle: 'بداية يوم مبارك',
    icon: Icons.wb_sunny,
    palette: CardPalette(
      iconColor: Color(0xFFF28512),
      glowColor: Color(0xFF32281F),
      gradientColor: Color(0xFF332F20),
    ),
    duaTime: DuaTime.day,
  ),
  _AzkarCardData(
    title: 'أذكار المساء',
    subtitle: 'نهاية يوم هادئة',
    icon: Icons.nights_stay,
    palette: CardPalette(
      iconColor: Color(0xFF7B85FA),
      glowColor: Color(0xFF1E202F),
      gradientColor: Color(0xFF222834),
    ),
    duaTime: DuaTime.night,
  ),
  _AzkarCardData(
    title: 'أذكار بعد الصلاة',
    subtitle: 'ختام الصلاة',
    iconPath: AppIcons.islamicSign,
    palette: CardPalette(
      iconColor: Color(0xFF17CE55),
      glowColor: Color(0xFF15281A),
      gradientColor: Color(0xFF1B3622),
    ),
    duaTime: DuaTime.afterPrayer,
  ),
  _AzkarCardData(
    title: 'أذكار قبل النوم',
    subtitle: 'ختام اليوم',
    icon: Icons.bed,
    palette: CardPalette(
      iconColor: Color(0xFFB983FC),
      glowColor: Color(0xFF211D2F),
      gradientColor: Color(0xFF282833),
    ),
    duaTime: DuaTime.beforeSleep,
  ),
];

/// Home screen 2x2 grid of azkar categories with cached daily completion summaries.
class HomeAzkarGrid extends StatefulWidget {
  const HomeAzkarGrid({super.key});

  @override
  State<HomeAzkarGrid> createState() => _HomeAzkarGridState();
}

/// Tracks cached daily card progress and refreshes across midnight when the app resumes.
class _HomeAzkarGridState extends State<HomeAzkarGrid> with WidgetsBindingObserver {
  /// Cached local date key (`YYYY-M-D`) from the last load or resume check.
  late String _lastDateKey;

  /// Cached daily progress snapshots for daily-persisting categories so `build()`
  /// never decodes JSON or re-scans repositories on unrelated parent rebuilds.
  final Map<DuaTime, CachedCategoryProgress> _dailyProgress = {};

  /// Prevents rapid double-taps from pushing two overlapping `AzkarPage` routes.
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _refreshDailyProgress();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Reloads today's progress summaries for all daily-persisting cards and updates [_lastDateKey].
  void _refreshDailyProgress() {
    _lastDateKey = AzkarCacheService.todayKey();
    for (final card in _azkarCards) {
      if (!card.duaTime.canPersistDaily) continue;
      final total = ZekrRepo.getAzkarByTime(card.duaTime).length;
      _dailyProgress[card.duaTime] = AzkarCacheService.getDailyProgress(card.duaTime, total);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Rebuild cards after midnight so yesterday's daily counts reset on Home.
    if (AzkarCacheService.todayKey() != _lastDateKey) {
      setState(_refreshDailyProgress);
    }
  }

  /// Opens [AzkarPage] for [card], refreshes progress upon return, and displays session feedback.
  Future<void> _openCategory(_AzkarCardData card) async {
    if (_isNavigating) return;
    _isNavigating = true;

    final route = MaterialPageRoute<int>(
      builder: (_) => AzkarPage(
        allSupplications: ZekrRepo.getAzkarByTime(card.duaTime),
        title: card.title,
        duaTime: card.duaTime,
      ),
    );

    final int? readInSession;
    try {
      readInSession = await Navigator.push<int>(context, route);
    } finally {
      _isNavigating = false;
    }

    if (!mounted) return;
    setState(_refreshDailyProgress);

    if (readInSession != null && readInSession > 0) {
      // Wait for AzkarPage's pop transition and Scaffold disposal to finish so the SnackBar
      // anchors directly above MainPage's NavigationBar instead of starting over it and jumping up.
      await route.completed;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;

      final message = card.duaTime.canPersistDaily
          ? 'أحسنت! قرأت ${readInSession.toArabic()} ذكر وتم حفظ تقدمك'
          : 'أحسنت! قرأت ${readInSession.toArabic()} ذكر وتمت إضافتها لمجموعك';
      AppSnackBar.show(
        context: context,
        message: message,
        icon: Icons.bookmark_added_rounded,
        duration: const Duration(seconds: 3),
      );
    }
  }

  /// Builds a single category card showing either today's completion ratio or its default subtitle.
  Widget _buildCard(_AzkarCardData card) {
    final progress = _dailyProgress[card.duaTime];
    final subtitle = (progress != null && progress.completedZekr > 0)
        ? '${progress.completedZekr}/${progress.totalZekr} مكتمل'
        : card.subtitle;

    return Expanded(
      child: GradientCard(
        palette: card.palette,
        title: card.title,
        subtitle: subtitle,
        icon: card.icon,
        iconPath: card.iconPath,
        onTap: () => _openCategory(card),
      ),
    );
  }

  /// Builds one equal-height pair of category cards.
  Widget _buildRow(_AzkarCardData first, _AzkarCardData second) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [_buildCard(first), _buildCard(second)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        spacing: 16,
        children: [
          _buildRow(_azkarCards[0], _azkarCards[1]),
          _buildRow(_azkarCards[2], _azkarCards[3]),
        ],
      ),
    );
  }
}
