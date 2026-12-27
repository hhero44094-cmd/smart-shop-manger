import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/supplier_repository.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/status_badge.dart';
import 'add_edit_supplier_screen.dart';
import 'supplier_ledger_screen.dart';

class SupplierProfileScreen extends StatefulWidget {
  const SupplierProfileScreen({super.key, required this.supplierId});

  final int supplierId;

  @override
  State<SupplierProfileScreen> createState() => _SupplierProfileScreenState();
}

class _SupplierProfileScreenState extends State<SupplierProfileScreen> {
  SupplierLedgerSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    final summary = await context.read<SupplierProvider>().getSupplierLedger(
      widget.supplierId,
    );
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  Future<void> _openMakePaymentDialog() async {
    if (_summary == null) return;
    final supplier = _summary!.supplier;
    final symbol = context.read<SettingsProvider>().currencySymbol;
    final amountCtrl = TextEditingController(
      text: supplier.currentBalance > 0
          ? supplier.currentBalance.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pay Supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance Payable: ${AppFormatters.formatCurrency(supplier.currentBalance, symbol: symbol)}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.alertRed,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: 'Amount Paid ($symbol)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (Optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Payment'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    final payment = await context.read<SupplierProvider>().makePayment(
      supplierId: supplier.id!,
      amount: amount,
      notes: notesCtrl.text,
    );
    if (!mounted) return;
    if (payment != null) {
      await context.read<DashboardProvider>().loadDashboard();
      await _loadProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Payment ${payment.receiptNumber} recorded successfully.',
            ),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    }
  }

  void _copyPhoneOffline(String phone) {
    if (phone.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No phone number saved.')));
      return;
    }
    Clipboard.setData(ClipboardData(text: phone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $phone to clipboard (Offline mode).')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplier Profile'),
        actions: [
          if (_summary != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AddEditSupplierScreen(supplier: _summary!.supplier),
                  ),
                );
                _loadProfile();
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _summary == null
          ? const Center(child: Text('Supplier not found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppConstants.avatarColorForName(
                          _summary!.supplier.companyName,
                        ),
                        child: Text(
                          AppFormatters.getInitials(
                            _summary!.supplier.companyName,
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _summary!.supplier.companyName,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (_summary!.supplier.contactPerson.isNotEmpty)
                              Text(
                                _summary!.supplier.contactPerson,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (_summary!.supplier.phone.isNotEmpty)
                              Text(
                                _summary!.supplier.phone,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      const StatusBadge(
                        label: 'Active',
                        tone: BadgeTone.success,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Purchases',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatCurrency(
                                _summary!.totalPurchases,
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Paid',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatCurrency(
                                _summary!.totalPaid,
                                symbol: symbol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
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
                        padding: const EdgeInsets.all(11),
                        color: _summary!.balancePayable > 0
                            ? context.softRed
                            : context.softEmerald,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Balance Payable',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatCurrency(
                                _summary!.balancePayable,
                                symbol: symbol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _summary!.balancePayable > 0
                                    ? AppColors.alertRed
                                    : AppColors.emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Action Buttons Row
                Row(
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () =>
                          _copyPhoneOffline(_summary!.supplier.phone),
                      child: const Icon(Icons.phone_outlined, size: 20),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _openMakePaymentDialog,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Make Payment',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SupplierLedgerScreen(
                              supplierId: widget.supplierId,
                            ),
                          ),
                        );
                        _loadProfile();
                      },
                      icon: const Icon(Icons.menu_book_outlined, size: 18),
                      label: const Text('Ledger'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Purchases & Payments',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SupplierLedgerScreen(
                              supplierId: widget.supplierId,
                            ),
                          ),
                        );
                        _loadProfile();
                      },
                      child: const Text('See All'),
                    ),
                  ],
                ),
                if (_summary!.entries.isEmpty)
                  AppCard(
                    child: Text(
                      'No supplier transactions yet.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  ..._summary!.entries
                      .take(6)
                      .map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.receipt_long_outlined,
                                  size: 20,
                                  color: context.primaryText,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.title,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      Text(
                                        AppFormatters.formatDate(
                                          e.date,
                                          pattern: settings.dateFormat,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatCurrency(
                                    e.debit > 0 ? e.debit : e.credit,
                                    symbol: symbol,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: e.credit > 0 && e.debit == 0
                                        ? AppColors.emerald
                                        : context.primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ],
            ),
    );
  }
}
