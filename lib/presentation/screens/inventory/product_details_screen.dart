import 'dart:io';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/status_badge.dart';
import 'add_edit_product_screen.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final int productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  ProductModel? _product;
  List<StockMovement> _movements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final provider = context.read<ProductProvider>();
    final prod = await provider.getProductById(widget.productId);
    final moves = await provider.getProductMovements(widget.productId);
    if (!mounted) return;
    setState(() {
      _product = prod;
      _movements = moves;
      _loading = false;
    });
  }

  Future<void> _openAdjustStockDialog() async {
    if (_product == null) return;
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String adjType = 'IN'; // IN, OUT, DAMAGED

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Adjust Stock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: adjType,
                decoration: const InputDecoration(labelText: 'Adjustment Type'),
                items: const [
                  DropdownMenuItem(value: 'IN', child: Text('Add Stock (+)')),
                  DropdownMenuItem(
                    value: 'OUT',
                    child: Text('Remove Stock (-)'),
                  ),
                  DropdownMenuItem(
                    value: 'DAMAGED',
                    child: Text('Mark Damaged (-)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlgState(() => adjType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Quantity (${_product!.unit})',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reason / Notes',
                  hintText: 'e.g. Stock count correction',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) return;

    final delta = adjType == 'IN' ? qty : -qty;
    final provider = context.read<ProductProvider>();
    final ok = await provider.adjustStock(
      productId: _product!.id!,
      quantityDelta: delta,
      movementType: adjType == 'DAMAGED' ? 'DAMAGED' : 'ADJUSTMENT',
      notes: notesCtrl.text,
    );

    if (!mounted) return;
    if (ok) {
      await context.read<DashboardProvider>().loadDashboard();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Stock updated successfully.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Failed to adjust stock.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
  }

  Future<void> _deactivateProduct() async {
    if (_product == null) return;
    final ok = await ConfirmDialog.show(
      context,
      title: 'Archive Product?',
      message:
          '${_product!.name} will be hidden from active inventory while preserving historical sales and stock logs.',
      confirmLabel: 'Archive',
      isDestructive: true,
    );
    if (!ok || !mounted) return;

    await context.read<ProductProvider>().deactivateProduct(_product!.id!);
    await context.read<DashboardProvider>().loadDashboard();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        actions: [
          if (_product != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.alertRed),
              onPressed: _deactivateProduct,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _product == null
          ? const Center(child: Text('Product not found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // Image Header Card
                Stack(
                  children: [
                    Container(
                      height: 170,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusLg,
                        ),
                        border: Border.all(color: AppColors.border),
                      ),
                      child:
                          _product!.imagePath != null &&
                              File(_product!.imagePath!).existsSync()
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusLg,
                              ),
                              child: Image.file(
                                File(_product!.imagePath!),
                                fit: BoxFit.cover,
                              ),
                            )
                          : const Icon(
                              Icons.inventory_2_outlined,
                              size: 56,
                              color: AppColors.textMuted,
                            ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: StatusBadge.forStock(
                        currentStock: _product!.currentStock,
                        minStockAlert: _product!.minStockAlert,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _product!.name,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_product!.categoryName ?? 'General'} • SKU: ${_product!.sku}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if ((_product!.barcode ?? _product!.sku).isNotEmpty)
                      BarcodeWidget(
                        barcode: Barcode.code128(),
                        data: _product!.barcode ?? _product!.sku,
                        width: 82,
                        height: 32,
                        drawText: false,
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // 4 Pricing & Margin Cards
                Row(
                  children: [
                    _MetricTile(
                      label: 'Sale Price',
                      value: AppFormatters.formatCurrency(
                        _product!.salePrice,
                        symbol: symbol,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MetricTile(
                      label: 'Avg Cost',
                      value: AppFormatters.formatCurrency(
                        _product!.avgCostPrice,
                        symbol: symbol,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MetricTile(
                      label: 'Profit/Item',
                      value: AppFormatters.formatCurrency(
                        _product!.profitPerItem,
                        symbol: symbol,
                      ),
                      valueColor: AppColors.emerald,
                    ),
                    const SizedBox(width: 6),
                    _MetricTile(
                      label: 'Margin',
                      value: AppFormatters.formatPercent(
                        _product!.profitMarginPercent,
                      ),
                      valueColor: AppColors.emerald,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Current Stock & Stock Value
                AppCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Stock',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            '${AppFormatters.formatNumber(_product!.currentStock, decimals: true)} ${_product!.unit}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (_product!.damagedStock > 0)
                            Text(
                              'Damaged: ${AppFormatters.formatNumber(_product!.damagedStock, decimals: true)} ${_product!.unit}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.alertRed,
                              ),
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Stock Value',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            AppFormatters.formatCurrency(
                              _product!.stockValue,
                              symbol: symbol,
                            ),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Stock History
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stock History',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      if (_movements.isEmpty)
                        Text(
                          'No stock movements recorded yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        ..._movements.take(15).map((m) {
                          final positive = m.isStockIncrease;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(
                                  positive
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  size: 17,
                                  color: positive
                                      ? AppColors.emerald
                                      : AppColors.alertRed,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.notes.isNotEmpty
                                            ? m.notes
                                            : m.movementType,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      Text(
                                        AppFormatters.formatDateTime(
                                          m.movementDate,
                                          datePattern: settings.dateFormat,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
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
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddEditProductScreen(product: _product),
                            ),
                          );
                          _loadData();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit Product'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openAdjustStockDialog,
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: const Text('Adjust Stock'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: valueColor),
            ),
          ],
        ),
      ),
    );
  }
}
