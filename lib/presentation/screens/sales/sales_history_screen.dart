import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_bar_widget.dart';
import '../../widgets/status_badge.dart';
import 'sale_details_screen.dart';

enum _DateFilter { today, yesterday, thisWeek, all }

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  final SaleRepository _saleRepo = SaleRepository();
  final TextEditingController _searchController = TextEditingController();

  _DateFilter _filter = _DateFilter.all;
  List<Sale> _sales = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSales() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime? start;
    DateTime? end;

    switch (_filter) {
      case _DateFilter.today:
        start = today;
        end = today;
        break;
      case _DateFilter.yesterday:
        start = today.subtract(const Duration(days: 1));
        end = start;
        break;
      case _DateFilter.thisWeek:
        start = today.subtract(const Duration(days: 6));
        end = today;
        break;
      case _DateFilter.all:
        start = null;
        end = null;
        break;
    }

    final list = await _saleRepo.getSales(
      searchQuery: _searchController.text,
      startDate: start,
      endDate: end,
    );
    if (!mounted) return;
    setState(() {
      _sales = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'New Sale',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.newSale,
            ).then((_) => _loadSales()),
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
                  hintText: 'Search invoice or customer...',
                  onChanged: (_) => _loadSales(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _FilterChip(
                      label: 'Today',
                      selected: _filter == _DateFilter.today,
                      onTap: () {
                        setState(() => _filter = _DateFilter.today);
                        _loadSales();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Yesterday',
                      selected: _filter == _DateFilter.yesterday,
                      onTap: () {
                        setState(() => _filter = _DateFilter.yesterday);
                        _loadSales();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'This Week',
                      selected: _filter == _DateFilter.thisWeek,
                      onTap: () {
                        setState(() => _filter = _DateFilter.thisWeek);
                        _loadSales();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'All',
                      selected: _filter == _DateFilter.all,
                      onTap: () {
                        setState(() => _filter = _DateFilter.all);
                        _loadSales();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _sales.isEmpty
                ? EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No sales found',
                    subtitle:
                        'Try another filter or create a new sale invoice.',
                    actionLabel: 'New Sale',
                    onAction: () => Navigator.pushNamed(
                      context,
                      AppRoutes.newSale,
                    ).then((_) => _loadSales()),
                  )
                : RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: _loadSales,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: _sales.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final sale = _sales[index];
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SaleDetailsScreen(saleId: sale.id!),
                              ),
                            );
                            _loadSales();
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.cardBackground,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.receipt_outlined,
                                  color: AppColors.primaryNavy,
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
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      AppFormatters.formatRelativeDateTime(
                                        sale.saleDate,
                                        datePattern: settings.dateFormat,
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    Text(
                                      sale.customerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    AppFormatters.formatCurrency(
                                      sale.totalAmount,
                                      symbol: symbol,
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  StatusBadge.forPaymentStatus(
                                    sale.paymentStatus,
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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
