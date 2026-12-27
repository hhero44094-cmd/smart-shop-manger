import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'add_edit_customer_screen.dart';
import 'customer_ledger_screen.dart';
import 'payment_receipt_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key, required this.customerId});

  final int customerId;

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  CustomerLedgerSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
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

  Future<void> _openReceivePaymentDialog() async {
    if (_summary == null) return;
    final customer = _summary!.customer;
    final amountCtrl = TextEditingController(
      text: customer.currentBalance > 0
          ? customer.currentBalance.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController();
    final symbol = context.read<SettingsProvider>().currencySymbol;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receive Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Balance Due: ${AppFormatters.formatCurrency(customer.currentBalance, symbol: symbol)}',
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
              decoration: InputDecoration(
                labelText: 'Amount Received ($symbol)',
              ),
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

    if (confirmed != true || !mounted) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    final payment = await context.read<CustomerProvider>().receivePayment(
      customerId: customer.id!,
      amount: amount,
      notes: notesCtrl.text,
    );
    if (!mounted) return;

    if (payment != null) {
      await context.read<DashboardProvider>().loadDashboard();
      await _loadProfile();
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PaymentReceiptScreen(paymentId: payment.id!),
        ),
      );
    }
  }

  void _copyPhoneOffline(String phone, String action) {
    if (phone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No phone number saved for this customer.'),
        ),
      );
      return;
    }
    Clipboard.setData(ClipboardData(text: phone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$action: Copied $phone to clipboard (Offline mode).'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Profile'),
        actions: [
          if (_summary != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AddEditCustomerScreen(customer: _summary!.customer),
                  ),
                );
                _loadProfile();
              },
            ),
        ],
      ),

      bottomNavigationBar: _summary == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  border: Border(
                    top: BorderSide(color: context.borderColor, width: 0.8),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => _copyPhoneOffline(
                          _summary!.customer.phone,
                          'Message',
                        ),
                        icon: const Icon(Icons.message_outlined, size: 16),
                        label: const Text('SMS', maxLines: 1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: _openReceivePaymentDialog,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text(
                          'Receive Payment',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CustomerLedgerScreen(
                                customerId: widget.customerId,
                              ),
                            ),
                          );
                          _loadProfile();
                        },
                        icon: const Icon(Icons.menu_book_outlined, size: 16),
                        label: const Text('Ledger', maxLines: 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _summary == null
          ? const Center(child: Text('Customer not found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                // Header Card
                AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppConstants.avatarColorForName(
                          _summary!.customer.name,
                        ),
                        child: Text(
                          AppFormatters.getInitials(_summary!.customer.name),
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
                              _summary!.customer.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (_summary!.customer.phone.isNotEmpty)
                              Text(
                                _summary!.customer.phone,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (_summary!.customer.address.isNotEmpty)
                              Text(
                                _summary!.customer.address,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () =>
                            _copyPhoneOffline(_summary!.customer.phone, 'Call'),
                        icon: const Icon(
                          Icons.phone_outlined,
                          size: 16,
                          color: AppColors.emerald,
                        ),
                        label: const Text(
                          'Call',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () async {
                    final settings = context.read<SettingsProvider>().settings;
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
                  icon: const Icon(Icons.chat_rounded, size: 19),
                  label: Text(
                    _summary!.balanceDue > 0
                        ? 'WhatsApp Reminder Bhejen'
                        : 'WhatsApp Message Bhejen',
                  ),
                ),
                const SizedBox(height: 12),

                // 3 Financial Cards
                Row(
                  children: [
                    Expanded(
                      child: AppCard(
                        padding: const EdgeInsets.all(11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.shopping_cart_rounded,
                              size: 19,
                              color: const Color(0xFF2563EB),
                            ),
                            const SizedBox(height: 6),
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
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 19,
                              color: AppColors.emerald,
                            ),
                            const SizedBox(height: 6),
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
                        color: _summary!.balanceDue > 0
                            ? context.softRed
                            : context.softEmerald,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.balance_rounded,
                              size: 19,
                              color: AppColors.alertRed,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Balance Due',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: context.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatCurrency(
                                _summary!.balanceDue,
                                symbol: symbol,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _summary!.balanceDue > 0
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
                const SizedBox(height: 14),

                // Recent Activity
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Activity',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CustomerLedgerScreen(
                              customerId: widget.customerId,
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
                      'No transactions yet for this customer.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  ..._summary!.entries.take(5).map((e) {
                    final isPayment = e.entryType == 'PAYMENT';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        onTap: isPayment && e.referenceId != null
                            ? () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PaymentReceiptScreen(
                                    paymentId: e.referenceId!,
                                  ),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: isPayment
                                  ? context.softEmerald
                                  : context.insetBg,
                              child: Icon(
                                isPayment
                                    ? Icons.arrow_upward_rounded
                                    : Icons.shopping_cart_outlined,
                                size: 16,
                                color: isPayment
                                    ? AppColors.emerald
                                    : context.primaryText,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                isPayment ? e.credit : e.debit,
                                symbol: symbol,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isPayment
                                    ? AppColors.emerald
                                    : context.primaryText,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: context.mutedText,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
