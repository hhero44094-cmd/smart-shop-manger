import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/return_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../../data/services/thermal_printer_service.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/status_badge.dart';
import 'invoice_preview_screen.dart';
import 'sale_return_screen.dart';

class SaleDetailsScreen extends StatefulWidget {
  const SaleDetailsScreen({super.key, required this.saleId});

  final int saleId;

  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  final SaleRepository _saleRepo = SaleRepository();
  final CustomerRepository _customerRepo = CustomerRepository();

  Sale? _sale;
  CustomerModel? _customer;
  List<SaleReturn> _returns = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() => _loading = true);
    final sale = await _saleRepo.getSaleDetails(widget.saleId);
    CustomerModel? customer;
    List<SaleReturn> returns = [];
    if (sale != null) {
      if (sale.customerId != null) {
        customer = await _customerRepo.getCustomerById(sale.customerId!);
      }
      returns = await _saleRepo.getSaleReturnsForSale(sale.id!);
    }
    if (!mounted) return;
    setState(() {
      _sale = sale;
      _customer = customer;
      _returns = returns;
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

  Future<void> _voidSale() async {
    if (_sale == null || _sale!.isVoid) return;
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Void Invoice ${_sale!.invoiceNumber}?',
      message:
          'This will reverse stock quantities, customer balance, and cash records while keeping an audit trail.',
      confirmLabel: 'Void Sale',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await _saleRepo.voidSale(_sale!.id!, reason: 'Voided by user');
      if (!mounted) return;
      await Future.wait([
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<CustomerProvider>().loadCustomers(),
      ]);
      await _loadDetails();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sale voided and stock/balances reversed.'),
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
      appBar: AppBar(
        title: const Text('Sale Details'),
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
          ? const Center(child: Text('Sale not found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // Invoice Header Card
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Invoice',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                _sale!.invoiceNumber,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                            ],
                          ),
                          _sale!.isVoid
                              ? const StatusBadge(
                                  label: 'VOID',
                                  tone: BadgeTone.danger,
                                )
                              : StatusBadge.forPaymentStatus(
                                  _sale!.paymentStatus,
                                ),
                        ],
                      ),
                      const Divider(height: 20),
                      _InfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Date',
                        value: AppFormatters.formatDateTime(
                          _sale!.saleDate,
                          datePattern: settings.dateFormat,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        icon: Icons.person_outline,
                        label: 'Customer',
                        value: _customer?.name ?? _sale!.customerName,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Items Card
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Items',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              'Item',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Qty',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Amount',
                              textAlign: TextAlign.right,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 14),
                      ..._sale!.items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.productName,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    if (item.returnedQuantity > 0)
                                      Text(
                                        'Returned: ${AppFormatters.formatNumber(item.returnedQuantity, decimals: true)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.alertRed,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'x ${AppFormatters.formatNumber(item.quantity, decimals: true)}',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium,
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
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Summary Card
                AppCard(
                  child: Column(
                    children: [
                      _SummaryLine(
                        label: 'Subtotal',
                        value: AppFormatters.formatCurrency(
                          _sale!.subtotal,
                          symbol: symbol,
                        ),
                      ),
                      _SummaryLine(
                        label: 'Discount',
                        value:
                            '- ${AppFormatters.formatCurrency(_sale!.totalDiscount, symbol: symbol)}',
                      ),
                      const Divider(height: 16),
                      _SummaryLine(
                        label: 'Grand Total',
                        value: AppFormatters.formatCurrency(
                          _sale!.totalAmount,
                          symbol: symbol,
                        ),
                        bold: true,
                      ),
                      _SummaryLine(
                        label: 'Amount Paid',
                        value: AppFormatters.formatCurrency(
                          _sale!.paidAmount,
                          symbol: symbol,
                        ),
                        valueColor: AppColors.emerald,
                      ),
                      _SummaryLine(
                        label: 'Balance Due',
                        value: AppFormatters.formatCurrency(
                          _sale!.dueAmount,
                          symbol: symbol,
                        ),
                        valueColor: _sale!.dueAmount > 0
                            ? AppColors.alertRed
                            : context.primaryText,
                      ),
                    ],
                  ),
                ),

                if (_returns.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AppCard(
                    color: context.softAmber,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Returns (${_returns.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        ..._returns.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${r.returnNumber} • ${AppFormatters.formatDate(r.returnDate, pattern: settings.dateFormat)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  AppFormatters.formatCurrency(
                                    r.totalAmount,
                                    symbol: symbol,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: context.amberText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                // Primary Print & Share Row
                Row(
                  children: [
                    Expanded(
                      child: _DetailsActionButton(
                        icon: Icons.print_outlined,
                        label: 'Print PDF',
                        onPressed: _printInvoice,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DetailsActionButton(
                        icon: Icons.share_outlined,
                        label: 'Share PDF',
                        primary: true,
                        onPressed: _sharePdf,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _DetailsActionButton(
                  icon: Icons.receipt_long_rounded,
                  label: 'Print Parchi (Thermal Printer)',
                  onPressed: _printParchi,
                ),
                const SizedBox(height: 10),

                // Preview, Return, Void Actions
                Row(
                  children: [
                    Expanded(
                      child: _DetailsActionButton(
                        icon: Icons.visibility_outlined,
                        label: 'Preview',
                        compact: true,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  InvoicePreviewScreen(saleId: _sale!.id!),
                            ),
                          );
                        },
                      ),
                    ),
                    if (!_sale!.isVoid &&
                        _sale!.items.any((i) => i.returnableQuantity > 0)) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DetailsActionButton(
                          icon: Icons.assignment_return_outlined,
                          label: 'Return',
                          compact: true,
                          onPressed: () async {
                            final returned = await Navigator.of(context)
                                .push<bool>(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        SaleReturnScreen(sale: _sale!),
                                  ),
                                );
                            if (returned == true) {
                              _loadDetails();
                            }
                          },
                        ),
                      ),
                    ],
                    if (!_sale!.isVoid) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DetailsActionButton(
                          icon: Icons.block_outlined,
                          label: 'Void',
                          compact: true,
                          destructive: true,
                          onPressed: _voidSale,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: context.mutedText),
        const SizedBox(width: 8),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const Spacer(),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold
                ? Theme.of(context).textTheme.titleLarge
                : Theme.of(context).textTheme.bodyMedium,
          ),
          Text(
            value,
            style:
                (bold
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.titleSmall)
                    ?.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}

/// Equal-width action button: icon above a single-line label that never
/// wraps (scales down instead), consistent height across the row.
class _DetailsActionButton extends StatelessWidget {
  const _DetailsActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.destructive = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool primary;
  final bool destructive;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = primary
        ? Colors.white
        : destructive
        ? AppColors.alertRed
        : context.primaryText;
    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 19 : 20, color: foreground),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 13 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    final height = compact ? 58.0 : 62.0;
    if (primary) {
      return SizedBox(
        height: height,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emerald,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: content,
        ),
      );
    }
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(
            color: destructive ? AppColors.alertRed : context.borderColor,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: content,
      ),
    );
  }
}
