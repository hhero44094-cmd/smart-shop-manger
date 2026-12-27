import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/whatsapp_reminder.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../sales/sale_details_screen.dart';
import 'payment_receipt_screen.dart';

class CustomerLedgerScreen extends StatefulWidget {
  const CustomerLedgerScreen({super.key, required this.customerId});

  final int customerId;

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  CustomerLedgerSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLedger();
  }

  Future<void> _loadLedger() async {
    setState(() => _loading = true);
    final summary = await context.read<CustomerProvider>().getCustomerLedger(
      widget.customerId,
    );
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  Future<void> _receivePayment() async {
    if (_summary == null) return;
    final customer = _summary!.customer;
    final symbol = context.read<SettingsProvider>().currencySymbol;
    final amountCtrl = TextEditingController(
      text: customer.currentBalance > 0
          ? customer.currentBalance.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: 'Amount ($symbol)'),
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
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amt <= 0) return;

    final payment = await context.read<CustomerProvider>().receivePayment(
      customerId: customer.id!,
      amount: amt,
      notes: notesCtrl.text,
    );
    if (!mounted) return;
    if (payment != null) {
      await context.read<DashboardProvider>().loadDashboard();
      await _loadLedger();
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PaymentReceiptScreen(paymentId: payment.id!),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Ledger'),
        actions: [
          if (_summary != null)
            IconButton(
              icon: const Icon(Icons.chat_rounded),
              tooltip: 'WhatsApp Reminder',
              onPressed: () async {
                final error = await WhatsAppReminder.openReminder(
                  phone: _summary!.customer.phone,
                  customerName: _summary!.customer.name,
                  shopName: settings.shopName,
                  dueAmount: _summary!.balanceDue,
                  currencySymbol: settings.currencySymbol,
                );
                if (error != null && context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error)));
                }
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _summary == null
          ? const Center(child: Text('Ledger not available.'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: AppConstants.avatarColorForName(
                            _summary!.customer.name,
                          ),
                          child: Text(
                            AppFormatters.getInitials(_summary!.customer.name),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _summary!.customer.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                _summary!.customer.phone,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _summary!.balanceDue > 0
                                ? context.softRed
                                : context.softEmerald,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Balance Due',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: context.secondaryText,
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  _summary!.balanceDue,
                                  symbol: symbol,
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _summary!.balanceDue > 0
                                      ? AppColors.alertRed
                                      : AppColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Table Header
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          'Date | Description',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Debit',
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Credit',
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Balance',
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: _summary!.entries.length,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (_, index) {
                      final e = _summary!.entries[index];
                      return InkWell(
                        onTap: () {
                          if (e.entryType == 'PAYMENT' &&
                              e.referenceId != null) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PaymentReceiptScreen(
                                  paymentId: e.referenceId!,
                                ),
                              ),
                            );
                          } else if (e.entryType == 'SALE' &&
                              e.referenceId != null) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SaleDetailsScreen(saleId: e.referenceId!),
                              ),
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppFormatters.formatDate(
                                        e.date,
                                        pattern: settings.dateFormat,
                                      ),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: context.mutedText,
                                      ),
                                    ),
                                    Text(
                                      e.title,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    if (e.subtitle.isNotEmpty)
                                      Text(
                                        e.subtitle,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: context.secondaryText,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  e.debit > 0
                                      ? AppFormatters.formatNumber(e.debit)
                                      : '-',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  e.credit > 0
                                      ? AppFormatters.formatNumber(e.credit)
                                      : '-',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: e.credit > 0
                                        ? AppColors.emerald
                                        : context.mutedText,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  AppFormatters.formatNumber(e.runningBalance),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Bottom Totals + Add Payment
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Debit: ${AppFormatters.formatCurrency(_summary!.totalDebit, symbol: symbol)}  •  Credit: ${AppFormatters.formatCurrency(_summary!.totalCredit, symbol: symbol)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              AppFormatters.formatCurrency(
                                _summary!.balanceDue,
                                symbol: symbol,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _summary!.balanceDue > 0
                                    ? AppColors.alertRed
                                    : AppColors.emerald,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: _receivePayment,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Payment'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
