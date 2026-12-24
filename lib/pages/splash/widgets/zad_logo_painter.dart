import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/utils/app_colors.dart';

/// Paints the vectorized **زاد** calligraphy mark in the exact `288 × 288` coordinate space
/// shared with Android's native `drawable/splash_icon.xml`, enabling a flicker-free visual
/// handoff from the OS splash screen with an animated specular light sheen and dot halo.
class ZadLogoPainter extends CustomPainter {
  /// Normalized position of the diagonal light sweep across the calligraphy (`-0.4` to `1.4`).
  final double shimmerProgress;

  /// Normalized ambient halo intensity around the dot above **ز** (`0.0` to `1.0`).
  final double dotGlow;

  const ZadLogoPainter({
    this.shimmerProgress = -1.0,
    this.dotGlow = 0.0,
  });

  static const double _viewportSize = 288.0;
  static const Offset _dotCenter = Offset(196.035, 108.78);
  static const double _dotRadius = 10.19;

  // Cached static paths avoid reallocating Bezier geometry on every animation frame.
  static final Path _dalOuter = Path()
    ..moveTo(85.23, 155.74)
    ..cubicTo(85.97, 158.35, 86.48, 161.35, 88.22, 163.55)
    ..cubicTo(94.27, 171.23, 109.92, 168.85, 117.94, 166.14)
    ..cubicTo(123.64, 164.20, 131.59, 160.14, 132.29, 153.31)
    ..cubicTo(133.33, 143.33, 119.49, 139.16, 111.86, 140.92)
    ..cubicTo(105.27, 142.44, 102.39, 146.99, 99.46, 152.47)
    ..cubicTo(97.89, 150.63, 96.32, 149.03, 95.42, 146.73)
    ..cubicTo(91.76, 137.26, 100.31, 128.91, 108.62, 126.16)
    ..cubicTo(126.93, 120.10, 148.65, 134.54, 146.17, 154.58)
    ..cubicTo(143.68, 174.72, 117.91, 184.97, 100.01, 184.40)
    ..cubicTo(81.22, 183.78, 75.23, 171.29, 85.23, 155.74)
    ..close();

  static final Path _dalInnerPlane = Path()
    ..moveTo(87.02, 122.17)
    ..cubicTo(103.42, 122.17, 117.08, 124.90, 128.01, 131.74)
    ..cubicTo(137.58, 138.57, 142.36, 146.77, 142.36, 157.01)
    ..cubicTo(142.36, 165.90, 136.89, 174.09, 125.96, 180.24)
    ..lineTo(78.82, 186.39)
    ..lineTo(77.46, 133.10)
    ..close();

  static final Path _dalCrease = Path()
    ..moveTo(122.55, 131.74)
    ..cubicTo(133.48, 136.52, 142.36, 144.03, 142.36, 156.33)
    ..cubicTo(142.36, 165.90, 136.21, 174.09, 123.23, 180.24)
    ..lineTo(116.40, 175.46)
    ..cubicTo(128.70, 170.00, 135.53, 163.16, 135.53, 154.97)
    ..cubicTo(135.53, 145.40, 129.38, 139.25, 119.13, 135.84)
    ..close();

  static final Path _dalCurl = Path()
    ..moveTo(91.12, 135.84)
    ..cubicTo(95.90, 133.10, 103.42, 131.74, 108.88, 135.84)
    ..lineTo(102.05, 154.97)
    ..lineTo(89.75, 150.87)
    ..close();

  static final Path _alifOuter = Path()
    ..moveTo(179.47, 76.59)
    ..cubicTo(176.42, 79.77, 173.21, 82.87, 171.13, 86.81)
    ..cubicTo(163.02, 102.11, 171.84, 122.61, 173.40, 138.67)
    ..cubicTo(175.17, 156.97, 171.23, 175.10, 156.89, 187.68)
    ..cubicTo(151.75, 192.19, 145.93, 195.70, 139.59, 198.23)
    ..cubicTo(131.65, 201.39, 123.33, 202.67, 114.82, 202.65)
    ..cubicTo(103.98, 202.60, 94.39, 199.59, 84.79, 194.72)
    ..cubicTo(92.67, 194.50, 100.84, 195.66, 108.82, 194.81)
    ..cubicTo(128.66, 192.71, 151.77, 181.02, 157.18, 160.37)
    ..cubicTo(164.09, 133.94, 138.08, 99.78, 167.68, 80.93)
    ..cubicTo(171.40, 78.56, 175.16, 77.24, 179.47, 76.59)
    ..close();

