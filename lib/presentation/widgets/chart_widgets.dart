import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

class BarPointData {
  final String label;
  final double value;
  final double? secondaryValue;

  const BarPointData({
    required this.label,
    required this.value,
    this.secondaryValue,
  });
}

class AppBarChart extends StatelessWidget {
  const AppBarChart({
    super.key,
    required this.points,
    this.height = 180,
    this.primaryColor = AppColors.emerald,
    this.secondaryColor = AppColors.alertRed,
    this.showSecondary = false,
    this.currencySymbol = 'Rs',
  });

  final List<BarPointData> points;
  final double height;
  final Color primaryColor;
  final Color secondaryColor;
  final bool showSecondary;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('No chart data')),
      );
    }

    double maxY = 0;
    for (final p in points) {
      if (p.value > maxY) maxY = p.value;
      if (showSecondary && (p.secondaryValue ?? 0) > maxY) {
        maxY = p.secondaryValue!;
      }
    }
    if (maxY <= 0) maxY = 1000;
    final double paddedMaxY = maxY * 1.2;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: paddedMaxY,
          minY: 0,
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryNavy,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final label = points[group.x].label;
                return BarTooltipItem(
                  '$label\n${AppFormatters.formatCurrency(rod.toY, symbol: currencySymbol)}',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: paddedMaxY / 3,
            getDrawingHorizontalLine: (_) => const FlLine(
              color: AppColors.divider,
              strokeWidth: 0.8,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 42,
                interval: paddedMaxY / 2,
                getTitlesWidget: (value, meta) {
                  if (value == 0) {
                    return const Text(
                      '0',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    );
                  }
                  final label = value >= 1000
                      ? '${(value / 1000).toStringAsFixed(0)}k'
                      : value.toStringAsFixed(0);
                  return Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 6,
                    child: Text(
                      points[idx].label,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(points.length, (i) {
            final p = points[i];
            final isLast = i == points.length - 1;
            return BarChartGroupData(
              x: i,
              barsSpace: 4,
              barRods: [
                BarChartRodData(
                  toY: p.value,
                  color: isLast
                      ? primaryColor
                      : primaryColor.withValues(alpha: 0.72),
                  width: showSecondary ? 8 : 14,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(5),
                  ),
                ),
                if (showSecondary)
                  BarChartRodData(
                    toY: p.secondaryValue ?? 0,
                    color: secondaryColor.withValues(alpha: 0.8),
                    width: 8,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class LinePointData {
  final String label;
  final double value;

  const LinePointData({required this.label, required this.value});
}

class AppLineChart extends StatelessWidget {
  const AppLineChart({
    super.key,
    required this.points,
    this.height = 175,
    this.lineColor = AppColors.emerald,
    this.currencySymbol = 'Rs',
  });

  final List<LinePointData> points;
  final double height;
  final Color lineColor;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('No trend data')),
      );
    }

    double minY = 0;
    double maxY = 0;
    for (final p in points) {
      if (p.value < minY) minY = p.value;
      if (p.value > maxY) maxY = p.value;
    }
    if (maxY <= minY) maxY = minY + 1000;
    final double range = maxY - minY;
    final double paddedMin = minY < 0 ? minY - range * 0.15 : 0;
    final double paddedMax = maxY + range * 0.2;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: paddedMin,
          maxY: paddedMax,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: (paddedMax - paddedMin) / 3,
            getDrawingHorizontalLine: (_) => const FlLine(
              color: AppColors.divider,
              strokeWidth: 0.8,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.primaryNavy,
              getTooltipItems: (spots) {
                return spots.map((s) {
                  final idx = s.x.toInt();
                  final label = idx >= 0 && idx < points.length
                      ? points[idx].label
                      : '';
                  return LineTooltipItem(
                    '$label: ${AppFormatters.formatCurrency(s.y, symbol: currencySymbol)}',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 42,
                interval: (paddedMax - paddedMin) / 2,
                getTitlesWidget: (value, meta) {
                  final label = value.abs() >= 1000
                      ? '${(value / 1000).toStringAsFixed(0)}k'
                      : value.toStringAsFixed(0);
                  return Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 6,
                    child: Text(
                      points[idx].label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                points.length,
                (i) => FlSpot(i.toDouble(), points[i].value),
              ),
              isCurved: true,
              color: lineColor,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 3.5,
                      color: Colors.white,
                      strokeWidth: 2.2,
                      strokeColor: lineColor,
                    ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: lineColor.withValues(alpha: 0.14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DonutSliceData {
  final String label;
  final double value;
  final Color color;

  const DonutSliceData({
    required this.label,
    required this.value,
    required this.color,
  });
}

class AppDonutChart extends StatelessWidget {
  const AppDonutChart({
    super.key,
    required this.slices,
    this.size = 136,
    this.centerTitle,
    this.centerSubtitle,
    this.isDonut = true,
  });

  final List<DonutSliceData> slices;
  final double size;
  final String? centerTitle;
  final String? centerSubtitle;
  final bool isDonut;

  @override
  Widget build(BuildContext context) {
    final validSlices = slices.where((s) => s.value > 0).toList();
    if (validSlices.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.cardBackground,
            border: Border.all(color: AppColors.border),
          ),
          child: const Center(
            child: Text(
              'No Data',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: isDonut ? size * 0.30 : 0,
              sections: validSlices.map((s) {
                return PieChartSectionData(
                  value: s.value,
                  color: s.color,
                  radius: isDonut ? size * 0.18 : size * 0.44,
                  showTitle: false,
                );
              }).toList(),
            ),
          ),
          if (isDonut && (centerTitle != null || centerSubtitle != null))
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (centerTitle != null)
                  Text(
                    centerTitle!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryNavy,
                    ),
                  ),
                if (centerSubtitle != null)
                  Text(
                    centerSubtitle!,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
