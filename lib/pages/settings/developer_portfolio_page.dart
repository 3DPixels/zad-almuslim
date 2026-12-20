import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/utils/app_fonts.dart';
import 'package:project_azkar/utils/app_images.dart';
import 'package:project_azkar/utils/store_config.dart';
import 'package:project_azkar/utils/url_helper.dart';
import 'package:project_azkar/widgets/app_snack_bar.dart';
import 'package:reel_text/reel_text.dart';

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

  static const String _sapStoreUrl =
      'https://www.sap.com/products/technology-platform/partners/the-expert-client-hub.html?countryCode=US';

  static const List<(String, IconData)> _skills = [
    ('Flutter & Dart', Icons.flutter_dash_rounded),
    ('Node.js & Express', Icons.dns_outlined),
    ('Firebase', Icons.local_fire_department_outlined),
    ('SQL & NoSQL', Icons.storage_rounded),
    ('SAP ERP', Icons.business_center_outlined),
    ('Docker & CI/CD', Icons.inventory_2_outlined),
    ('Google Maps API', Icons.map_outlined),
    ('Apple Pay & Mada', Icons.credit_card_rounded),
    ('Zebra & Honeywell', Icons.qr_code_scanner_rounded),
    ('Local AI (Ollama)', Icons.psychology_outlined),
    ('Git & GitHub', Icons.hub_outlined),
  ];

  static const List<
    ({
      String title,
      String? subtitle,
      String badge,
      String description,
      List<String> tags,
      String? actionLabel,
      String? actionUrl,
    })
  >
  _otherProjects = [
    (
      title: 'SAP Client Hub',
      subtitle: 'بوابة عملاء وأعمال متكاملة',
      badge: 'SAP Store',
      description:
          'بوابة إلكترونية للشركات مرتبطة بنظام SAP، تتيح للعملاء متابعة طلباتهم وتنزيل الفواتير الرسمية بصيغة PDF وتصدير التقارير إلى Excel مباشرة.',
      tags: ['بوابة أعمال', 'SAP', 'تقارير PDF & Excel', 'تطبيق ويب'],
      actionLabel: 'عرض على SAP Store',
      actionUrl: _sapStoreUrl,
    ),
    (
      title: 'SAP Inventory Manager',
      subtitle: 'إدارة المستودعات والجرد الذكي',
      badge: 'المستودعات',
      description:
          'تطبيق ذكي لإدارة المخازن على أجهزة المسح الصناعية (Zebra و Honeywell)، يدعم قراءة الباركود والتعرّف على النصوص والعمل دون إنترنت مع الترحيل المباشر إلى SAP.',
      tags: ['Zebra & Honeywell', 'ماسح باركود', 'عمل بدون إنترنت', 'SAP'],
      actionLabel: null,
      actionUrl: null,
    ),
    (
      title: 'Collection App',
      subtitle: 'تطبيق المبيعات والتحصيل الميداني',
      badge: 'بدون إنترنت',
      description:
          'تطبيق لمندوبي المبيعات يتيح إدارة الطلبات والتحصيل وإصدار الفواتير بالكامل دون اتصال بالإنترنت، مع مزامنة آمنة وتلقائية للبيانات فور عودة الشبكة.',
      tags: ['المبيعات والتحصيل', 'عمل بدون إنترنت', 'مزامنة تلقائية'],
      actionLabel: null,
      actionUrl: null,
    ),
    (
      title: 'CarPal',
      subtitle: 'منظومة حجز خدمات السيارات',
      badge: 'منظومة متكاملة',
      description:
          'منظومة متكاملة من 3 تطبيقات (العميل، الموظف، ولوحة الإدارة) تشمل الحجز الفوري، تتبع مقدم الخدمة مباشرة على الخريطة، والدفع الإلكتروني عبر Apple Pay و Mada.',
      tags: ['تتبع مباشر', 'Apple Pay & Mada', 'لوحة إدارة ويب'],
      actionLabel: null,
      actionUrl: null,
    ),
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
    AppSnackBar.show(
      context: context,
      message: 'تم نسخ البريد الإلكتروني',
      icon: Icons.check_circle_outline,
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
              children: AnimateList(
                interval: 200.ms,
                effects: [
                  FadeEffect(duration: 300.ms),
                  SlideEffect(
                    duration: 300.ms,
                    begin: const Offset(0, 0.06),
                    end: const Offset(0, 0),
                    curve: Curves.easeOutCubic,
                  ),
                ],
                children: [
                  _buildHeroCard(),
                  _buildAboutCard(),
                  _buildSkillsSection(),
                  _buildProjectSpotlight(),
                  _buildContactSection(context),
                ],
              ),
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
                    duration: 800.ms,
                    curve: Curves.easeOutBack,
                  )
                  .shimmer(delay: 1000.ms, duration: 2400.ms),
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
                  // child: const Icon(Icons.terminal_rounded, color: AppColors.primary, size: 16),
                  child: FlutterLogo(size: 16),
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
          const SizedBox(height: 8),
          const Text(
            'AMMAR  ISMAIL',
            style: TextStyle(color: AppColors.hint, fontSize: 13, letterSpacing: 4),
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
                  ReelText.sequence(
                    values: const [
                      'SOFTWARE ENGINEER',
                      'FLUTTER DEVELOPER',
                      'MOBILE-APP DEVELOPER',
                      'FULL-STACK DEVELOPER',
                    ],
                    interval: const Duration(seconds: 3),
                    style: const TextStyle(
                      fontFamily: AppFonts.ibmPlex,
                      color: AppColors.primary,
                      fontSize: 12.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                    options: const ReelTextOptions(
                      stagger: Duration(microseconds: 50),
                    ).withChromatic(),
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
            'مهندس برمجيات ومطور تطبيقات موبايل وويب، أساعد الشركات ورواد الأعمال على تحويل أفكارهم إلى تطبيقات احترافية سريعة وسهلة الاستخدام تعمل بكفاءة حتى دون إنترنت، مع خبرة عملية في ربط التطبيقات بأنظمة المؤسسات الكبرى مثل SAP وبوابات الدفع الإلكتروني.',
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
              if (StoreConfig.hasStoreLink)
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () =>
                        _launchSafely(() => UrlHelper.launchWebUrl(StoreConfig.storeUrl!)),
                    icon: Icon(
                      StoreConfig.isHuawei ? Icons.shopping_bag_rounded : Icons.shop_rounded,
                      size: 17,
                    ),
                    label: Text(
                      StoreConfig.storeLabel!,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Divider(color: AppColors.darkBorder, height: 1),
          ),
          ..._otherProjects.map(
            (project) => _ProjectItemCard(
              title: project.title,
              subtitle: project.subtitle,
              badge: project.badge,
              description: project.description,
              tags: project.tags,
              actionLabel: project.actionLabel,
              onActionTap: project.actionUrl != null
                  ? () => _launchSafely(() => UrlHelper.launchWebUrl(project.actionUrl!))
                  : null,
            ),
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
          const _SectionHeader(icon: Icons.forum_outlined, title: 'تواصل معي'),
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

class _ProjectItemCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String badge;
  final String description;
  final List<String> tags;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const _ProjectItemCard({
    required this.title,
    this.subtitle,
    required this.badge,
    required this.description,
    required this.tags,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.darkPageBG.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: AppColors.hint,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Text(
            description,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.6),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: tags
                .map(
                  (tag) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.darkSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.darkBorder),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        color: AppColors.hint,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          if (actionLabel != null && onActionTap != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
                  backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: onActionTap,
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: Text(
                  actionLabel!,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
