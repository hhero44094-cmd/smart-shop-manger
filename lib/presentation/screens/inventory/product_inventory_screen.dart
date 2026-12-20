import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_bar_widget.dart';
import '../../widgets/status_badge.dart';
import 'add_edit_product_screen.dart';
import 'product_details_screen.dart';

class ProductInventoryScreen extends StatefulWidget {
  const ProductInventoryScreen({super.key});

  @override
  State<ProductInventoryScreen> createState() => _ProductInventoryScreenState();
}

class _ProductInventoryScreenState extends State<ProductInventoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  int? _selectedCategoryId;
  bool _lowStockOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await context.read<ProductProvider>().loadInventory(
      searchQuery: _searchController.text,
      categoryId: _selectedCategoryId,
      lowStockOnly: _lowStockOnly,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final symbol = context.watch<SettingsProvider>().currencySymbol;
    final val = provider.valuation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Inventory'),
        actions: [
          IconButton(
            icon: const Icon(Icons.warehouse_outlined),
            tooltip: 'Stock Management',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.stockManagement,
            ).then((_) => _reload()),
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add Product',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddEditProductScreen()),
              );
              _reload();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                SearchBarWidget(
                  controller: _searchController,
                  hintText: 'Search products, SKU or barcode...',
                  onChanged: (_) => _reload(),
                  trailingIcon: _lowStockOnly
                      ? Icons.filter_alt
                      : Icons.filter_alt_outlined,
                  onTrailingTap: () {
                    setState(() => _lowStockOnly = !_lowStockOnly);
                    _reload();
                  },
                ),
                const SizedBox(height: 10),
                if (val != null)
                  Row(
                    children: [
                      _MiniStat(
                        label: 'Products',
                        value: '${val.totalProducts}',
                      ),
                      const SizedBox(width: 8),
                      _MiniStat(
                        label: 'Low Stock',
                        value: '${val.lowStockCount}',
                        valueColor: AppColors.warningAmberDark,
                      ),
                      const SizedBox(width: 8),
                      _MiniStat(
                        label: 'Out',
                        value: '${val.outOfStockCount}',
                        valueColor: AppColors.alertRed,
                      ),
                      const SizedBox(width: 8),
                      _MiniStat(
                        label: 'Value',
                        value: AppFormatters.formatCompactCurrency(
                          val.totalCostValue,
                          symbol: symbol,
                        ),
                        valueColor: AppColors.emerald,
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CatChip(
                        label: 'All',
                        selected: _selectedCategoryId == null,
                        onTap: () {
                          setState(() => _selectedCategoryId = null);
                          _reload();
                        },
                      ),
                      ...provider.categories.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _CatChip(
                            label: cat.name,
                            selected: _selectedCategoryId == cat.id,
                            onTap: () {
                              setState(() => _selectedCategoryId = cat.id);
                              _reload();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: provider.isLoading && provider.products.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : provider.products.isEmpty
                ? EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No products found',
                    subtitle:
                        'Add your store products to track stock and sales.',
                    actionLabel: 'Add Product',
                    onAction: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditProductScreen(),
                        ),
                      );
                      _reload();
                    },
                  )
                : RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: _reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                      itemCount: provider.products.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final p = provider.products[index];
                        return AppCard(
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
                            _reload();
                          },
                          child: Row(
                            children: [
                              _ProductAvatar(
                                name: p.name,
                                imagePath: p.imagePath,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${p.categoryName ?? 'General'} • ${p.sku}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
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
                                      p.salePrice,
                                      symbol: symbol,
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  StatusBadge.forStock(
                                    currentStock: p.currentStock,
                                    minStockAlert: p.minStockAlert,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: valueColor),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatChip extends StatelessWidget {
  const _CatChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryNavy : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: selected ? AppColors.primaryNavy : AppColors.border,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textCharcoal,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductAvatar extends StatelessWidget {
  const _ProductAvatar({required this.name, this.imagePath});

  final String name;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    if (imagePath != null &&
        imagePath!.isNotEmpty &&
        File(imagePath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(imagePath!),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
        ),
      );
    }
    final bg = AppConstants.avatarColorForName(name);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          AppFormatters.getInitials(name),
          style: TextStyle(
            color: bg,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
