import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/utils/app_fonts.dart';
import 'package:project_azkar/utils/app_images.dart';
import 'package:project_azkar/utils/url_helper.dart';

class DeveloperPortfolioPage extends StatefulWidget {
  const DeveloperPortfolioPage({super.key});

  @override
  State<DeveloperPortfolioPage> createState() => _DeveloperPortfolioPageState();
}

class _DeveloperPortfolioPageState extends State<DeveloperPortfolioPage> {
  static const String _email = 'ammar.ismail.dev@gmail.com';
  static const String _linkedInUrl = 'https://www.linkedin.com/in/ammar-ahmad-ismail-24bb24vv';
  static const String _githubUrl = 'https://github.com/3dpixels';
  static const String _repoUrl = 'https://github.com/3dpixels/zad-almuslim';
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ammarismail.zad_almuslim';

  static const List<(String, IconData)> _skills = [
    ('Flutter', Icons.flutter_dash_rounded),
    ('Dart', Icons.code_rounded),
    ('BLoC / Cubit', Icons.account_tree_outlined),
    ('Android', Icons.android_rounded),
    ('UI / UX Design', Icons.palette_outlined),
    ('Offline-First', Icons.cloud_off_rounded),
    ('Local Notifications', Icons.notifications_active_outlined),
    ('Git & GitHub', Icons.hub_outlined),
  ];

