import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models/dua_model.dart';
import '../utils/app_fonts.dart';
import 'app_snack_bar.dart';
import 'dua_details_sheet.dart';

/// Shared muted slate color used for secondary card icons and metadata text.
const Color duaCardIconsColor = Color(0xFF94A3B8);

/// Source button shared by `DuaCard` and `AzkarSingleCard` that opens [DuaDetailsSheet].
class DuaSourceButton extends StatelessWidget {
  /// Supplication whose source and benefit details are shown in the modal sheet.
  final DuaModel supplication;

  /// Accent color applied to the button foreground and sheet controls.
  final Color color;

  /// Background surface color used for the modal bottom sheet.
  final Color sheetBackgroundColor;

  /// Optional icon size override (defaults to the inherited `IconTheme` size).
  final double? iconSize;

  const DuaSourceButton({
    super.key,
    required this.supplication,
    required this.color,
    required this.sheetBackgroundColor,
    this.iconSize,
  });

  /// Opens the modal bottom sheet showing full source and benefit details.
  void _openDetailsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: sheetBackgroundColor,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DuaDetailsSheet(
        source: supplication.source,
        benefit: supplication.benefitSource ?? supplication.benefit,
        buttonsColor: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _openDetailsSheet(context),
      style: TextButton.styleFrom(
        foregroundColor: color,
        textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontFamily: AppFonts.notoSans,
          fontWeight: FontWeight.w600,
        ),
      ),
      label: Text(supplication.source),
      icon: Icon(Icons.menu_book, size: iconSize),
    );
  }
}

/// Reusable Copy and Share icon buttons shared by `DuaCard` and `AzkarSingleCard`.
class DuaCopyShareButtons extends StatelessWidget {
  /// Supplication whose text and optional benefit are copied or shared.
  final DuaModel supplication;

  /// Icon tint color (defaults to [duaCardIconsColor]).
  final Color iconColor;

  const DuaCopyShareButtons({
    super.key,
    required this.supplication,
    this.iconColor = duaCardIconsColor,
  });

  /// Copies the supplication text to the clipboard and confirms with a SnackBar.
  Future<void> _copyDua(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: supplication.dua));
    if (!context.mounted) return;
    AppSnackBar.show(
      context: context,
      message: 'تم نسخ الدعاء',
      icon: Icons.copy_rounded,
    );
  }

  /// Shares the supplication (plus benefit if available) prefixed with an RTL mark (`\u200F`).
  void _shareDua() {
    final originalText = supplication.benefit.isNotEmpty
        ? '${supplication.dua} - ${supplication.benefit}'
        : supplication.dua;
    // \u200F (Right-to-Left Mark) forces receiving apps to align Arabic text properly.
    SharePlus.instance.share(
      ShareParams(title: 'Dua share', text: '\u200F$originalText'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'نسخ',
          onPressed: () => _copyDua(context),
          icon: const Icon(Icons.copy_rounded),
          color: iconColor,
        ),
        IconButton(
          tooltip: 'مشاركة',
          onPressed: _shareDua,
          icon: const Icon(Icons.share),
          color: iconColor,
        ),
      ],
    );
  }
}
