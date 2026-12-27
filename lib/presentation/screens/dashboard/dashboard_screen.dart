import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/chart_widgets.dart';
import '../../widgets/section_header.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _hideAmounts = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardProvider>().loadDashboard();
    });
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;
    final summary = dashboard.summary;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.emerald,
          onRefresh: () => dashboard.loadDashboard(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
            children: [
              // Greeting Header
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
                decoration: BoxDecoration(
                  gradient: AppGradients.navyGreen,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0A2138).withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Scaffold.of(context).openDrawer(),
                      child: CircleAvatar(
                        radius: 21,
                        backgroundColor: const Color(0xFF12365A),
                        child: Text(
                          AppFormatters.getInitials(settings.shopName),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  settings.shopName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: AppColors.emerald,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Bell Icon with Stock Alert Count
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              AppRoutes.stockManagement,
                            ).then((_) {
                              if (context.mounted) {
                                context
                                    .read<DashboardProvider>()
                                    .loadDashboard();
                              }
                            });
                          },
                        ),
                        if (summary != null && summary.totalStockAlerts > 0)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.alertRed,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${summary.totalStockAlerts}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.appSettings),
                      child: const AppLogo(size: 38),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // AI Assistant entry card
              InkWell(
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.aiAssistant),
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: AppGradients.emerald,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI Assistant',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Sab se zyada kya bika? Munafa kitna hua? '
                              'Yahan poochen',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.white24,
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (dashboard.isLoading && summary == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (summary != null) ...[
                // Hero Today's Sales Navy Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: AppGradients.heroNavy,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0A2138).withValues(alpha: 0.30),
                        blurRadius: 20,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            context.tr('todays_sales'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _hideAmounts = !_hideAmounts),
                            child: Icon(
                              _hideAmounts
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: Colors.white60,
                              size: 16,
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.profitLoss,
                            ),
                            child: const Text(
                              'P&L >',
                              style: TextStyle(
                                color: AppColors.emerald,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _hideAmounts
                            ? '$symbol ••••••'
                            : AppFormatters.formatCurrency(
                                summary.todaySales,
                                symbol: symbol,
                              ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusPill,
                          ),
                        ),
                        child: Text(
                          '${summary.salesChangePercent >= 0 ? '▲' : '▼'} ${summary.salesChangePercent.abs().toStringAsFixed(0)}% vs yesterday',
                          style: TextStyle(
                            color: summary.salesChangePercent >= 0
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFFFCA5A5),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(color: Colors.white.withValues(alpha: 0.14)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroSubStat(
                              label: context.tr('net_profit'),
                              value: _hideAmounts
                                  ? '••••'
                                  : AppFormatters.formatCurrency(
                                      summary.todayNetProfit,
                                      symbol: symbol,
                                    ),
                              valueColor: summary.todayNetProfit >= 0
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFFFCA5A5),
                            ),
                          ),
                          Expanded(
                            child: _HeroSubStat(
                              label: context.tr('cash_in_hand'),
                              value: _hideAmounts
                                  ? '••••'
                                  : AppFormatters.formatCurrency(
                                      summary.cashInHand,
                                      symbol: symbol,
                                    ),
                            ),
                          ),
                          Expanded(
                            child: _HeroSubStat(
                              label: context.tr('orders'),
                              value: '${summary.todayOrders}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Secondary Balance Metrics Row (Receivables, Payables, Inventory)
                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.customerList,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 20,
                              color: AppColors.emerald,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Receivables',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hideAmounts
                                  ? '••••'
                                  : AppFormatters.formatCurrency(
                                      summary.totalReceivables,
                                      symbol: symbol,
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.supplierList,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 20,
                              color: AppColors.alertRed,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Payables',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hideAmounts
                                  ? '••••'
                                  : AppFormatters.formatCurrency(
                                      summary.totalPayables,
                                      symbol: symbol,
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.alertRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () =>
                            Navigator.pushNamed(context, AppRoutes.stockReport),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.trending_up_rounded,
                              size: 20,
                              color: AppColors.primaryNavy,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Stock Value',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hideAmounts
                                  ? '••••'
                                  : AppFormatters.formatCompactCurrency(
                                      summary.inventoryValue,
                                      symbol: symbol,
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Low Stock Alert Banner
                if (summary.totalStockAlerts > 0) ...[
                  AppCard(
                    color: context.softRed,
                    borderColor: AppColors.alertRed.withValues(alpha: 0.28),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: () =>
                        Navigator.pushNamed(
                          context,
                          AppRoutes.stockManagement,
                        ).then((_) {
                          if (context.mounted) {
                            context.read<DashboardProvider>().loadDashboard();
                          }
                        }),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.alertRed.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.warning_rounded,
                            color: AppColors.alertRed,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('low_stock_alert'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.primaryText,
                                ),
                              ),
                              Text(
                                '${summary.totalStockAlerts} products need reorder (${summary.outOfStockCount} out of stock)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.charcoalText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'View >',
                          style: TextStyle(
                            color: AppColors.alertRed,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Quick Actions Row
                SectionHeader(
                  title: context.tr('quick_actions'),
                  actionLabel: 'Expenses',
                  onActionTap: () =>
                      Navigator.pushNamed(context, AppRoutes.expenseManagement),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _QuickActionChip(
                      icon: Icons.shopping_cart_checkout_rounded,
                      label: context.tr('new_sale'),
                      color: AppColors.emerald,
                      filled: true,
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.newSale).then((
                            _,
                          ) {
                            if (context.mounted) {
                              context.read<DashboardProvider>().loadDashboard();
                            }
                          }),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.local_shipping_outlined,
                      label: context.tr('new_purchase'),
                      color: context.infoText,
                      onTap: () =>
                          Navigator.pushNamed(
                            context,
                            AppRoutes.newPurchase,
                          ).then((_) {
                            if (context.mounted) {
                              context.read<DashboardProvider>().loadDashboard();
                            }
                          }),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.inventory_2_outlined,
                      label: context.tr('add_product'),
                      color: AppColors.emerald,
                      onTap: () =>
                          Navigator.pushNamed(
                            context,
                            AppRoutes.addProduct,
                          ).then((_) {
                            if (context.mounted) {
                              context.read<DashboardProvider>().loadDashboard();
                            }
                          }),
                    ),
                    const SizedBox(width: 8),
                    _QuickActionChip(
                      icon: Icons.people_outline_rounded,
                      label: context.tr('udhaar'),
                      color: context.purpleText,
                      onTap: () =>
                          Navigator.pushNamed(
                            context,
                            AppRoutes.customerList,
                          ).then((_) {
                            if (context.mounted) {
                              context.read<DashboardProvider>().loadDashboard();
                            }
                          }),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Weekly Sales Bar Chart Card with 7 / 30 Toggle
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.tr('weekly_sales'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: context.insetBg,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                              border: Border.all(color: context.borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _PeriodToggleChip(
                                  label: '7D',
                                  selected: dashboard.chartDays == 7,
                                  onTap: () =>
                                      dashboard.loadDashboard(chartDays: 7),
                                ),
                                _PeriodToggleChip(
                                  label: '30D',
                                  selected: dashboard.chartDays == 30,
                                  onTap: () =>
                                      dashboard.loadDashboard(chartDays: 30),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppBarChart(
                        height: 175,
                        currencySymbol: symbol,
                        points: dashboard.chartDays == 7
                            ? summary.dailySalesChart
                                  .map(
                                    (e) => BarPointData(
                                      label: e.label,
                                      value: e.sales,
                                    ),
                                  )
                                  .toList()
                            : _groupIntoWeeks(summary.dailySalesChart),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Month Expense Donut Breakdown
                if (summary.monthExpenseBreakdown.isNotEmpty) ...[
                  AppCard(
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.expenseManagement,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Monthly Expenses',
                          actionLabel: AppFormatters.formatCurrency(
                            summary.monthExpenses,
                            symbol: symbol,
                          ),
                          onActionTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.expenseManagement,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            AppDonutChart(
                              size: 112,
                              isDonut: true,
                              centerTitle: AppFormatters.formatCompactCurrency(
                                summary.monthExpenses,
                                symbol: symbol,
                              ),
                              centerSubtitle: 'Total',
                              slices: summary.monthExpenseBreakdown
                                  .map(
                                    (e) => DonutSliceData(
                                      label: e.categoryName,
                                      value: e.amount,
                                      color: AppConstants.colorFromHex(
                                        e.colorHex,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: summary.monthExpenseBreakdown
                                    .take(4)
                                    .map(
                                      (e) => Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 3.5,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color:
                                                    AppConstants.colorFromHex(
                                                      e.colorHex,
                                                    ),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                e.categoryName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodySmall,
                                              ),
                                            ),
                                            Text(
                                              '${e.percentage.toStringAsFixed(0)}%',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.titleSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Top Selling Products
                if (summary.topProducts.isNotEmpty)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Top Selling Products',
                          actionLabel: 'Report >',
                          onActionTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.salesReport,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(summary.topProducts.length, (i) {
                          final item = summary.topProducts[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 13,
                                  backgroundColor: context.softEmerald,
                                  child: Text(
                                    '${i + 1}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.emerald,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.productName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      Text(
                                        '${AppFormatters.formatNumber(item.quantitySold, decimals: true)} ${item.unit} sold',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatCurrency(
                                    item.totalRevenue,
                                    symbol: symbol,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<BarPointData> _groupIntoWeeks(List<dynamic> dailyPoints) {
    final List<BarPointData> grouped = [];
    for (int i = 0; i < dailyPoints.length; i += 7) {
      final chunk = dailyPoints.skip(i).take(7);
      double sum = 0;
      for (final p in chunk) {
        sum += (p.sales as double);
      }
      grouped.add(BarPointData(label: 'W${grouped.length + 1}', value: sum));
    }
    return grouped;
  }
}

class _HeroSubStat extends StatelessWidget {
  const _HeroSubStat({
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: valueColor,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            gradient: filled ? AppGradients.emerald : null,
            color: filled
                ? null
                : (Theme.of(context).brightness == Brightness.dark
                      ? AppColors.darkCard
                      : AppColors.surfaceWhite),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: filled ? null : Border.all(color: context.borderColor),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A2138).withValues(alpha: 0.07),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Icon(icon, color: filled ? Colors.white : color, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: filled ? Colors.white : context.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodToggleChip extends StatelessWidget {
  const _PeriodToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? context.navySurface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : context.secondaryText,
          ),
        ),
      ),
    );
  }
}
