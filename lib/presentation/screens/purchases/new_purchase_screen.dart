import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/purchase_model.dart';
import '../../../data/models/supplier_model.dart';
import '../../../data/repositories/purchase_repository.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';

class _PurchaseCartLine {
  final ProductModel product;
  double quantity;
  double purchasePrice;

  _PurchaseCartLine({
    required this.product,
    this.quantity = 1,
    required this.purchasePrice,
  });

  double get lineTotal => quantity * purchasePrice;
}

class NewPurchaseScreen extends StatefulWidget {
  const NewPurchaseScreen({super.key});

  @override
  State<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseCartScanner extends StatefulWidget {
  const _NewPurchaseCartScanner();

  @override
  State<_NewPurchaseCartScanner> createState() =>
      _NewPurchaseCartScannerState();
}

class _NewPurchaseCartScannerState extends State<_NewPurchaseCartScanner> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Product Barcode')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_handled) return;
          final code = capture.barcodes.firstOrNull?.rawValue;
          if (code != null && code.trim().isNotEmpty) {
            _handled = true;
            Navigator.of(context).pop(code.trim());
          }
        },
      ),
    );
  }
}

class _NewPurchaseScreenState extends State<NewPurchaseScreen> {
  final PurchaseRepository _purchaseRepo = PurchaseRepository();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _paidController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  final List<_PurchaseCartLine> _cart = [];
  SupplierModel? _selectedSupplier;
  String _paymentStatusChoice = 'PAID'; // PAID, PARTIAL, UNPAID
  double _discountAmount = 0;
  String _searchQuery = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().loadInventory();
      context.read<SupplierProvider>().loadSuppliers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _paidController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double get _subtotal =>
      _cart.fold<double>(0, (sum, item) => sum + item.lineTotal);

  double get _grandTotal =>
      (_subtotal - _discountAmount).clamp(0.0, double.infinity);

  double get _paidAmount {
    if (_paymentStatusChoice == 'PAID') return _grandTotal;
    if (_paymentStatusChoice == 'UNPAID') return 0;
    return (double.tryParse(_paidController.text.trim()) ?? 0).clamp(
      0.0,
      _grandTotal,
    );
  }

  double get _dueAmount => (_grandTotal - _paidAmount).clamp(0.0, _grandTotal);

