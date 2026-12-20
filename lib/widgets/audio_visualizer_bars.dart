import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Compact 3-bar animated equalizer indicator that randomly bounces while visible.
///
/// Purely decorative (does not analyze audio waveforms) and automatically cleans up
/// its timer when unmounted.
class AudioVisualizerBars extends StatefulWidget {
  final Color color;
  final double height;
  final double barWidth;
  final double spacing;

  const AudioVisualizerBars({
    super.key,
    this.color = AppColors.primary,
    this.height = 18,
    this.barWidth = 3.5,
    this.spacing = 3,
  });

  @override
  State<AudioVisualizerBars> createState() => _AudioVisualizerBarsState();
}

class _AudioVisualizerBarsState extends State<AudioVisualizerBars> {
  static const int _barCount = 3;
  final Random _random = Random();
  late List<double> _barFractions;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _barFractions = [0.45, 0.9, 0.6];

    // Kick off first bounce immediately after mount so it feels alive right away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _randomizeBars();
    });

    _timer = Timer.periodic(const Duration(milliseconds: 170), (_) {
      if (mounted) _randomizeBars();
    });
  }

  void _randomizeBars() {
    setState(() {
      _barFractions = List<double>.generate(
        _barCount,
        (_) => 0.25 + _random.nextDouble() * 0.75,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: widget.spacing,
        children: List.generate(_barCount, (index) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeInOut,
            width: widget.barWidth,
            height: widget.height * _barFractions[index],
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.barWidth / 2),
            ),
          );
        }),
      ),
    );
  }
}
