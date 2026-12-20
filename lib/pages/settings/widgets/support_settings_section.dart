import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../utils/app_colors.dart';
import '../../../utils/store_config.dart';
import '../../../utils/url_helper.dart';
import '../developer_portfolio_page.dart';
import 'changelog_sheet.dart';
import 'settings_dialogs.dart';
import 'settings_section_card.dart';

/// Secondary settings section for sharing/rating the app, privacy policy,
/// feedback, upcoming changelog, and developer information.
class SupportSettingsSection extends StatelessWidget {
  const SupportSettingsSection({super.key});

  static const String _privacyPolicyUrl =
      'https://3dpixels.github.io/zad-almuslim/privacy-policy.html';

  Future<void> _launchWebUrlSafely(String url) async {
    try {
      await UrlHelper.launchWebUrl(url);
    } catch (_) {}
  }

  Future<void> _launchStoreRating() async {
    final url = StoreConfig.storeUrl;
    if (url == null) return;
    await _launchWebUrlSafely(url);
  }

  Future<void> _shareApp() async {
    final url = StoreConfig.storeUrl;
    if (url == null) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: 'مشاركة تطبيق زاد المسلم',
          text:
              'تطبيق زاد المسلم - مواقيت الصلاة، الأذكار اليومية، أدعية حسب شعورك، ودليل العبادات:\n$url',
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SettingsSectionCard(
      children: [
        if (StoreConfig.hasStoreLink) ...[
          ListTile(
            title: const Text('شارك التطبيق', style: TextStyle(fontWeight: FontWeight.w600)),
            leading: const Icon(Icons.share_outlined, color: AppColors.hint),
            onTap: _shareApp,
          ),
          ListTile(
            title: const Text('قيم التطبيق', style: TextStyle(fontWeight: FontWeight.w600)),
            leading: const Icon(Icons.star_outline, color: AppColors.hint),
            onTap: _launchStoreRating,
          ),
        ],
        ListTile(
          title: const Text('سياسة الخصوصية', style: TextStyle(fontWeight: FontWeight.w600)),
          leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.hint),
          onTap: () => _launchWebUrlSafely(_privacyPolicyUrl),
        ),
        ListTile(
          title: const Text('اقتراحات وشكاوى', style: TextStyle(fontWeight: FontWeight.w600)),
          leading: const Icon(Icons.email_outlined, color: AppColors.hint),
          onTap: () => SettingsDialogs.showFeedbackEmail(context),
        ),
        ListTile(
          title: const Text('اضافات قادمة', style: TextStyle(fontWeight: FontWeight.w600)),
          leading: const Icon(Icons.rocket_launch_outlined, color: AppColors.hint),
          onTap: () => showChangelogSheet(context),
        ),
        ListTile(
          title: const Text('حول المطور', style: TextStyle(fontWeight: FontWeight.w600)),
          leading: const Icon(Icons.badge_outlined, color: AppColors.hint),
          trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const DeveloperPortfolioPage()),
            );
          },
        ),
      ],
    );
  }
}