  static final Path _alifHighlight = Path()
    ..moveTo(179.59, 76.40)
    ..cubicTo(173.10, 79.81, 165.59, 86.65, 162.17, 96.21)
    ..cubicTo(158.76, 106.46, 161.49, 119.44, 164.22, 133.79)
    ..cubicTo(166.96, 147.45, 166.96, 159.75, 162.17, 170.68)
    ..cubicTo(157.39, 180.93, 148.51, 189.13, 133.48, 196.64)
    ..lineTo(158.07, 191.86)
    ..cubicTo(173.10, 178.19, 177.20, 157.70, 175.15, 137.20)
    ..cubicTo(173.10, 119.44, 165.59, 101.68, 172.42, 86.65)
    ..cubicTo(174.47, 81.86, 177.20, 78.45, 179.59, 76.40)
    ..close();

  static final Path _zaaOuter = Path()
    ..moveTo(201.75, 127.37)
    ..cubicTo(206.62, 141.47, 209.72, 156.44, 205.33, 171.09)
    ..cubicTo(197.27, 197.98, 171.40, 213.04, 144.22, 211.44)
    ..cubicTo(138.12, 211.08, 132.93, 210.51, 127.74, 209.04)
    ..cubicTo(149.74, 204.57, 178.35, 194.33, 188.89, 172.89)
    ..cubicTo(192.17, 166.22, 193.30, 158.54, 192.56, 151.17)
    ..cubicTo(191.31, 138.96, 187.19, 133.23, 201.75, 127.37)
    ..close();

  static final Path _zaaRight = Path()
    ..moveTo(201.80, 127.30)
    ..cubicTo(199.07, 131.74, 197.70, 137.20, 198.38, 145.40)
    ..cubicTo(199.75, 154.97, 199.75, 163.16, 197.02, 172.73)
    ..cubicTo(192.92, 183.66, 184.04, 194.59, 171.74, 201.42)
    ..cubicTo(162.17, 206.89, 149.88, 210.30, 130.75, 211.33)
    ..lineTo(173.10, 213.72)
    ..cubicTo(196.33, 205.52, 210.00, 185.03, 210.68, 160.43)
    ..cubicTo(210.68, 145.40, 207.26, 134.47, 201.80, 127.30)
    ..close();

  static final Path _combinedLogo = Path()
    ..addPath(_dalOuter, Offset.zero)
    ..addPath(_alifOuter, Offset.zero)
    ..addPath(_zaaOuter, Offset.zero)
    ..addOval(Rect.fromCircle(center: _dotCenter, radius: _dotRadius));

