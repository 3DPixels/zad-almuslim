import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../services/audio_service.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/enums.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/audio_visualizer_bars.dart';

/// Radio dialog for selecting an [AdhanReciter] with live audio preview for [notificationBehaviour].
class AdhanReciterDialog extends StatefulWidget {
  final AdhanReciter initialReciter;
  final NotificationBehaviour notificationBehaviour;

  const AdhanReciterDialog({
    super.key,
    required this.initialReciter,
    required this.notificationBehaviour,
  });

  /// Shows the reciter dialog and returns the confirmed [AdhanReciter], or `null` if cancelled.
  static Future<AdhanReciter?> show(
    BuildContext context, {
    required AdhanReciter initialReciter,
    required NotificationBehaviour notificationBehaviour,
  }) {
    return showDialog<AdhanReciter>(
      context: context,
      builder: (_) => AdhanReciterDialog(
        initialReciter: initialReciter,
        notificationBehaviour: notificationBehaviour,
      ),
    );
  }

  @override
  State<AdhanReciterDialog> createState() => _AdhanReciterDialogState();
}

class _AdhanReciterDialogState extends State<AdhanReciterDialog> with WidgetsBindingObserver {
  late final AudioService _audioService;
  StreamSubscription<void>? _completedSub;

  late AdhanReciter _selectedReciter;
  AdhanReciter? _previewingReciter;
  bool _hasStartedPreview = false;
  int _previewRequestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedReciter = widget.initialReciter;
    _audioService = context.read<AudioService>();

    _completedSub = _audioService.onCompletedStream.listen((_) {
      if (!mounted) return;
      if (_previewingReciter != null) {
        setState(() => _previewingReciter = null);
      }
    });
  }

  void _stopPreview() {
    _previewRequestId++;
    if (_hasStartedPreview) {
      _hasStartedPreview = false;
      unawaited(_audioService.stop());
    }
    if (_previewingReciter != null && mounted) {
      setState(() => _previewingReciter = null);
    }
  }

  void _startPreview(AdhanReciter reciter) {
    final resourceName = reciter.rawResourceFor(widget.notificationBehaviour);
    if (resourceName == null) {
      _stopPreview();
      return;
    }

    final requestId = ++_previewRequestId;
    _hasStartedPreview = true;
    setState(() => _previewingReciter = reciter);
    unawaited(
      _audioService.playRawResource(resourceName).then((started) {
        if (!started && mounted && requestId == _previewRequestId) {
          _hasStartedPreview = false;
          setState(() => _previewingReciter = null);
        }
      }),
    );
  }

  void _onOptionChanged(AdhanReciter? value) {
    // Re-tapping the selected radio toggles preview playback.
    if (value == null) {
      if (_previewingReciter == _selectedReciter) {
        _stopPreview();
      } else {
        _startPreview(_selectedReciter);
      }
      return;
    }

    setState(() => _selectedReciter = value);
    _startPreview(value);
  }

  void _onConfirm() {
    _stopPreview();
    Navigator.pop(context, _selectedReciter);
  }

  void _onCancel() {
    _stopPreview();
    Navigator.pop(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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
    // Never dispose the shared global AudioService; only stop playback started here.
    if (_hasStartedPreview) {
      _hasStartedPreview = false;
      unawaited(_audioService.stop());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      icon: Icons.volume_up_outlined,
      title: 'صوت المؤذن',
      contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      contentWidget: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: RadioGroup<AdhanReciter>(
            groupValue: _selectedReciter,
            onChanged: _onOptionChanged,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: AdhanReciter.values.map((reciter) {
                final isPreviewing = _previewingReciter == reciter;

                return RadioListTile<AdhanReciter>(
                  activeColor: AppColors.primary,
                  toggleable: true,
                  title: Text(
                    reciter.label,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  secondary: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: isPreviewing
                        ? const AudioVisualizerBars(key: ValueKey('playing'))
                        : const SizedBox.shrink(key: ValueKey('idle')),
                  ),
                  value: reciter,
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
          onPressed: _onConfirm,
          child: const Text('اختيار'),
        ),
      ],
    );
  }
}
