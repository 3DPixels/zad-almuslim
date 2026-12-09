import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../home/cubits/prayer_times_cubit.dart';
import '../cubits/settings_cubit.dart';
import '../../../services/audio_service.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/enums.dart';
import '../../../widgets/audio_visualizer_bars.dart';

class PrayerSoundDialog extends StatefulWidget {
  const PrayerSoundDialog({super.key});

  /// Opens the prayer notification sound selector dialog with live sound preview.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(context: context, builder: (_) => const PrayerSoundDialog());
  }

  @override
  State<PrayerSoundDialog> createState() => _PrayerSoundDialogState();
}

class _PrayerSoundDialogState extends State<PrayerSoundDialog> with WidgetsBindingObserver {
  late final AudioService _audioService;
  StreamSubscription<void>? _completedSub;

  late PrayerNotificationSound _selectedSound;
  PrayerNotificationSound? _previewingSound;
  bool _hasStartedPreview = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedSound = context.read<SettingsCubit>().state.prayerNotificationSound;
    _audioService = context.read<AudioService>();

    _completedSub = _audioService.onCompletedStream.listen((_) {
      if (!mounted) return;
      if (_previewingSound != null) {
        setState(() => _previewingSound = null);
      }
    });
  }

  void _stopPreview() {
    if (_hasStartedPreview) {
      _hasStartedPreview = false;
      unawaited(_audioService.stop());
    }
    if (_previewingSound != null && mounted) {
      setState(() => _previewingSound = null);
    }
  }

  void _startPreview(PrayerNotificationSound sound) {
    final assetPath = sound.assetPath;
    if (assetPath == null) {
      _stopPreview();
      return;
    }

    _hasStartedPreview = true;
    setState(() => _previewingSound = sound);
    unawaited(
      _audioService.playAsset(assetPath).then((started) {
        // Hide the visualizer if loading failed while this option was still active.
        if (!started && mounted && _previewingSound == sound) {
          setState(() => _previewingSound = null);
        }
      }),
    );
  }

  void _onOptionChanged(PrayerNotificationSound? value) {
    // Re-tapping the currently selected radio toggles its preview playback.
    if (value == null) {
      if (_previewingSound == _selectedSound) {
        _stopPreview();
      } else {
        _startPreview(_selectedSound);
      }
      return;
    }

    setState(() => _selectedSound = value);
    _startPreview(value);
  }

  void _onApply() {
    _stopPreview();
    final location = context.read<PrayerTimesCubit>().state.location;
    context.read<SettingsCubit>().updatePrayerNotificationSound(_selectedSound, location: location);
    Navigator.pop(context);
  }

  void _onCancel() {
    _stopPreview();
    Navigator.pop(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop preview audio if user switches apps, goes to Home screen, or locks the device.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _stopPreview();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _completedSub?.cancel();
    // Stop only if this dialog started a preview; never dispose the shared global AudioService.
    if (_hasStartedPreview) {
      _hasStartedPreview = false;
      unawaited(_audioService.stop());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Row(
        spacing: 12,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.volume_up_outlined, color: AppColors.primary, size: 22),
          ),
          Expanded(
            child: Text(
              'صوت إشعارات الصلاة',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: RadioGroup<PrayerNotificationSound>(
            groupValue: _selectedSound,
            onChanged: _onOptionChanged,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: PrayerNotificationSound.values.map((option) {
                final isPreviewing = _previewingSound == option;

                return RadioListTile<PrayerNotificationSound>(
                  activeColor: AppColors.primary,
                  toggleable: true,
                  title: Text(
                    option.label,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  subtitle: Text(
                    option.subtitle,
                    style: const TextStyle(color: AppColors.hint, fontSize: 12),
                  ),
                  secondary: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: isPreviewing
                        ? const AudioVisualizerBars(key: ValueKey('playing'))
                        : const SizedBox.shrink(key: ValueKey('idle')),
                  ),
                  value: option,
                );
              }).toList(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _onCancel,
          child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
          ),
          onPressed: _onApply,
          child: const Text('تطبيق'),
        ),
      ],
    );
  }
}
