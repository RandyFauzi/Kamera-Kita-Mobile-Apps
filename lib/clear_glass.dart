import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'capture_theme.dart';

/// Clean plain-white backdrop for Clear iOS glass surfaces.
class AmbientGlassBackdrop extends StatelessWidget {
  const AmbientGlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: const Color(0xFFF8FAFC), child: child);
  }
}

List<double> _saturationMatrix(double s) {
  const rw = 0.2126;
  const gw = 0.7152;
  const bw = 0.0722;
  final inv = 1.0 - s;
  return <double>[
    rw * inv + s, gw * inv, bw * inv, 0, 0,
    rw * inv, gw * inv + s, bw * inv, 0, 0,
    rw * inv, gw * inv, bw * inv + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

/// True "Clear iOS" Liquid Glass surface:
/// ultra-low opacity (0.04–0.10), crisp optical blur (3.5px) + 135% saturation,
/// 3D inner bevel highlights, and ambient depth shadow.
class ClearGlassSurface extends StatelessWidget {
  const ClearGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 3.5,
    this.tint,
    this.padding,
  });

  final Widget child;
  final double borderRadius;
  final double blur;
  final Color? tint;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final filter = ImageFilter.compose(
      outer: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      inner: ColorFilter.matrix(_saturationMatrix(1.35)),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.11),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: brandBlue.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: filter,
          child: CustomPaint(
            painter: _SpecularBevelPainter(borderRadius: borderRadius),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.12),
                    Colors.white.withValues(alpha: 0.03),
                    (tint ?? brandSky).withValues(alpha: 0.10),
                  ],
                  stops: const [0.0, 0.50, 1.0],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularBevelPainter extends CustomPainter {
  const _SpecularBevelPainter({required this.borderRadius});

  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Outer crisp glass rim (rgba(255,255,255,0.23) to 0.55 specular)
    final outerRRect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(borderRadius),
    );
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0.23),
          brandBlue.withValues(alpha: 0.14),
          Colors.white.withValues(alpha: 0.36),
        ],
        stops: const [0.0, 0.35, 0.70, 1.0],
      ).createShader(rect);
    canvas.drawRRect(outerRRect, outerPaint);

    // Inner 3D bevel highlight (inset 1px 1px 3px rgba(255,255,255,0.36),
    // inset -2px -2px 5px rgba(255,255,255,0.16))
    final innerRRect = RRect.fromRectAndRadius(
      rect.deflate(1.75),
      Radius.circular(math.max(0, borderRadius - 1.5)),
    );
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.38),
          Colors.white.withValues(alpha: 0.02),
          Colors.white.withValues(alpha: 0.18),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect);
    canvas.drawRRect(innerRRect, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _SpecularBevelPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius;
}