  void _addProductToCart(ProductModel product) {
    final idx = _cart.indexWhere((c) => c.product.id == product.id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].quantity += 1;
      } else {
        _cart.add(
          _PurchaseCartLine(
            product: product,
            quantity: 1,
            purchasePrice: product.purchasePrice,
          ),
        );
      }
      _searchQuery = '';
      _searchController.clear();
    });
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _NewPurchaseCartScanner()),
    );
    if (code == null || code.isEmpty || !mounted) return;
    final product = await context.read<ProductProvider>().getProductByBarcode(
      code,
    );
    if (!mounted) return;
    if (product == null) {
      _showSnack('No product found for barcode: $code', isError: true);
    } else {
      _addProductToCart(product);
    }
  }

  Future<void> _pickSupplier() async {
    final supplierProvider = context.read<SupplierProvider>();
    await supplierProvider.loadSuppliers();
    if (!mounted) return;

    final searchCtrl = TextEditingController();
    final chosen = await showModalBottomSheet<SupplierModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = supplierProvider.suppliers.where((s) {
            if (q.isEmpty) return true;
            return s.companyName.toLowerCase().contains(q) ||
                s.contactPerson.toLowerCase().contains(q) ||
                s.phone.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Select Supplier',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await Navigator.pushNamed(
                            context,
                            AppRoutes.addSupplier,
                          );
                          if (mounted) {
                            await supplierProvider.loadSuppliers();
                          }
                        },
                        icon: const Icon(Icons.add_business_outlined, size: 18),
                        label: const Text('Add Supplier'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search supplier...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? EmptyState(
                            icon: Icons.local_shipping_outlined,
                            title: 'No suppliers found',
                            actionLabel: 'Add Supplier',
                            onAction: () async {
                              Navigator.pop(ctx);
                              await Navigator.pushNamed(
                                context,
                                AppRoutes.addSupplier,
                              );
                            },
                          )
                        : ListView.builder(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final s = filtered[i];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primaryNavy,
                                  child: Text(
                                    AppFormatters.getInitials(s.companyName),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                title: Text(s.companyName),
                                subtitle: Text(
                                  s.contactPerson.isNotEmpty
                                      ? s.contactPerson
                                      : s.phone,
                                ),
                                trailing: s.currentBalance > 0
                                    ? Text(
                                        AppFormatters.formatCurrency(
                                          s.currentBalance,
                                        ),
                                        style: const TextStyle(
                                          color: AppColors.alertRed,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      )
                                    : null,
                                onTap: () => Navigator.pop(ctx, s),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (chosen != null) {
      setState(() => _selectedSupplier = chosen);
    }
  }

  Future<void> _editCartLine(_PurchaseCartLine line) async {
    final qtyCtrl = TextEditingController(
      text: AppFormatters.formatNumber(
        line.quantity,
        decimals: true,
      ).replaceAll(',', ''),
    );
    final priceCtrl = TextEditingController(
      text: line.purchasePrice.toStringAsFixed(0),
    );

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(line.product.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Quantity (${line.product.unit})',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Purchase Price per Unit (Rs)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    if (updated == true && mounted) {
      final q = double.tryParse(qtyCtrl.text.trim()) ?? line.quantity;
      final p = double.tryParse(priceCtrl.text.trim()) ?? line.purchasePrice;
      if (q <= 0) {
        setState(() => _cart.remove(line));
        return;
      }
      setState(() {
        line.quantity = q;
        line.purchasePrice = p < 0 ? 0 : p;
      });
    }
  }

  Future<void> _editDiscount() async {
    final ctrl = TextEditingController(
      text: _discountAmount > 0 ? _discountAmount.toStringAsFixed(0) : '',
    );
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Purchase Discount'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Discount (Rs)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () =>
                Navigator.pop(ctx, double.tryParse(ctrl.text.trim()) ?? 0),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (val != null && mounted) {
      setState(() => _discountAmount = val.clamp(0.0, _subtotal));
    }
  }

  Future<void> _savePurchase() async {
    if (_selectedSupplier == null) {
      _showSnack('Please select a supplier first.', isError: true);
      return;
    }
    if (_cart.isEmpty) {
      _showSnack('Please add at least one product.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final items = _cart
          .map(
            (c) => PurchaseItem(
              productId: c.product.id!,
              productName: c.product.name,
              unit: c.product.unit,
              quantity: c.quantity,
              purchasePrice: c.purchasePrice,
              totalPrice: c.lineTotal,
            ),
          )
          .toList();

      final saved = await _purchaseRepo.createPurchase(
        supplierId: _selectedSupplier!.id!,
        supplierName: _selectedSupplier!.companyName,
        items: items,
        discountAmount: _discountAmount,
        paidAmount: _paidAmount,
        paymentType: _paymentStatusChoice == 'PAID'
            ? 'CASH'
            : (_paymentStatusChoice == 'UNPAID' ? 'CREDIT' : 'PARTIAL'),
        notes: _notesController.text,
      );

      if (!mounted) return;
      await Future.wait([
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<SupplierProvider>().loadSuppliers(),
      ]);

      if (!mounted) return;
      _showSnack('Purchase ${saved.purchaseNumber} saved & stock updated!');
      Navigator.of(context).pop(true);
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.alertRed : AppColors.emerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>().products;
    final symbol = context.watch<SettingsProvider>().currencySymbol;

    final filteredProducts = _searchQuery.trim().isEmpty
        ? const <ProductModel>[]
        : products
              .where((p) {
                final q = _searchQuery.trim().toLowerCase();
                return p.name.toLowerCase().contains(q) ||
                    p.sku.toLowerCase().contains(q) ||
                    (p.barcode ?? '').toLowerCase().contains(q);
              })
              .take(6)
              .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Purchase'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'New Product',
            onPressed: () => Navigator.pushNamed(context, AppRoutes.addProduct),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                // Supplier Selector Card (Required)
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: _pickSupplier,
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.local_shipping_outlined,
                          color: AppColors.emerald,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Supplier *',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              _selectedSupplier?.companyName ??
                                  'Tap to select supplier',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Product Search + Scan
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: const InputDecoration(
                          hintText: 'Search product to restock...',
                          prefixIcon: Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: AppColors.primaryNavy,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                      ),
                      child: IconButton(
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: Colors.white,
                        ),
                        onPressed: _scanBarcode,
                      ),
                    ),
                  ],
                ),
                if (filteredProducts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: filteredProducts
                          .map(
                            (p) => ListTile(
                              dense: true,
                              title: Text(p.name),
                              subtitle: Text(
                                'Current Stock: ${AppFormatters.formatNumber(p.currentStock, decimals: true)} ${p.unit}',
                              ),
                              trailing: Text(
                                AppFormatters.formatCurrency(
                                  p.purchasePrice,
                                  symbol: symbol,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onTap: () => _addProductToCart(p),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Products (${_cart.length})',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          _openProductPickerSheet(products, symbol),
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Add Product'),
                    ),
                  ],
                ),

                if (_cart.isEmpty)
                  EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No purchase items',
                    subtitle:
                        'Search products above or tap Add Product to stock in.',
                    actionLabel: 'Browse Products',
                    onAction: () => _openProductPickerSheet(products, symbol),
                  )
                else
                  ..._cart.map(
                    (line) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => _editCartLine(line),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    line.product.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppColors.alertRed,
                                  ),
                                  onPressed: () =>
                                      setState(() => _cart.remove(line)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Qty',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      Text(
                                        '${AppFormatters.formatNumber(line.quantity, decimals: true)} ${line.product.unit}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Purchase Price',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      Text(
                                        AppFormatters.formatCurrency(
                                          line.purchasePrice,
                                          symbol: symbol,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatCurrency(
                                    line.lineTotal,
                                    symbol: symbol,
                                  ),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (_cart.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Discount'),
                            GestureDetector(
                              onTap: _editDiscount,
                              child: Text(
                                AppFormatters.formatCurrency(
                                  _discountAmount,
                                  symbol: symbol,
                                ),
                                style: const TextStyle(
                                  color: AppColors.emerald,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Text(
                          'Payment Status',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _PayStatusPill(
                              label: 'Paid',
                              selected: _paymentStatusChoice == 'PAID',
                              onTap: () =>
                                  setState(() => _paymentStatusChoice = 'PAID'),
                            ),
                            const SizedBox(width: 8),
                            _PayStatusPill(
                              label: 'Partial',
                              selected: _paymentStatusChoice == 'PARTIAL',
                              onTap: () => setState(
                                () => _paymentStatusChoice = 'PARTIAL',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _PayStatusPill(
                              label: 'Unpaid',
                              selected: _paymentStatusChoice == 'UNPAID',
                              onTap: () => setState(
                                () => _paymentStatusChoice = 'UNPAID',
                              ),
                            ),
                          ],
                        ),
                        if (_paymentStatusChoice == 'PARTIAL') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _paidController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Paid Amount ($symbol)',
                              suffixText:
                                  'Due: ${AppFormatters.formatCurrency(_dueAmount, symbol: symbol)}',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Sticky Bottom Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                        'Total Purchase',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        AppFormatters.formatCurrency(
                          _grandTotal,
                          symbol: symbol,
                        ),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _savePurchase,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 20),
                    label: Text(_saving ? 'Saving...' : 'Save Purchase'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductPickerSheet(
    List<ProductModel> products,
    String symbol,
  ) async {
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = products.where((p) {
            if (q.isEmpty) return true;
            return p.name.toLowerCase().contains(q) ||
                p.sku.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Filter products...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final p = filtered[i];
                        return ListTile(
                          title: Text(p.name),
                          subtitle: Text(
                            'Stock: ${AppFormatters.formatNumber(p.currentStock, decimals: true)} ${p.unit}',
                          ),
                          trailing: Text(
                            AppFormatters.formatCurrency(
                              p.purchasePrice,
                              symbol: symbol,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _addProductToCart(p);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PayStatusPill extends StatelessWidget {
  const _PayStatusPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.emerald : AppColors.cardBackground,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.emerald : AppColors.border,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textCharcoal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
