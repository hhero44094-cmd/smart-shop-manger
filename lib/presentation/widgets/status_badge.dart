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
    final colors = _resolveColors(context, tone);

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

  ({Color background, Color foreground}) _resolveColors(
    BuildContext context,
    BadgeTone tone,
  ) {
    switch (tone) {
      case BadgeTone.success:
        return (
          background: context.softEmerald,
          foreground: context.emeraldText,
        );
      case BadgeTone.warning:
        return (background: context.softAmber, foreground: context.amberText);
      case BadgeTone.danger:
        return (
          background: context.softRed,
          foreground: context.isDarkMode
              ? const Color(0xFFF87171)
              : AppColors.alertRed,
        );
      case BadgeTone.info:
        return (background: context.softInfo, foreground: context.infoText);
      case BadgeTone.neutral:
        return (background: context.insetBg, foreground: context.secondaryText);
    }
  }
}
