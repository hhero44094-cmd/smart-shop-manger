import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/purchase_model.dart';
import '../../../data/repositories/purchase_repository.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_bar_widget.dart';
import '../../widgets/status_badge.dart';

class PurchaseHistoryScreen extends StatefulWidget {
  const PurchaseHistoryScreen({super.key});

  @override
  State<PurchaseHistoryScreen> createState() => _PurchaseHistoryScreenState();
}

class _PurchaseHistoryScreenState extends State<PurchaseHistoryScreen> {
  final PurchaseRepository _purchaseRepo = PurchaseRepository();
  final TextEditingController _searchController = TextEditingController();

  List<Purchase> _purchases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPurchases() async {
    setState(() => _loading = true);
    final list = await _purchaseRepo.getPurchases(
      searchQuery: _searchController.text,
    );
    if (!mounted) return;
    setState(() {
      _purchases = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'New Purchase',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.newPurchase,
            ).then((_) => _loadPurchases()),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SearchBarWidget(
              controller: _searchController,
              hintText: 'Search purchase # or supplier...',
              onChanged: (_) => _loadPurchases(),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _purchases.isEmpty
                ? EmptyState(
                    icon: Icons.local_shipping_outlined,
                    title: 'No purchases recorded',
                    subtitle:
                        'Record supplier purchases to increase stock automatically.',
                    actionLabel: 'New Purchase',
                    onAction: () => Navigator.pushNamed(
                      context,
                      AppRoutes.newPurchase,
                    ).then((_) => _loadPurchases()),
                  )
                : RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: _loadPurchases,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: _purchases.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final purchase = _purchases[index];
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PurchaseDetailsScreen(
                                  purchaseId: purchase.id!,
                                ),
                              ),
                            );
                            _loadPurchases();
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.infoBlueSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.receipt_long_outlined,
                                  color: AppColors.infoBlue,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      purchase.purchaseNumber,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      purchase.supplierName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    Text(
                                      AppFormatters.formatRelativeDateTime(
                                        purchase.purchaseDate,
                                        datePattern: settings.dateFormat,
                                      ),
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
                                      purchase.totalAmount,
                                      symbol: symbol,
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  StatusBadge.forPaymentStatus(
                                    purchase.paymentStatus,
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

class PurchaseDetailsScreen extends StatefulWidget {
  const PurchaseDetailsScreen({super.key, required this.purchaseId});

  final int purchaseId;

  @override
  State<PurchaseDetailsScreen> createState() => _PurchaseDetailsScreenState();
}

class _PurchaseDetailsScreenState extends State<PurchaseDetailsScreen> {
  final PurchaseRepository _purchaseRepo = PurchaseRepository();
  Purchase? _purchase;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await _purchaseRepo.getPurchaseDetails(widget.purchaseId);
    if (!mounted) return;
    setState(() {
      _purchase = p;
      _loading = false;
    });
  }

  Future<void> _openReturnDialog() async {
    if (_purchase == null) return;
    final returnable = _purchase!.items
        .where((i) => i.returnableQuantity > 0)
        .toList();
    if (returnable.isEmpty) return;

    final Map<int, double> qtys = {for (final i in returnable) i.id!: 0.0};
    String refundMethod = 'BALANCE';
    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Return • ${_purchase!.purchaseNumber}'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...returnable.map((item) {
                    final q = qtys[item.id!] ?? 0;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.productName),
                      subtitle: Text(
                        'Max: ${AppFormatters.formatNumber(item.returnableQuantity, decimals: true)} ${item.unit}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: q <= 0
                                ? null
                                : () => setDlgState(() {
                                    qtys[item.id!] = (q - 1).clamp(
                                      0.0,
                                      item.returnableQuantity,
                                    );
                                  }),
                          ),
                          Text(AppFormatters.formatNumber(q, decimals: true)),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: q >= item.returnableQuantity
                                ? null
                                : () => setDlgState(() {
                                    qtys[item.id!] = (q + 1).clamp(
                                      0.0,
                                      item.returnableQuantity,
                                    );
                                  }),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: refundMethod,
                    decoration: const InputDecoration(
                      labelText: 'Settlement Method',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'BALANCE',
                        child: Text('Reduce Supplier Payable'),
                      ),
                      DropdownMenuItem(
                        value: 'CASH',
                        child: Text('Cash Refund Received'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDlgState(() => refundMethod = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reason (Optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Return'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final inputs = qtys.entries
        .where((e) => e.value > 0)
        .map(
          (e) =>
              PurchaseReturnItemInput(purchaseItemId: e.key, quantity: e.value),
        )
        .toList();
    if (inputs.isEmpty) return;

    final ok = await ConfirmDialog.show(
      context,
      title: 'Confirm Purchase Return',
      message: 'This will deduct returned stock and adjust supplier balance.',
    );
    if (!ok || !mounted) return;

    try {
      await _purchaseRepo.createPurchaseReturn(
        purchaseId: _purchase!.id!,
        returnItems: inputs,
        refundMethod: refundMethod,
        reason: reasonCtrl.text,
      );
      if (!mounted) return;
      await Future.wait([
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<SupplierProvider>().loadSuppliers(),
      ]);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Purchase return recorded successfully.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(title: const Text('Purchase Details')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _purchase == null
          ? const Center(child: Text('Purchase not found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _purchase!.purchaseNumber,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          StatusBadge.forPaymentStatus(
                            _purchase!.paymentStatus,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _purchase!.supplierName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        AppFormatters.formatDateTime(
                          _purchase!.purchaseDate,
                          datePattern: settings.dateFormat,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Items',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Divider(height: 16),
                      ..._purchase!.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.productName,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${AppFormatters.formatNumber(item.quantity, decimals: true)} ${item.unit} @ ${AppFormatters.formatCurrency(item.purchasePrice, symbol: symbol)}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  item.totalPrice,
                                  symbol: symbol,
                                ),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    children: [
                      _row(
                        'Total Amount',
                        AppFormatters.formatCurrency(
                          _purchase!.totalAmount,
                          symbol: symbol,
                        ),
                        bold: true,
                      ),
                      _row(
                        'Paid Amount',
                        AppFormatters.formatCurrency(
                          _purchase!.paidAmount,
                          symbol: symbol,
                        ),
                        color: AppColors.emerald,
                      ),
                      _row(
                        'Balance Payable',
                        AppFormatters.formatCurrency(
                          _purchase!.dueAmount,
                          symbol: symbol,
                        ),
                        color: _purchase!.dueAmount > 0
                            ? AppColors.alertRed
                            : null,
                      ),
                    ],
                  ),
                ),
                if (_purchase!.items.any((i) => i.returnableQuantity > 0)) ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _openReturnDialog,
                    icon: const Icon(Icons.assignment_return_outlined),
                    label: const Text('Return Purchase Items'),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 15 : 13.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
