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
import '../../../data/services/thermal_printer_service.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_logo.dart';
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

  Future<void> _printParchi() async {
    if (_sale == null) return;
    final settings = context.read<SettingsProvider>().settings;
    try {
      await ThermalPrinterService.instance.printSaleReceipt(
        sale: _sale!,
        settings: settings,
        customer: _customer,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Parchi print ho gayi.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } on ThermalPrinterException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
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
                                const AppLogo(size: 44),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      settings.shopName,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: context.primaryText,
                                      ),
                                    ),
                                    if (settings.address.isNotEmpty)
                                      Text(
                                        settings.address,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: context.secondaryText,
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
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: context.secondaryText,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'INVOICE',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: context.primaryText,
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
                                  Text(
                                    'Bill To',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.mutedText,
                                    ),
                                  ),
                                  Text(
                                    _customer?.name ?? _sale!.customerName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: context.primaryText,
                                    ),
                                  ),
                                  Text(
                                    '${_sale!.paymentType} Sale',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Invoice No. ${_sale!.invoiceNumber}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.primaryText,
                                    ),
                                  ),
                                  Text(
                                    'Date ${AppFormatters.formatDate(_sale!.saleDate, pattern: settings.dateFormat)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.secondaryText,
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
                            decoration: BoxDecoration(color: context.insetBg),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'Item',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: context.secondaryText,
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
                                      color: context.secondaryText,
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
                                      color: context.secondaryText,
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
                                      color: context.secondaryText,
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
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: context.primaryText,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${AppFormatters.formatNumber(item.quantity, decimals: true)} ${item.unit}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: context.charcoalText,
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
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: context.charcoalText,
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
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: context.primaryText,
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
                                : context.primaryText,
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
                                    color: context.insetBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        settings.invoiceFooter,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: context.primaryText,
                                        ),
                                      ),
                                      Text(
                                        'Visit again • ${settings.shopName}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: context.secondaryText,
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
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: context.secondaryText,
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _printInvoice,
                                icon: const Icon(Icons.print_outlined),
                                label: const Text(
                                  'Print',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _sharePdf,
                                icon: const Icon(Icons.share_outlined),
                                label: const Text(
                                  'Share PDF',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _printParchi,
                          icon: const Icon(Icons.receipt_long_rounded),
                          label: const Text('Print Parchi (Thermal Printer)'),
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
              color: context.charcoalText,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? context.primaryText,
            ),
          ),
        ],
      ),
    );
  }
}
