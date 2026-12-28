import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Floating rounded glossy white/dark card with soft elevation shadow and
/// optional bottom colored glow accent (like Receivables / Payables / Stock KPI cards).
class GlossyCard extends StatelessWidget {
  const GlossyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.color,
    this.borderColor,
    this.bottomAccentColor,
    this.borderRadius = AppSpacing.radiusLg,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;
  final Color? bottomAccentColor;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color effectiveBg = color ?? AppColors.cardBg(context);
    final Color effectiveBorder = borderColor ?? AppColors.borderCol(context);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: effectiveBorder, width: 1),
        boxShadow: [
          ...AppShadows.cardShadow(context),
          if (bottomAccentColor != null)
            BoxShadow(
              color: bottomAccentColor!.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(padding: padding, child: child),
                if (bottomAccentColor != null)
                  Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          bottomAccentColor!.withValues(alpha: 0.45),
                          bottomAccentColor!,
                          bottomAccentColor!.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Deep Navy + Emerald glowing hero card (used for Today's Sales, Cash in Hand,
/// Net Profit P&L, AI Assistant banner, Shop Banner, etc.).
class GlossyHeroCard extends StatelessWidget {
  const GlossyHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.gradient,
    this.borderRadius = AppSpacing.radiusXl,
    this.onTap,
    this.showEmeraldGlow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool showEmeraldGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient ?? AppGradients.heroCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: AppColors.emeraldBright.withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepNavy.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          if (showEmeraldGlow)
            BoxShadow(
              color: AppColors.emerald.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Section header with vertical emerald indicator pill & optional "See All >".
class GlossySectionHeader extends StatelessWidget {
  const GlossySectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
    this.leadingIcon,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (leadingIcon != null) ...[
          Icon(leadingIcon, size: 18, color: AppColors.textMain(context)),
          const SizedBox(width: 6),
        ] else ...[
          Container(
            width: 4.5,
            height: 18,
            decoration: BoxDecoration(
              gradient: AppGradients.emeraldButton,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (actionLabel != null && onActionTap != null)
          GestureDetector(
            onTap: onActionTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.emerald,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