  String? _appVersion;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _appVersion = 'v${info.version}');
      }
    } catch (_) {}
  }

  Future<void> _launchSafely(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  void _copyEmail(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: _email));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Row(
            spacing: 10,
            children: [
              Icon(Icons.check_circle_outline, color: AppColors.primary, size: 20),
              Text('تم نسخ البريد الإلكتروني', style: TextStyle(color: Colors.white)),
            ],
          ),
          backgroundColor: AppColors.darkSurface,
          behavior: SnackBarBehavior.floating,
          dismissDirection: .startToEnd,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.darkBorder),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkPageBG,
      appBar: AppBar(
        title: const Text('عن المطور', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                _buildHeroCard()
                    .animate()
                    .fadeIn(duration: 450.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                _buildAboutCard()
                    .animate(delay: 100.ms)
                    .fadeIn(duration: 450.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                _buildSkillsSection()
                    .animate(delay: 190.ms)
                    .fadeIn(duration: 450.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                _buildProjectSpotlight()
                    .animate(delay: 280.ms)
                    .fadeIn(duration: 450.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                _buildContactSection(context)
                    .animate(delay: 360.ms)
                    .fadeIn(duration: 450.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF132A1A), AppColors.darkSurface],
        ),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Glowing avatar ring with code badge
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.25)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 24,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(3.5),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.darkPageBG,
                      ),
                      padding: const EdgeInsets.all(3),
                      child: ClipOval(
                        child: Transform.scale(
                          scale: 1.3,
                          child: Image.asset(
                            AppImages.profile,
                            width: 118,
                            height: 118,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  )
                  .animate()
                  .scale(
                    begin: const Offset(0.88, 0.88),
                    end: const Offset(1, 1),
                    duration: 500.ms,
                    curve: Curves.easeOutBack,
                  )
                  .shimmer(
                    delay: 900.ms,
                    duration: 1400.ms,
                    color: AppColors.primary.withValues(alpha: 0.22),
                  ),
              Positioned(
                bottom: 4,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.darkPageBG,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.7), width: 1.5),
                  ),
                  child: const Icon(Icons.terminal_rounded, color: AppColors.primary, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Name in Amiri calligraphy
          const Text(
            'عمار أحمد إسماعيل',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
              fontFamily: AppFonts.amiri,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ammar Ismail',
            style: TextStyle(
              color: AppColors.hint,
              fontSize: 13,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),

          // Animated rotating developer titles pill
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.8),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      )
                      .animate(onPlay: (controller) => controller.repeat(reverse: true))
                      .fade(begin: 0.4, end: 1.0, duration: 900.ms),
                  DefaultTextStyle(
                    style: const TextStyle(
                      fontFamily: AppFonts.ibmPlex,
                      color: AppColors.primary,
                      fontSize: 12.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                    child: AnimatedTextKit(
                      repeatForever: true,
                      pause: const Duration(milliseconds: 1400),
                      animatedTexts: [
                        TypewriterAnimatedText(
                          'FLUTTER DEVELOPER',
                          speed: const Duration(milliseconds: 65),
                          cursor: '_',
                        ),
                        TypewriterAnimatedText(
                          'MOBILE APP ENGINEER',
                          speed: const Duration(milliseconds: 65),
                          cursor: '_',
                        ),
                        TypewriterAnimatedText(
                          'UI / UX ENTHUSIAST',
                          speed: const Duration(milliseconds: 65),
                          cursor: '_',
                        ),
                        TypewriterAnimatedText(
                          'DART & ANDROID DEV',
                          speed: const Duration(milliseconds: 65),
                          cursor: '_',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const _SectionHeader(icon: Icons.person_outline_rounded, title: 'نبذة عني'),
          const Text(
            'مطور تطبيقات موبايل باستخدام Flutter، شغوف ببناء تطبيقات عربية أنيقة وسريعة تعمل بكفاءة دون الحاجة للإنترنت، مع اهتمام خاص بتفاصيل التصميم وتجربة المستخدم.',
            style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.75),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: const Row(
              spacing: 10,
              children: [
                Icon(Icons.favorite_rounded, color: AppColors.primary, size: 18),
                Expanded(
                  child: Text(
                    'صُمّم تطبيق «زاد المسلم» بعناية ليكون رفيقاً يومياً نافعاً وصدقة جارية بإذن الله.',
                    style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillsSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          const _SectionHeader(icon: Icons.auto_awesome_rounded, title: 'المهارات والتقنيات'),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _skills.asMap().entries.map((entry) {
                final idx = entry.key;
                final (label, icon) = entry.value;
                return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.darkPageBG,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.darkBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          Icon(icon, size: 15, color: AppColors.primary),
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                    .animate(delay: Duration(milliseconds: 220 + idx * 45))
                    .fadeIn(duration: 300.ms)
                    .scale(
                      begin: const Offset(0.92, 0.92),
                      end: const Offset(1, 1),
                      duration: 300.ms,
                    );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectSpotlight() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF122719), AppColors.darkSurface],
        ),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              const Expanded(
                child: _SectionHeader(icon: Icons.apps_rounded, title: 'أبرز المشاريع'),
              ),
              if (_appVersion != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _appVersion!,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const Text(
            'زاد المسلم — Zad Al-Muslim',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const Text(
            'تطبيق إسلامي شامل يعمل دون إنترنت لحساب مواقيت الصلاة فلكياً، إشعارات الأذان والأذكار، تتبع التقدم اليومي، أدعية حسب الشعور، ودليل العبادات الخاصة.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.65),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.darkBorder),
                    backgroundColor: AppColors.darkPageBG.withValues(alpha: 0.6),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _launchSafely(() => UrlHelper.launchWebUrl(_repoUrl)),
                  icon: const Icon(Icons.code_rounded, size: 17, color: AppColors.primary),
                  label: const Text('GitHub', style: TextStyle(fontSize: 13)),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _launchSafely(() => UrlHelper.launchWebUrl(_playStoreUrl)),
                  icon: const Icon(Icons.shop_rounded, size: 17),
                  label: const Text(
                    'Google Play',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const _SectionHeader(icon: Icons.connect_without_contact_rounded, title: 'تواصل معي'),
          _ContactCard(
            icon: Icons.email_outlined,
            title: 'البريد الإلكتروني',
            subtitle: _email,
            onTap: () => _launchSafely(() => UrlHelper.launchEmail(emailAddress: _email)),
            trailing: IconButton(
              tooltip: 'نسخ البريد الإلكتروني',
              icon: const Icon(Icons.copy_rounded, color: AppColors.hint, size: 19),
              onPressed: () => _copyEmail(context),
            ),
          ),
          _ContactCard(
            icon: Icons.work_outline_rounded,
            title: 'LinkedIn',
            subtitle: 'ammar-ahmad-ismail',
            onTap: () => _launchSafely(() => UrlHelper.launchWebUrl(_linkedInUrl)),
          ),
          _ContactCard(
            icon: Icons.code_rounded,
            title: 'GitHub',
            subtitle: 'github.com/3dpixels',
            onTap: () => _launchSafely(() => UrlHelper.launchWebUrl(_githubUrl)),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 10,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primary, size: 18),
        ),
        Text(
          title,
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _ContactCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  const _ContactCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.darkPageBG,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            spacing: 12,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: AppColors.primary, size: 20),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: AppColors.hint, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              trailing ?? const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 15),
            ],
          ),
        ),
      ),
    );
  }
}
