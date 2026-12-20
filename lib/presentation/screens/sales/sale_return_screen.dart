import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';

class SaleReturnScreen extends StatefulWidget {
  const SaleReturnScreen({super.key, required this.sale});

  final Sale sale;

  @override
  State<SaleReturnScreen> createState() => _SaleReturnScreenState();
}

class _SaleReturnScreenState extends State<SaleReturnScreen> {
  final SaleRepository _saleRepo = SaleRepository();
  final TextEditingController _reasonController = TextEditingController();

  late Map<int, double> _returnQuantities;
  String _refundMethod = 'CASH';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _returnQuantities = {
      for (final item in widget.sale.items)
        if (item.id != null && item.returnableQuantity > 0) item.id!: 0.0,
    };
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  double get _invoiceDiscountRatio {
    final net = widget.sale.subtotal - widget.sale.itemDiscountTotal;
    return net > 0 ? (widget.sale.totalAmount / net) : 1.0;
  }

  double get _totalReturnAmount {
    double sum = 0;
    for (final item in widget.sale.items) {
      final qty = _returnQuantities[item.id] ?? 0;
      if (qty > 0 && item.quantity > 0) {
        final unitNet =
            (item.totalPrice / item.quantity) * _invoiceDiscountRatio;
        sum += unitNet * qty;
      }
    }
    return sum;
  }

  Future<void> _submitReturn() async {
    final inputs = _returnQuantities.entries
        .where((e) => e.value > 0)
        .map((e) => SaleReturnItemInput(saleItemId: e.key, quantity: e.value))
        .toList();

    if (inputs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one item quantity to return.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Confirm Sale Return',
      message:
          'Return items worth ${AppFormatters.formatCurrency(_totalReturnAmount)} and restore stock?',
      confirmLabel: 'Confirm Return',
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    try {
      await _saleRepo.createSaleReturn(
        saleId: widget.sale.id!,
        returnItems: inputs,
        refundMethod: _refundMethod,
        reason: _reasonController.text,
      );

      if (!mounted) return;
      await Future.wait([
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<CustomerProvider>().loadCustomers(),
      ]);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final symbol = context.watch<SettingsProvider>().currencySymbol;
    final returnableItems = widget.sale.items
        .where((i) => i.returnableQuantity > 0)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text('Return • ${widget.sale.invoiceNumber}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.sale.customerName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Invoice Total: ${AppFormatters.formatCurrency(widget.sale.totalAmount, symbol: symbol)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                Text(
                  widget.sale.invoiceNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Select Items to Return',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...returnableItems.map((item) {
            final selectedQty = _returnQuantities[item.id!] ?? 0;
            final maxQty = item.returnableQuantity;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productName,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            'Returnable: ${AppFormatters.formatNumber(maxQty, decimals: true)} ${item.unit} @ ${AppFormatters.formatCurrency(item.unitPrice, symbol: symbol)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: selectedQty <= 0
                              ? null
                              : () {
                                  setState(() {
                                    _returnQuantities[item.id!] =
                                        (selectedQty - 1).clamp(0.0, maxQty);
                                  });
                                },
                        ),
                        Text(
                          AppFormatters.formatNumber(
                            selectedQty,
                            decimals: true,
                          ),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: AppColors.emerald,
                          ),
                          onPressed: selectedQty >= maxQty
                              ? null
                              : () {
                                  setState(() {
                                    _returnQuantities[item.id!] =
                                        (selectedQty + 1).clamp(0.0, maxQty);
                                  });
                                },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Refund Method',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Cash Refund')),
                        selected: _refundMethod == 'CASH',
                        onSelected: (_) =>
                            setState(() => _refundMethod = 'CASH'),
                      ),
                    ),
                    if (widget.sale.customerId != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Adjust Balance')),
                          selected: _refundMethod == 'BALANCE',
                          onSelected: (_) =>
                              setState(() => _refundMethod = 'BALANCE'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Return Reason (Optional)',
                    hintText: 'e.g. Damaged packaging, customer exchange',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            color: AppColors.emeraldSoft,
            borderColor: AppColors.emerald.withValues(alpha: 0.3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Return Value',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryNavy,
                  ),
                ),
                Text(
                  AppFormatters.formatCurrency(
                    _totalReturnAmount,
                    symbol: symbol,
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _saving ? null : _submitReturn,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.assignment_return_rounded),
            label: Text(_saving ? 'Processing...' : 'Confirm Return'),
          ),
        ],
      ),
    );
  }
}
