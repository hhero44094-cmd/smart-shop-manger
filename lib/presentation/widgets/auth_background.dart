import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Dark navy + emerald professional backdrop shared by the login, create
/// PIN and lock screens (matches FJ's approved login mockup): deep navy
/// gradient, soft emerald/purple glow shapes in the corners and a subtle
/// dot pattern.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  static const Color deepNavy = Color(0xFF04122B);
  static const Color navy = Color(0xFF071C3F);
  static const Color emerald = Color(0xFF00C853);
  static const Color emeraldBright = Color(0xFF00E676);
  static const Color purple = Color(0xFF6D28D9);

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
      const Color(0xFF00BFA5),
    );
    glow(
      Offset(size.width * 1.1, size.height * 0.32),
      size.width * 0.8,
      const Color(0xFF5E35B1),
    );
    glow(
      Offset(size.width * 1.05, size.height * 1.02),
      size.width * 0.85,
      const Color(0xFF00BFA5),
    );
    glow(
      Offset(-size.width * 0.2, size.height * 0.95),
      size.width * 0.6,
      const Color(0xFF4527A0),
    );

    // Emerald wave ribbons, top-left and bottom-right.
    final wave = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF00E5A0), Color(0xFF0091EA)],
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
      wave..color = const Color(0xFF00E5A0).withValues(alpha: 0.75),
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
      wave..color = const Color(0xFF00E5A0).withValues(alpha: 0.65),
    );

    // Dot patterns (top-right, bottom-left).
    final dot = Paint()..color = const Color(0xFF7C9BFF).withValues(alpha: 0.5);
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

/// Glowing emerald rounded-square storefront badge from the mockup.
class StorefrontBadge extends StatelessWidget {
  const StorefrontBadge({super.key, this.size = 92});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF00E676), Color(0xFF00B248)],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AuthBackground.emeraldBright.withValues(alpha: 0.55),
            blurRadius: 36,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(
        Icons.storefront_rounded,
        size: size * 0.58,
        color: Colors.white,
      ),
    );
  }
}

/// Glassmorphism card with a cyan-to-purple gradient border.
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
            Color(0xFF00E5FF),
            Color(0xFF3D5AFE),
            Color(0xFFAA00FF),
            Color(0xFF00E5FF),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3D5AFE).withValues(alpha: 0.35),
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
                  const Color(0xFF1B3A7A).withValues(alpha: 0.72),
                  const Color(0xFF12082E).withValues(alpha: 0.78),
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

/// The multicolour Google "G", drawn locally (no external asset).
class GoogleGLogo extends StatelessWidget {
  const GoogleGLogo({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.21;
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final inner = rect.deflate(stroke / 2);
    // Red (top), yellow (left), green (bottom), blue (right).
    canvas.drawArc(
      inner,
      -math.pi * 0.72,
      math.pi * 0.62,
      false,
      arc(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      inner,
      math.pi * 0.62,
      math.pi * 0.66,
      false,
      arc(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      inner,
      math.pi * 0.14,
      math.pi * 0.5,
      false,
      arc(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      inner,
      -math.pi * 0.34,
      math.pi * 0.5,
      false,
      arc(const Color(0xFF4285F4)),
    );
    // Blue horizontal bar of the G.
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.48,
        size.height * 0.42,
        size.width * 0.52,
        stroke * 0.92,
      ),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