  // Cached static paints for zero-allocation steady-state rendering.
  static final Paint _dalOuterPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(145.09, 142.67),
      const Offset(96.59, 154.97),
      const [
        Color(0xFF80EC4F),
        Color(0xFF74E752),
        Color(0xFF52D657),
        Color(0xFF1EC062),
      ],
      const [0.0, 0.28, 0.62, 1.0],
    );

  static final Paint _dalInnerPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(115.72, 123.54),
      const Offset(100.69, 183.66),
      const [
        Color(0xFF57D956),
        Color(0xFF47D358),
        Color(0xFF34CB5D),
        Color(0xFF1CC063),
        Color(0xFF17BE64),
      ],
      const [0.0, 0.20, 0.52, 0.80, 1.0],
    );

  static final Paint _dalCreasePaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(141.68, 156.33),
      const Offset(125.28, 148.13),
      const [Color(0xE618AF56), Color(0xA622BC5B), Color(0x0035CB5C)],
      const [0.0, 0.45, 1.0],
    );

  static final Paint _dalCurlPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(93.85, 141.30),
      const Offset(108.88, 133.10),
      const [Color(0xB323BA59), Color(0x0048D459)],
      const [0.0, 1.0],
    );

  static final Paint _alifMainPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(169.01, 78.45),
      const Offset(97.95, 200.06),
      const [
        Color(0xFF8BF04B),
        Color(0xFF62E050),
        Color(0xFF33CB5A),
        Color(0xFF24C260),
        Color(0xFF17B866),
      ],
      const [0.0, 0.28, 0.54, 0.78, 1.0],
    );

  static final Paint _alifHighlightPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(174.47, 79.81),
      const Offset(147.14, 191.86),
      const [
        Color(0xFFB8FB58),
        Color(0xFFA5FB4A),
        Color(0xFF7CEB4E),
        Color(0xFF4AD158),
        Color(0x0024C260),
      ],
      const [0.0, 0.28, 0.56, 0.80, 1.0],
    );

  static final Paint _zaaLeftPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(198.38, 129.00),
      const Offset(136.89, 210.99),
      const [
        Color(0xFF90BA42),
        Color(0xFF8DBE42),
        Color(0xFF74A242),
        Color(0xFF58703A),
      ],
      const [0.0, 0.50, 0.78, 1.0],
    );

  static final Paint _zaaRightPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(202.48, 129.00),
      const Offset(140.31, 211.67),
      const [
        Color(0xFF7B8A44),
        Color(0xFF748442),
        Color(0xFF64753E),
        Color(0xFF586E3B),
      ],
      const [0.0, 0.48, 0.78, 1.0],
    );

  static final Paint _dotPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(203.51, 100.99),
      const Offset(188.48, 116.71),
      const [Color(0xFFD4FF6E), Color(0xFFA8FF6E), Color(0xFF2DF588)],
      const [0.0, 0.42, 1.0],
    );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _viewportSize, size.height / _viewportSize);

    // Optional radiant halo behind the glowing dot above Zaa.
    if (dotGlow > 0.001) {
      final double glowRadius = _dotRadius * (1.8 + 1.4 * dotGlow);
      final Paint glowPaint = Paint()
        ..shader = ui.Gradient.radial(
          _dotCenter,
          glowRadius,
          [
            Color.fromRGBO(184, 255, 110, 0.42 * dotGlow),
            Color.fromRGBO(45, 245, 136, 0.16 * dotGlow),
            const Color(0x002DF588),
          ],
          const [0.0, 0.45, 1.0],
        );
      canvas.drawCircle(_dotCenter, glowRadius, glowPaint);
    }

    // 1. Dal (left)
    canvas.save();
    canvas.clipPath(_dalOuter);
    canvas.drawPath(_dalOuter, _dalOuterPaint);
    canvas.drawPath(_dalInnerPlane, _dalInnerPaint);
    canvas.drawPath(_dalCrease, _dalCreasePaint);
    canvas.drawPath(_dalCurl, _dalCurlPaint);
    canvas.restore();

    // 2. Alif (center)
    canvas.save();
    canvas.clipPath(_alifOuter);
    canvas.drawPath(_alifOuter, _alifMainPaint);
    canvas.drawPath(_alifHighlight, _alifHighlightPaint);
    canvas.restore();

    // 3. Zaa (right)
    canvas.save();
    canvas.clipPath(_zaaOuter);
    canvas.drawPath(_zaaOuter, _zaaLeftPaint);
    canvas.drawPath(_zaaRight, _zaaRightPaint);
    canvas.restore();

    // 4. Dot (top-right)
    canvas.drawCircle(_dotCenter, _dotRadius, _dotPaint);

    // 5. Diagonal luminous light sheen clipped cleanly inside the calligraphy letters.
    if (shimmerProgress > -0.35 && shimmerProgress < 1.35) {
      canvas.save();
      canvas.clipPath(_combinedLogo);
      final double center = 65.0 + shimmerProgress * 165.0;
      const double halfBand = 34.0;
      final Paint shimmerPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(center - halfBand, center - halfBand),
          Offset(center + halfBand, center + halfBand),
          const [
            Color(0x00FFFFFF),
            Color(0x66EEFFDF),
            Color(0x00FFFFFF),
          ],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRect(const Rect.fromLTWH(65, 65, 160, 160), shimmerPaint);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ZadLogoPainter oldDelegate) {
    return oldDelegate.shimmerProgress != shimmerProgress || oldDelegate.dotGlow != dotGlow;
  }
}

/// Paints a delicate rotating 8-point Islamic geometric star (Rub el Hizb) and fine orbital ring
/// at subtle opacity behind the splash logo.
class IslamicHaloPainter extends CustomPainter {
  final double opacity;
  final double rotation;

  const IslamicHaloPainter({
    required this.opacity,
    required this.rotation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.001) return;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.shortestSide * 0.44;

    // Soft ambient emerald radial aura behind the mark.
    final Paint auraPaint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        size.shortestSide * 0.5,
        [
          AppColors.primary.withValues(alpha: 0.16 * opacity),
          AppColors.primary.withValues(alpha: 0.05 * opacity),
          AppColors.primary.withValues(alpha: 0.0),
        ],
        const [0.0, 0.52, 1.0],
      );
    canvas.drawCircle(center, size.shortestSide * 0.5, auraPaint);

    // Fine outer orbital ring.
    final Paint ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.primary.withValues(alpha: 0.13 * opacity);
    canvas.drawCircle(center, radius, ringPaint);

    // Subtle 8-point Rub el Hizb star formed by two rotated rounded squares.
    final Paint starPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFFA8FF6E).withValues(alpha: 0.10 * opacity);

    final double side = radius * 1.38;
    final RRect square = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: side, height: side),
      const Radius.circular(14),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.drawRRect(square, starPaint);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(square, starPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant IslamicHaloPainter oldDelegate) {
    return oldDelegate.opacity != opacity || oldDelegate.rotation != rotation;
  }
}
