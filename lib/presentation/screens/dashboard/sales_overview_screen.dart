import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';

enum _OverviewPeriod { today, week, month }

class SalesOverviewScreen extends StatefulWidget {
  const SalesOverviewScreen({super.key});

  @override
  State<SalesOverviewScreen> createState() => _SalesOverviewScreenState();
}

class _SalesOverviewScreenState extends State<SalesOverviewScreen> {
  final ReportRepository _reportRepo = ReportRepository();
  _OverviewPeriod _period = _OverviewPeriod.week;
  SalesReportData? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    late DateTime start;
    final end = DateTime(now.year, now.month, now.day);

    switch (_period) {
      case _OverviewPeriod.today:
        start = end;
        break;
      case _OverviewPeriod.week:
        start = end.subtract(const Duration(days: 6));
        break;
      case _OverviewPeriod.month:
        start = DateTime(now.year, now.month, 1);
        break;
    }

    final data = await _reportRepo.getSalesReport(start, end);
    if (!mounted) return;
    setState(() {
      _report = data;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('sales_overview')),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: context.tr('sales_history'),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.salesHistory,
            ).then((_) => _loadData()),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
          children: [
            // Period Chips
            Row(
              children: [
                _PeriodChip(
                  label: 'Today',
                  selected: _period == _OverviewPeriod.today,
                  onTap: () {
                    setState(() => _period = _OverviewPeriod.today);
                    _loadData();
                  },
                ),
                const SizedBox(width: 8),
                _PeriodChip(
                  label: 'This Week',
                  selected: _period == _OverviewPeriod.week,
                  onTap: () {
                    setState(() => _period = _OverviewPeriod.week);
                    _loadData();
                  },
                ),
                const SizedBox(width: 8),
                _PeriodChip(
                  label: 'This Month',
                  selected: _period == _OverviewPeriod.month,
                  onTap: () {
                    setState(() => _period = _OverviewPeriod.month);
                    _loadData();
                  },
                ),
                const Spacer(),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.newSale,
                  ).then((_) => _loadData()),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('New Sale', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (_loading && _report == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_report != null) ...[
              // 3 Summary Cards
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Total Sales',
                      value: AppFormatters.formatCurrency(
                        _report!.netSales,
                        symbol: symbol,
                      ),
                      subLabel:
                          'Profit: ${AppFormatters.formatCompactCurrency(_report!.grossProfit, symbol: symbol)}',
                      subColor: AppColors.emerald,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricCard(
                      label: 'Orders',
                      value: '${_report!.totalOrders}',
                      subLabel: 'Invoices',
                      subColor: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricCard(
                      label: 'Average Sale',
                      value: AppFormatters.formatCurrency(
                        _report!.averageOrderValue,
                        symbol: symbol,
                      ),
                      subLabel: 'per order',
                      subColor: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Sales Chart
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sales Trend',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    AppBarChart(
                      height: 170,
                      currencySymbol: symbol,
                      points: _report!.dailySeries
                          .map(
                            (d) => BarPointData(
                              label: d.label.split(' ').first,
                              value: d.sales,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Payment Summary (Cash vs Credit)
              _PaymentSummaryCard(
                cashAmount: _report!.cashCollected,
                creditAmount: _report!.creditDue,
                symbol: symbol,
              ),
              const SizedBox(height: 14),

              // Top Selling Products
              if (_report!.topProducts.isNotEmpty) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: 'Top Selling Products',
                        actionLabel: 'Full Report',
                        onActionTap: () =>
                            Navigator.pushNamed(context, AppRoutes.salesReport),
                      ),
                      const SizedBox(height: 8),
                      ...List.generate(_report!.topProducts.take(4).length, (
                        i,
                      ) {
                        final p = _report!.topProducts[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppColors.cardBackground,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Center(
                                  child: Text(
                                    '${i + 1}',
                                    style: const TextStyle(
                                      fontSize: 11,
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
                                      p.productName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${AppFormatters.formatNumber(p.quantitySold, decimals: true)} sold',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  p.totalRevenue,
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
                const SizedBox(height: 14),
              ],

              // Recent Sales List
              SectionHeader(
                title: 'Recent Sales',
                actionLabel: 'See All',
                onActionTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.salesHistory,
                ).then((_) => _loadData()),
              ),
              const SizedBox(height: 8),
              if (_report!.sales.isEmpty)
                EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No sales in this period',
                  subtitle: 'Tap New Sale to create your first invoice.',
                  actionLabel: 'New Sale',
                  onAction: () => Navigator.pushNamed(
                    context,
                    AppRoutes.newSale,
                  ).then((_) => _loadData()),
                )
              else
                ..._report!.sales.take(6).map((sale) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.salesHistory,
                      ).then((_) => _loadData()),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.emeraldSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.receipt_outlined,
                              color: AppColors.emerald,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sale.invoiceNumber,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${sale.customerName} • ${AppFormatters.formatRelativeDateTime(sale.saleDate, datePattern: settings.dateFormat)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppFormatters.formatCurrency(
                                  sale.totalAmount,
                                  symbol: symbol,
                                ),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 3),
                              StatusBadge.forPaymentStatus(sale.paymentStatus),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryNavy : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: selected ? AppColors.primaryNavy : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textCharcoal,
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.subLabel,
    required this.subColor,
  });

  final String label;
  final String value;
  final String subLabel;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            subLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({
    required this.cashAmount,
    required this.creditAmount,
    required this.symbol,
  });

  final double cashAmount;
  final double creditAmount;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final total = cashAmount + creditAmount;
    final cashPct = total > 0 ? (cashAmount / total) * 100 : 0.0;
    final creditPct = total > 0 ? (creditAmount / total) * 100 : 0.0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment Summary',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.payments_outlined,
                        color: AppColors.emerald,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cash',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            AppFormatters.formatCurrency(
                              cashAmount,
                              symbol: symbol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.infoBlueSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.credit_score_outlined,
                        color: AppColors.primaryNavy,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Credit',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            AppFormatters.formatCurrency(
                              creditAmount,
                              symbol: symbol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                Expanded(
                  flex: cashPct.round().clamp(1, 100),
                  child: Container(height: 6, color: AppColors.emerald),
                ),
                const SizedBox(width: 3),
                Expanded(
                  flex: creditPct.round().clamp(1, 100),
                  child: Container(height: 6, color: AppColors.primaryNavy),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Cash ${cashPct.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Credit ${creditPct.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
