import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum BadgeTone { success, warning, danger, info, neutral }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
    this.compact = false,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;
  final bool compact;

  factory StatusBadge.forPaymentStatus(String status) {
    switch (status.toUpperCase()) {
      case 'PAID':
      case 'ACTIVE':
        return StatusBadge(label: status, tone: BadgeTone.success);
      case 'PARTIAL':
        return StatusBadge(label: status, tone: BadgeTone.warning);
      case 'CREDIT':
      case 'UNPAID':
      case 'PAYABLE':
        return StatusBadge(label: status, tone: BadgeTone.danger);
      default:
        return StatusBadge(label: status, tone: BadgeTone.neutral);
    }
  }

  factory StatusBadge.forStock({
    required double currentStock,
    required double minStockAlert,
  }) {
    if (currentStock <= 0) {
      return const StatusBadge(
        label: 'Out of Stock',
        tone: BadgeTone.danger,
        icon: Icons.error_outline,
      );
    }
    if (currentStock <= minStockAlert) {
      return StatusBadge(
        label: 'Low Stock ${currentStock.toStringAsFixed(0)}',
        tone: BadgeTone.warning,
        icon: Icons.warning_amber_rounded,
      );
    }
    return StatusBadge(
      label: 'In Stock ${currentStock.toStringAsFixed(0)}',
      tone: BadgeTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(tone);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: colors.foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: colors.foreground,
            ),
          ),
        ],
      ),
    );
  }

  ({Color background, Color foreground}) _resolveColors(BadgeTone tone) {
    switch (tone) {
      case BadgeTone.success:
        return (
          background: AppColors.emeraldSoft,
          foreground: AppColors.emerald,
        );
      case BadgeTone.warning:
        return (
          background: AppColors.warningAmberSoft,
          foreground: AppColors.warningAmberDark,
        );
      case BadgeTone.danger:
        return (
          background: AppColors.alertRedSoft,
          foreground: AppColors.alertRed,
        );
      case BadgeTone.info:
        return (
          background: AppColors.infoBlueSoft,
          foreground: AppColors.infoBlue,
        );
      case BadgeTone.neutral:
        return (
          background: AppColors.cardBackground,
          foreground: AppColors.textSecondary,
        );
    }
  }
}
