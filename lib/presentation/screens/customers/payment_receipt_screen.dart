import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';

class PaymentReceiptScreen extends StatefulWidget {
  const PaymentReceiptScreen({super.key, required this.paymentId});

  final int paymentId;

  @override
  State<PaymentReceiptScreen> createState() => _PaymentReceiptScreenState();
}

class _PaymentReceiptScreenState extends State<PaymentReceiptScreen> {
  final CustomerRepository _customerRepo = CustomerRepository();

  CustomerPayment? _payment;
  CustomerModel? _customer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final payment = await _customerRepo.getPaymentById(widget.paymentId);
    CustomerModel? customer;
    if (payment != null) {
      customer = await _customerRepo.getCustomerById(payment.customerId);
    }
    if (!mounted) return;
    setState(() {
      _payment = payment;
      _customer = customer;
      _loading = false;
    });
  }

  Future<void> _printReceipt() async {
    if (_payment == null || _customer == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generatePaymentReceiptPdf(
      payment: _payment!,
      customer: _customer!,
      settings: settings,
    );
    await PdfGenerator.printPdf(bytes, _payment!.receiptNumber);
  }

  Future<void> _shareReceipt() async {
    if (_payment == null || _customer == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generatePaymentReceiptPdf(
      payment: _payment!,
      customer: _customer!,
      settings: settings,
    );
    await PdfGenerator.sharePdf(bytes, '${_payment!.receiptNumber}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Receipt'),
        actions: [
          if (_payment != null && _customer != null)
            IconButton(
              icon: const Icon(Icons.share_outlined),
              onPressed: _shareReceipt,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _payment == null || _customer == null
          ? const Center(child: Text('Receipt not found.'))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: AppCard(
                      color: Colors.white,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: AppColors.emerald,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Payment Received',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.formatCurrency(
                              _payment!.amount,
                              symbol: symbol,
                            ),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.emeraldSoft,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                            ),
                            child: Text(
                              _payment!.paymentMethod,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emerald,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Customer Info Box
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor:
                                      AppConstants.avatarColorForName(
                                        _customer!.name,
                                      ),
                                  child: Text(
                                    AppFormatters.getInitials(_customer!.name),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _customer!.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryNavy,
                                        ),
                                      ),
                                      if (_customer!.phone.isNotEmpty)
                                        Text(
                                          _customer!.phone,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      if (_customer!.address.isNotEmpty)
                                        Text(
                                          _customer!.address,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          _receiptLine(
                            'Date & Time',
                            AppFormatters.formatDateTime(
                              _payment!.paymentDate,
                              datePattern: settings.dateFormat,
                            ),
                          ),
                          _receiptLine('Receipt No.', _payment!.receiptNumber),
                          const Divider(height: 20),
                          _receiptLine(
                            'Previous Balance',
                            AppFormatters.formatCurrency(
                              _payment!.previousBalance,
                              symbol: symbol,
                            ),
                          ),
                          _receiptLine(
                            'Amount Received',
                            AppFormatters.formatCurrency(
                              _payment!.amount,
                              symbol: symbol,
                            ),
                            valueColor: AppColors.emerald,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _payment!.remainingBalance > 0
                                  ? AppColors.alertRedSoft
                                  : AppColors.emeraldSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Remaining Balance',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryNavy,
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatCurrency(
                                    _payment!.remainingBalance,
                                    symbol: symbol,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: _payment!.remainingBalance > 0
                                        ? AppColors.alertRed
                                        : AppColors.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Received with thanks.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          BarcodeWidget(
                            barcode: Barcode.code128(),
                            data: _payment!.receiptNumber,
                            width: 190,
                            height: 38,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _printReceipt,
                            icon: const Icon(Icons.print_outlined),
                            label: const Text('Print Receipt'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _shareReceipt,
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _receiptLine(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.primaryNavy,
            ),
          ),
        ],
      ),
    );
  }
}
