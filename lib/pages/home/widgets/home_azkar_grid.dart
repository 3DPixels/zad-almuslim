import 'package:flutter/material.dart';
import 'package:project_azkar/data/repos/azkar/zekr_repo.dart';
import 'package:project_azkar/extensions/num_extension.dart';
import 'package:project_azkar/pages/azkar/azkar_page.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:project_azkar/utils/app_icons.dart';
import 'package:project_azkar/utils/enums.dart';
import 'package:project_azkar/widgets/app_snack_bar.dart';

import '../models/card_pallete_model.dart';
import 'gradient_card.dart';

class AzkarCardData {
  final String title;
  final String subtitle;
  final IconData? icon;
  final String? iconPath;
  final CardPalette palette;
  final DuaTime duaTime;

  const AzkarCardData({
    required this.title,
    required this.subtitle,
    this.icon,
    this.iconPath,
    required this.palette,
    required this.duaTime,
  });
}

final List<AzkarCardData> azkarCards = [
  AzkarCardData(
    title: 'أذكار الصباح',
    subtitle: 'بداية يوم مبارك',
    icon: Icons.wb_sunny,
    palette: const CardPalette(
      iconColor: Color(0xFFF28512),
      glowColor: Color(0xFF32281F),
      gradientColor: Color(0xFF332F20),
    ),
    duaTime: DuaTime.day,
  ),
  AzkarCardData(
    title: 'أذكار المساء',
    subtitle: 'نهاية يوم هادئة',
    icon: Icons.nights_stay,
    palette: const CardPalette(
      iconColor: Color(0xFF7B85FA),
      glowColor: Color(0xFF1E202F),
      gradientColor: Color(0xFF222834),
    ),
    duaTime: DuaTime.night,
  ),
  AzkarCardData(
    title: 'أذكار بعد الصلاة',
    subtitle: 'ختام الصلاة',
    iconPath: AppIcons.islamicSign,
    palette: const CardPalette(
      iconColor: Color(0xFF17CE55),
      glowColor: Color(0xFF15281A),
      gradientColor: Color(0xFF1B3622),
    ),
    duaTime: DuaTime.afterPrayer,
  ),
  AzkarCardData(
    title: 'أذكار قبل النوم',
    subtitle: 'ختام اليوم',
    icon: Icons.bed,
    palette: const CardPalette(
      iconColor: Color(0xFFB983FC),
      glowColor: Color(0xFF211D2F),
      gradientColor: Color(0xFF282833),
    ),
    duaTime: DuaTime.beforeSleep,
  ),
];

class HomeAzkarGrid extends StatefulWidget {
  const HomeAzkarGrid({super.key});

  @override
  State<HomeAzkarGrid> createState() => _HomeAzkarGridState();
}

/// Tracks daily card progress and refreshes across midnight when the app resumes.
class _HomeAzkarGridState extends State<HomeAzkarGrid> with WidgetsBindingObserver {
  /// Cached local date key (`YYYY-M-D`) from the last build/resume check.
  late String _lastDateKey;

  /// Computes today's local calendar key (`YYYY-M-D`) for midnight rollover detection.
  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  @override
  void initState() {
    super.initState();
    _lastDateKey = _todayKey();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final today = _todayKey();
      // Rebuild cards after midnight so yesterday's daily counts reset on Home.
      if (today != _lastDateKey) {
        _lastDateKey = today;
        setState(() {});
      }
    }
  }

  Widget _buildCard(BuildContext context, AzkarCardData card) {
    final supplications = ZekrRepo.getAzkarByTime(card.duaTime);
    String progressText = card.subtitle;
    if (card.duaTime.canPersistDaily) {
      final dailyProgress = AzkarCacheService.getDailyProgress(
        card.duaTime,
        supplications.length,
      );
      if (dailyProgress.completedZekr > 0) {
        progressText = '${dailyProgress.completedZekr}/${dailyProgress.totalZekr} مكتمل';
      }
    }

    return Expanded(
      child: GradientCard(
        palette: card.palette,
        title: card.title,
        subtitle: progressText,
        icon: card.icon,
        iconPath: card.iconPath,
        onTap: () async {
          final readInSession = await Navigator.push<int>(
            context,
            MaterialPageRoute(
              builder: (context) => AzkarPage(
                allSupplications: supplications,
                title: card.title,
                duaTime: card.duaTime,
              ),
            ),
          );

          if (!mounted) return;
          setState(() {}); // Refresh cards with today's updated progress

          if (readInSession != null && readInSession > 0) {
            final message = card.duaTime.canPersistDaily
                ? 'أحسنت! قرأت ${readInSession.toArabic()} ذكر وتم حفظ تقدمك'
                : 'أحسنت! قرأت ${readInSession.toArabic()} ذكر وتمت إضافتها لمجموعك';
            AppSnackBar.show(
              context: this.context,
              message: message,
              icon: Icons.bookmark_added_rounded,
              duration: const Duration(seconds: 3),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        spacing: 16,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [_buildCard(context, azkarCards[0]), _buildCard(context, azkarCards[1])],
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [_buildCard(context, azkarCards[2]), _buildCard(context, azkarCards[3])],
            ),
          ),
        ],
      ),
    );
  }
}
