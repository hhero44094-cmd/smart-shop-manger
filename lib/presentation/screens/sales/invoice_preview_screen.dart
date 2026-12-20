import 'dart:io';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/status_badge.dart';

class InvoicePreviewScreen extends StatefulWidget {
  const InvoicePreviewScreen({super.key, required this.saleId});

  final int saleId;

  @override
  State<InvoicePreviewScreen> createState() => _InvoicePreviewScreenState();
}

class _InvoicePreviewScreenState extends State<InvoicePreviewScreen> {
  final SaleRepository _saleRepo = SaleRepository();
  final CustomerRepository _customerRepo = CustomerRepository();

  Sale? _sale;
  CustomerModel? _customer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final sale = await _saleRepo.getSaleDetails(widget.saleId);
    CustomerModel? customer;
    if (sale != null && sale.customerId != null) {
      customer = await _customerRepo.getCustomerById(sale.customerId!);
    }
    if (!mounted) return;
    setState(() {
      _sale = sale;
      _customer = customer;
      _loading = false;
    });
  }

  Future<void> _printInvoice() async {
    if (_sale == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generateInvoicePdf(
      sale: _sale!,
      settings: settings,
      customer: _customer,
    );
    await PdfGenerator.printPdf(bytes, _sale!.invoiceNumber);
  }

  Future<void> _sharePdf() async {
    if (_sale == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generateInvoicePdf(
      sale: _sale!,
      settings: settings,
      customer: _customer,
    );
    await PdfGenerator.sharePdf(bytes, '${_sale!.invoiceNumber}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice Preview'),
        actions: [
          if (_sale != null)
            IconButton(
              icon: const Icon(Icons.share_outlined),
              onPressed: _sharePdf,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sale == null
          ? const Center(child: Text('Invoice not found.'))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: AppCard(
                      color: Colors.white,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (settings.showLogoOnInvoice &&
                                  settings.logoPath != null &&
                                  File(settings.logoPath!).existsSync())
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(settings.logoPath!),
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryNavy,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.storefront_rounded,
                                    color: AppColors.emerald,
                                  ),
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      settings.shopName,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryNavy,
                                      ),
                                    ),
                                    if (settings.address.isNotEmpty)
                                      Text(
                                        settings.address,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    if (settings.phone.isNotEmpty ||
                                        (settings.showGstOnInvoice &&
                                            settings.gstNumber.isNotEmpty))
                                      Text(
                                        [
                                          if (settings.phone.isNotEmpty)
                                            settings.phone,
                                          if (settings.showGstOnInvoice &&
                                              settings.gstNumber.isNotEmpty)
                                            'GST: ${settings.gstNumber}',
                                        ].join(' | '),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    'INVOICE',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryNavy,
                                    ),
                                  ),
                                  Text(
                                    _sale!.invoiceNumber,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.emerald,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  StatusBadge.forPaymentStatus(
                                    _sale!.paymentStatus,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Divider(height: 22),

                          // Bill To Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Bill To',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  Text(
                                    _sale!.customerName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryNavy,
                                    ),
                                  ),
                                  Text(
                                    '${_sale!.paymentType} Sale',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Invoice No. ${_sale!.invoiceNumber}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryNavy,
                                    ),
                                  ),
                                  Text(
                                    'Date ${AppFormatters.formatDate(_sale!.saleDate, pattern: settings.dateFormat)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Table Header
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 6,
                              horizontal: 4,
                            ),
                            decoration: const BoxDecoration(
                              color: AppColors.cardBackground,
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'Item',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Qty',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Rate',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Amount',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ..._sale!.items.map((item) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      item.productName,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primaryNavy,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${AppFormatters.formatNumber(item.quantity, decimals: true)} ${item.unit}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textCharcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      AppFormatters.formatCurrency(
                                        item.unitPrice,
                                        symbol: symbol,
                                      ),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textCharcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      AppFormatters.formatCurrency(
                                        item.totalPrice,
                                        symbol: symbol,
                                      ),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          const Divider(height: 20),

                          _invoiceRow(
                            'Subtotal',
                            AppFormatters.formatCurrency(
                              _sale!.subtotal,
                              symbol: symbol,
                            ),
                          ),
                          _invoiceRow(
                            'Discount',
                            '- ${AppFormatters.formatCurrency(_sale!.totalDiscount, symbol: symbol)}',
                          ),
                          const Divider(height: 16),
                          _invoiceRow(
                            'Grand Total',
                            AppFormatters.formatCurrency(
                              _sale!.totalAmount,
                              symbol: symbol,
                            ),
                            bold: true,
                            fontSize: 15,
                          ),
                          _invoiceRow(
                            'Amount Paid',
                            AppFormatters.formatCurrency(
                              _sale!.paidAmount,
                              symbol: symbol,
                            ),
                            valueColor: AppColors.emerald,
                          ),
                          _invoiceRow(
                            'Balance Due',
                            AppFormatters.formatCurrency(
                              _sale!.dueAmount,
                              symbol: symbol,
                            ),
                            valueColor: _sale!.dueAmount > 0
                                ? AppColors.alertRed
                                : AppColors.primaryNavy,
                          ),
                          const SizedBox(height: 18),

                          Center(
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardBackground,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        settings.invoiceFooter,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryNavy,
                                        ),
                                      ),
                                      Text(
                                        'Visit again • ${settings.shopName}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                BarcodeWidget(
                                  barcode: Barcode.code128(),
                                  data: _sale!.invoiceNumber,
                                  width: 210,
                                  height: 44,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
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
                            onPressed: _printInvoice,
                            icon: const Icon(Icons.print_outlined),
                            label: const Text('Print'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _sharePdf,
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share PDF'),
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

  Widget _invoiceRow(
    String label,
    String value, {
    bool bold = false,
    double fontSize = 12.5,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: AppColors.textCharcoal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? AppColors.primaryNavy,
            ),
          ),
        ],
      ),
    );
  }
}
