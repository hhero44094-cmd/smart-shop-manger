import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Dark navy + emerald professional backdrop shared by the login, create
/// PIN and lock screens: deep navy gradient (same navy family as the
/// app theme), soft emerald/navy glow shapes in the corners and a subtle
/// dot pattern.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  static const Color deepNavy = Color(0xFF04122B);
  static const Color navy = Color(0xFF071C3F);
  static const Color emerald = Color(0xFF16A36A); // AppColors.emerald
  static const Color emeraldBright = Color(0xFF2BC47F);
  static const Color purple = Color(0xFF2A4A73); // navy shade (was purple)

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A2450), deepNavy, Color(0xFF030B1E)],
          stops: [0.0, 0.45, 1.0],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _GlowPainter())),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Soft corner glows.
    void glow(Offset center, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    glow(
      Offset(-size.width * 0.15, -size.height * 0.05),
      size.width * 0.75,
      const Color(0xFF16A36A),
    );
    glow(
      Offset(size.width * 1.1, size.height * 0.32),
      size.width * 0.8,
      const Color(0xFF2A4A73),
    );
    glow(
      Offset(size.width * 1.05, size.height * 1.02),
      size.width * 0.85,
      const Color(0xFF16A36A),
    );
    glow(
      Offset(-size.width * 0.2, size.height * 0.95),
      size.width * 0.6,
      const Color(0xFF1E334E),
    );

    // Emerald wave ribbons, top-left and bottom-right.
    final wave = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF2BC47F), Color(0xFF16A36A)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    final topWave = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.62, 0)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.055,
        0,
        size.height * 0.16,
      )
      ..close();
    canvas.drawPath(
      topWave,
      wave..color = const Color(0xFF2BC47F).withValues(alpha: 0.75),
    );
    final bottomWave = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width * 0.35, size.height)
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.945,
        size.width,
        size.height * 0.83,
      )
      ..close();
    canvas.drawPath(
      bottomWave,
      wave..color = const Color(0xFF2BC47F).withValues(alpha: 0.65),
    );

    // Dot patterns (top-right, bottom-left).
    final dot = Paint()..color = const Color(0xFF8FB8A8).withValues(alpha: 0.5);
    void dots(double startX, double startY, int cols, int rows) {
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          canvas.drawCircle(Offset(startX + c * 16, startY + r * 16), 1.8, dot);
        }
      }
    }

    dots(size.width - 16 * 7, 18, 7, 6);
    dots(16, size.height - 16 * 7, 6, 6);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Glassmorphism card with an emerald-to-navy gradient border.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2BC47F),
            Color(0xFF16A36A),
            Color(0xFF2A4A73),
            Color(0xFF2BC47F),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16A36A).withValues(alpha: 0.35),
            blurRadius: 34,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: padding ?? const EdgeInsets.fromLTRB(20, 24, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF14243A).withValues(alpha: 0.72),
                  const Color(0xFF0D1827).withValues(alpha: 0.78),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The multicolour Google "G" on a white disc, drawn locally
/// (no external asset), matching the official mark's segments.
class GoogleGLogo extends StatelessWidget {
  const GoogleGLogo({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    final disc = size + 8;
    return Container(
      width: disc,
      height: disc,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GoogleGPainter()),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final inner = (Offset.zero & size).deflate(stroke / 2);
    double deg(double d) => d * math.pi / 180;
    // Canvas angles: 0 = east, increasing clockwise (y is down).
    // Segments follow the official G: red top, yellow left,
    // green bottom, blue right, with the gap at the middle right
    // where the blue bar sits.
    canvas.drawArc(
      inner,
      deg(215),
      deg(105),
      false,
      arc(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      inner,
      deg(140),
      deg(75),
      false,
      arc(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      inner,
      deg(55),
      deg(85),
      false,
      arc(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      inner,
      deg(-20),
      deg(75),
      false,
      arc(const Color(0xFF4285F4)),
    );
    // Blue horizontal bar of the G, from centre to the right edge.
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        size.height * 0.50 - stroke / 2,
        size.width * 0.50,
        stroke,
      ),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
