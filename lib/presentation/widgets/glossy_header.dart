import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'glossy_button.dart';

/// Unified Glossy Scaffold background with subtle light/dark gradient and
/// decorative bottom-corner Navy + Emerald waves matching the app design.
class GlossyScaffold extends StatelessWidget {
  const GlossyScaffold({
    super.key,
    this.header,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.drawer,
    this.scaffoldKey,
    this.showBottomWave = true,
  });

  final Widget? header;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? drawer;
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final bool showBottomWave;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Scaffold(
      key: scaffoldKey,
      drawer: drawer,
      extendBody: true,
      backgroundColor: isDark
          ? AppColors.darkScaffold
          : AppColors.scaffoldBackground,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      bottomNavigationBar: bottomNavigationBar,
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? AppGradients.darkBackground
              : AppGradients.lightBackground,
        ),
        child: Stack(
          children: [
            if (showBottomWave)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 110,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BottomCornerWavePainter(isDark: isDark),
                  ),
                ),
              ),
            Column(
              children: [
                if (header != null) header!,
                Expanded(child: body),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Curved glossy Navy-Emerald header for all inner pages (Customer Profile,
/// New Sale, Reports, Settings, etc.).
class GlossyPageHeader extends StatelessWidget {
  const GlossyPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = true,
    this.onBack,
    this.leading,
    this.actions,
    this.bottomWidget,
  });

  final String title;
  final String? subtitle;
  final bool showBackButton;
  final VoidCallback? onBack;
  final Widget? leading;
  final List<Widget>? actions;
  final Widget? bottomWidget;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _TopWaveHeaderPainter())),
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (leading != null)
                    leading!
                  else if (showBackButton)
                    GlossyCircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    )
                  else
                    const SizedBox(width: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (actions != null && actions!.isNotEmpty)
                    Row(mainAxisSize: MainAxisSize.min, children: actions!)
                  else
                    const SizedBox(width: 40),
                ],
              ),
              if (bottomWidget != null) ...[
                const SizedBox(height: 12),
                bottomWidget!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Curved glossy Navy-Emerald header specifically for Main Dashboard / Tab roots
/// featuring glowing emerald-ring avatar, greeting, shop badge, bell & shop icon.
class GlossyDashboardHeader extends StatelessWidget {
  const GlossyDashboardHeader({
    super.key,
    required this.initials,
    required this.greeting,
    required this.shopName,
    this.alertCount = 0,
    this.onAvatarTap,
    this.onBellTap,
    this.onShopTap,
  });

  final String initials;
  final String greeting;
  final String shopName;
  final int alertCount;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onBellTap;
  final VoidCallback? onShopTap;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _TopWaveHeaderPainter())),
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 18),
          child: Row(
            children: [
              GestureDetector(
                onTap: onAvatarTap,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.deepNavy,
                    border: Border.all(
                      color: AppColors.emeraldBright,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.45),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      greeting,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            shopName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.emeraldBright,
                          size: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  GlossyCircleIconButton(
                    icon: Icons.notifications_none_rounded,
                    onTap: onBellTap,
                  ),
                  if (alertCount > 0)
                    Positioned(
                      right: 2,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldBright,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.deepNavy,
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          '$alertCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onShopTap,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.primaryNavyLight,
                        AppColors.emeraldDark.withValues(alpha: 0.75),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.emeraldBright.withValues(alpha: 0.75),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.30),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopWaveHeaderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Rect fullRect = Offset.zero & size;

    // Base Deep Navy-to-Emerald wave shape
    final Path wavePath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 14)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height + 6,
        size.width * 0.42,
        size.height - 10,
      )
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height - 22,
        0,
        size.height - 4,
      )
      ..close();

    final Paint basePaint = Paint()
      ..shader = AppGradients.headerWave.createShader(fullRect);
    canvas.drawPath(wavePath, basePaint);

    // Subtle glossy emerald highlight ribbon at top-left & bottom-right
    final Path glowArc = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.42, 0)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.55,
        0,
        size.height * 0.65,
      )
      ..close();

    final Paint glowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.emeraldBright.withValues(alpha: 0.28),
          AppColors.emerald.withValues(alpha: 0.02),
        ],
      ).createShader(fullRect);
    canvas.drawPath(glowArc, glowPaint);

    // Thin glowing emerald edge stroke on bottom wave
    final Path edgePath = Path()
      ..moveTo(0, size.height - 4)
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height - 22,
        size.width * 0.42,
        size.height - 10,
      )
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height + 6,
        size.width,
        size.height - 14,
      );

    final Paint edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = AppColors.emeraldBright.withValues(alpha: 0.45);
    canvas.drawPath(edgePath, edgePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BottomCornerWavePainter extends CustomPainter {
  _BottomCornerWavePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final double alpha = isDark ? 0.35 : 0.18;

    final Path leftWave = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.32)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.68,
        size.width * 0.48,
        size.height,
      )
      ..close();

    canvas.drawPath(
      leftWave,
      Paint()
        ..shader = LinearGradient(
          colors: [
            AppColors.emerald.withValues(alpha: alpha),
            AppColors.primaryNavy.withValues(alpha: alpha * 0.6),
          ],
        ).createShader(Offset.zero & size),
    );

    final Path rightWave = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width, size.height * 0.22)
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.64,
        size.width * 0.45,
        size.height,
      )
      ..close();

    canvas.drawPath(
      rightWave,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            AppColors.deepNavy.withValues(alpha: alpha * 1.4),
            AppColors.emerald.withValues(alpha: alpha),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _BottomCornerWavePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
