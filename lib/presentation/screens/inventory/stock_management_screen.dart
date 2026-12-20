import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';
import '../../widgets/empty_state.dart';
import 'product_details_screen.dart';

class StockManagementScreen extends StatefulWidget {
  const StockManagementScreen({super.key});

  @override
  State<StockManagementScreen> createState() => _StockManagementScreenState();
}

class _StockManagementScreenState extends State<StockManagementScreen> {
  final ProductRepository _productRepo = ProductRepository();
  List<StockMovement> _movements = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAll();
    });
  }

  Future<void> _loadAll() async {
    await context.read<ProductProvider>().loadInventory();
    final moves = await _productRepo.getAllStockMovements(limit: 50);
    if (mounted) {
      setState(() => _movements = moves);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;
    final val = provider.valuation;
    final reorderList = provider.needReorderProducts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.local_shipping_outlined),
            tooltip: 'New Purchase',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.newPurchase,
            ).then((_) => _loadAll()),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (val != null) ...[
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Stock Value',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.formatCurrency(
                              val.totalCostValue,
                              symbol: symbol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Low Stock',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${val.lowStockCount}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.warningAmberDark,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Out of Stock',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${val.outOfStockCount}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.alertRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Category Valuation Donut
              if (val.categoryBreakdown.isNotEmpty) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stock Value by Category',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          AppDonutChart(
                            size: 116,
                            centerTitle: AppFormatters.formatCompactCurrency(
                              val.totalCostValue,
                              symbol: symbol,
                            ),
                            centerSubtitle: 'Value',
                            slices: val.categoryBreakdown
                                .map(
                                  (c) => DonutSliceData(
                                    label: c.categoryName,
                                    value: c.totalValue,
                                    color: AppConstants.colorFromHex(
                                      c.colorHex,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              children: val.categoryBreakdown.take(5).map((c) {
                                final pct = val.totalCostValue > 0
                                    ? (c.totalValue / val.totalCostValue) * 100
                                    : 0.0;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: AppConstants.colorFromHex(
                                            c.colorHex,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          c.categoryName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ),
                                      Text(
                                        '${pct.toStringAsFixed(0)}%',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],

            // Need Reorder List
            Text(
              'Need Reorder (${reorderList.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (reorderList.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'All stock levels healthy',
                  subtitle: 'No products are below their minimum alert level.',
                ),
              )
            else
              ...reorderList.map((p) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ProductDetailsScreen(productId: p.id!),
                        ),
                      );
                      _loadAll();
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: p.currentStock <= 0
                                ? AppColors.alertRedSoft
                                : AppColors.warningAmberSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            color: p.currentStock <= 0
                                ? AppColors.alertRed
                                : AppColors.warningAmberDark,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                'Only ${AppFormatters.formatNumber(p.currentStock, decimals: true)} ${p.unit} left',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.currentStock <= 0
                                      ? AppColors.alertRed
                                      : AppColors.warningAmberDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(74, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.newPurchase,
                          ).then((_) => _loadAll()),
                          child: const Text(
                            'Reorder',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

            const SizedBox(height: 14),
            Text(
              'Recent Stock Movements',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (_movements.isEmpty)
              AppCard(
                child: Text(
                  'No stock movements recorded yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              AppCard(
                child: Column(
                  children: _movements.take(15).map((m) {
                    final positive = m.isStockIncrease;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            positive
                                ? Icons.south_west_rounded
                                : Icons.north_east_rounded,
                            size: 16,
                            color: positive
                                ? AppColors.emerald
                                : AppColors.alertRed,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.productName ?? 'Product #${m.productId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${m.notes} • ${AppFormatters.formatRelativeDateTime(m.movementDate, datePattern: settings.dateFormat)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${positive ? '+' : '-'}${AppFormatters.formatNumber(m.quantity, decimals: true)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: positive
                                  ? AppColors.emerald
                                  : AppColors.alertRed,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
