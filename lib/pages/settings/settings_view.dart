import 'package:material_ui/material_ui.dart';

import 'widgets/app_settings_section.dart';
import 'widgets/support_settings_section.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        AppSettingsSection(),
        SizedBox(height: 20),
        SupportSettingsSection(),
      ],
    );
  }
}
