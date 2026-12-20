import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_bar_widget.dart';
import '../../widgets/status_badge.dart';
import 'add_edit_supplier_screen.dart';
import 'supplier_profile_screen.dart';

class SupplierListScreen extends StatefulWidget {
  const SupplierListScreen({super.key});

  @override
  State<SupplierListScreen> createState() => _SupplierListScreenState();
}

class _SupplierListScreenState extends State<SupplierListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _payableOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await context.read<SupplierProvider>().loadSuppliers(
      searchQuery: _searchCtrl.text,
      withPayableOnly: _payableOnly,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SupplierProvider>();
    final symbol = context.watch<SettingsProvider>().currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplier List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Add Supplier',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AddEditSupplierScreen(),
                ),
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
                  controller: _searchCtrl,
                  hintText: 'Search suppliers...',
                  onChanged: (_) => _reload(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Suppliers',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${provider.totalSuppliers}',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Payable',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatCurrency(
                                provider.totalPayable,
                                symbol: symbol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.alertRed,
                              ),
                            ),
                            Text(
                              '${provider.pendingCount} suppliers',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All Suppliers'),
                      selected: !_payableOnly,
                      onSelected: (_) {
                        setState(() => _payableOnly = false);
                        _reload();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Payable Only'),
                      selected: _payableOnly,
                      onSelected: (_) {
                        setState(() => _payableOnly = true);
                        _reload();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: provider.isLoading && provider.suppliers.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : provider.suppliers.isEmpty
                ? EmptyState(
                    icon: Icons.local_shipping_outlined,
                    title: 'No suppliers yet',
                    subtitle:
                        'Add wholesale suppliers to manage purchases and payables.',
                    actionLabel: 'Add Supplier',
                    onAction: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditSupplierScreen(),
                        ),
                      );
                      _reload();
                    },
                  )
                : RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: _reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      itemCount: provider.suppliers.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final s = provider.suppliers[index];
                        final bg = AppConstants.avatarColorForName(
                          s.companyName,
                        );
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SupplierProfileScreen(supplierId: s.id!),
                              ),
                            );
                            _reload();
                          },
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 21,
                                backgroundColor: bg,
                                child: Text(
                                  AppFormatters.getInitials(s.companyName),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.companyName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    if (s.contactPerson.isNotEmpty)
                                      Text(
                                        s.contactPerson,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    if (s.phone.isNotEmpty)
                                      Text(
                                        s.phone,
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
                                      s.currentBalance,
                                      symbol: symbol,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: s.currentBalance > 0
                                          ? AppColors.alertRed
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  StatusBadge.forPaymentStatus(
                                    s.currentBalance > 0 ? 'PAYABLE' : 'PAID',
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: ElevatedButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AddEditSupplierScreen(),
                ),
              );
              _reload();
            },
            icon: const Icon(Icons.add),
            label: const Text('Add Supplier'),
          ),
        ),
      ),
    );
  }
}
