import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/sale_model.dart';
import '../../../data/repositories/sale_repository.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import 'invoice_preview_screen.dart';

class _CartLine {
  final ProductModel product;
  double quantity;
  double unitPrice;
  double discountAmount;

  _CartLine({
    required this.product,
    this.quantity = 1,
    required this.unitPrice,
    this.discountAmount = 0,
  });

  double get lineGross => quantity * unitPrice;
  double get lineTotal => (lineGross - discountAmount).clamp(0.0, lineGross);
}

class NewSaleScreen extends StatefulWidget {
  const NewSaleScreen({super.key});

  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  final SaleRepository _saleRepo = SaleRepository();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _paidController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  final List<_CartLine> _cart = [];
  CustomerModel? _selectedCustomer;
  String _paymentType = 'CASH'; // CASH, PARTIAL, CREDIT
  double _invoiceDiscount = 0;
  bool _saving = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().loadInventory();
      context.read<CustomerProvider>().loadCustomers();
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
      _cart.fold<double>(0, (sum, line) => sum + line.lineGross);

  double get _itemDiscounts =>
      _cart.fold<double>(0, (sum, line) => sum + line.discountAmount);

  double get _netAfterItemDiscounts =>
      (_subtotal - _itemDiscounts).clamp(0.0, double.infinity);

  double get _grandTotal =>
      (_netAfterItemDiscounts - _invoiceDiscount).clamp(0.0, double.infinity);

  double get _paidAmount {
    if (_paymentType == 'CASH') return _grandTotal;
    if (_paymentType == 'CREDIT') return 0;
    return (double.tryParse(_paidController.text.trim()) ?? 0).clamp(
      0.0,
      _grandTotal,
    );
  }

  double get _dueAmount => (_grandTotal - _paidAmount).clamp(0.0, _grandTotal);

  void _addProductToCart(ProductModel product) {
    if (product.currentStock <= 0) {
      _showSnack('${product.name} is out of stock.', isError: true);
      return;
    }

    final idx = _cart.indexWhere((c) => c.product.id == product.id);
    if (idx >= 0) {
      final line = _cart[idx];
      if (line.quantity + 1 > product.currentStock) {
        _showSnack(
          'Only ${AppFormatters.formatNumber(product.currentStock, decimals: true)} ${product.unit} available.',
          isError: true,
        );
        return;
      }
      setState(() => line.quantity += 1);
    } else {
      setState(() {
        _cart.add(
          _CartLine(
            product: product,
            quantity: 1,
            unitPrice: product.salePrice,
          ),
        );
      });
    }
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _BarcodeScannerPage()),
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

  Future<void> _pickCustomer() async {
    final customerProvider = context.read<CustomerProvider>();
    await customerProvider.loadCustomers();
    if (!mounted) return;

    final searchCtrl = TextEditingController();
    final chosen = await showModalBottomSheet<CustomerModel?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered = customerProvider.customers.where((c) {
              if (q.isEmpty) return true;
              return c.name.toLowerCase().contains(q) ||
                  c.phone.toLowerCase().contains(q);
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Select Customer',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await Navigator.pushNamed(
                                context,
                                AppRoutes.addCustomer,
                              );
                              if (mounted) {
                                await customerProvider.loadCustomers();
                              }
                            },
                            icon: const Icon(Icons.person_add_alt_1, size: 18),
                            label: const Text('Add New'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: searchCtrl,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search customer by name or phone...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppColors.emeraldSoft,
                          child: Icon(
                            Icons.person_outline,
                            color: AppColors.emerald,
                          ),
                        ),
                        title: const Text('Walk-in Customer'),
                        subtitle: const Text('Cash sales only'),
                        trailing: _selectedCustomer == null
                            ? const Icon(
                                Icons.check_circle,
                                color: AppColors.emerald,
                              )
                            : null,
                        onTap: () => Navigator.pop(
                          ctx,
                          CustomerModel(
                            id: -1,
                            name: 'Walk-in Customer',
                            createdAt: '',
                            updatedAt: '',
                          ),
                        ),
                      ),
                      const Divider(),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final c = filtered[i];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primaryNavy,
                                child: Text(
                                  AppFormatters.getInitials(c.name),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(c.name),
                              subtitle: Text(
                                c.phone.isNotEmpty ? c.phone : 'No phone',
                              ),
                              trailing: c.currentBalance > 0
                                  ? Text(
                                      AppFormatters.formatCurrency(
                                        c.currentBalance,
                                      ),
                                      style: const TextStyle(
                                        color: AppColors.alertRed,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    )
                                  : null,
                              onTap: () => Navigator.pop(ctx, c),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (chosen != null) {
      setState(() {
        _selectedCustomer = chosen.id == -1 ? null : chosen;
        if (_selectedCustomer == null && _paymentType != 'CASH') {
          _paymentType = 'CASH';
        }
      });
    }
  }

  Future<void> _editCartLine(_CartLine line) async {
    final qtyCtrl = TextEditingController(
      text: AppFormatters.formatNumber(
        line.quantity,
        decimals: true,
      ).replaceAll(',', ''),
    );
    final priceCtrl = TextEditingController(
      text: line.unitPrice.toStringAsFixed(0),
    );
    final discCtrl = TextEditingController(
      text: line.discountAmount.toStringAsFixed(0),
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
                labelText:
                    'Quantity (Avail: ${AppFormatters.formatNumber(line.product.currentStock, decimals: true)} ${line.product.unit})',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Unit Price (Rs)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: discCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Item Discount (Rs)',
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
      final p = double.tryParse(priceCtrl.text.trim()) ?? line.unitPrice;
      final d = double.tryParse(discCtrl.text.trim()) ?? 0;

      if (q <= 0) {
        setState(() => _cart.remove(line));
        return;
      }
      if (q > line.product.currentStock) {
        _showSnack(
          'Cannot exceed available stock (${line.product.currentStock}).',
          isError: true,
        );
        return;
      }
      setState(() {
        line.quantity = q;
        line.unitPrice = p < 0 ? 0 : p;
        line.discountAmount = d < 0 ? 0 : d;
      });
    }
  }

  Future<void> _editInvoiceDiscount() async {
    final ctrl = TextEditingController(
      text: _invoiceDiscount > 0 ? _invoiceDiscount.toStringAsFixed(0) : '',
    );
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Invoice Discount'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Discount Amount (Rs)',
            hintText: '0',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () {
              final val = double.tryParse(ctrl.text.trim()) ?? 0;
              Navigator.pop(ctx, val);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _invoiceDiscount = result.clamp(0.0, _netAfterItemDiscounts);
      });
    }
  }

  Future<void> _saveSale() async {
    if (_cart.isEmpty) {
      _showSnack('Please add at least one product.', isError: true);
      return;
    }
    if (_dueAmount > 0.01 && _selectedCustomer == null) {
      _showSnack(
        'Please select a customer for Credit or Partial payment.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final saleItems = _cart
          .map(
            (line) => SaleItem(
              productId: line.product.id!,
              productName: line.product.name,
              unit: line.product.unit,
              quantity: line.quantity,
              unitPrice: line.unitPrice,
              discountAmount: line.discountAmount,
              totalPrice: line.lineTotal,
            ),
          )
          .toList();

      final savedSale = await _saleRepo.createSale(
        customerId: _selectedCustomer?.id,
        customerName: _selectedCustomer?.name ?? 'Walk-in Customer',
        items: saleItems,
        invoiceDiscount: _invoiceDiscount,
        paidAmount: _paidAmount,
        paymentType: _paymentType,
        notes: _notesController.text,
      );

      if (!mounted) return;
      await Future.wait([
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<CustomerProvider>().loadCustomers(),
      ]);

      if (!mounted) return;
      await _showSaleSuccessDialog(savedSale);
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Bad state: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSaleSuccessDialog(Sale sale) async {
    final settings = context.read<SettingsProvider>().settings;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(
                color: AppColors.emeraldSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: AppColors.emerald,
                size: 34,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sale Completed!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${sale.invoiceNumber} • ${AppFormatters.formatCurrency(sale.totalAmount, symbol: settings.currencySymbol)}',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: AppColors.emerald),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => InvoicePreviewScreen(saleId: sale.id!),
                  ),
                );
              },
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('View Invoice'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final bytes = await PdfGenerator.generateInvoicePdf(
                        sale: sale,
                        settings: settings,
                        customer: _selectedCustomer,
                      );
                      await PdfGenerator.printPdf(bytes, sale.invoiceNumber);
                    },
                    icon: const Icon(Icons.print_outlined, size: 17),
                    label: const Text('Print'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final bytes = await PdfGenerator.generateInvoicePdf(
                        sale: sale,
                        settings: settings,
                        customer: _selectedCustomer,
                      );
                      await PdfGenerator.sharePdf(
                        bytes,
                        '${sale.invoiceNumber}.pdf',
                      );
                    },
                    icon: const Icon(Icons.share_outlined, size: 17),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  _cart.clear();
                  _selectedCustomer = null;
                  _paymentType = 'CASH';
                  _invoiceDiscount = 0;
                  _paidController.clear();
                  _notesController.clear();
                });
              },
              child: const Text('Create Another Sale'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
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
        title: const Text('New Sale'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.shopping_cart_outlined, size: 24),
                  if (_cart.isNotEmpty)
                    Positioned(
                      right: -6,
                      top: -6,
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: AppColors.emerald,
                        child: Text(
                          '${_cart.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                // Product Search + Barcode Scanner
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Search product by name, SKU...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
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
                        tooltip: 'Scan Barcode',
                        onPressed: _scanBarcode,
                      ),
                    ),
                  ],
                ),

                // Quick Pick Search Results
                if (filteredProducts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: filteredProducts.map((p) {
                        return ListTile(
                          dense: true,
                          title: Text(p.name),
                          subtitle: Text(
                            'Stock: ${AppFormatters.formatNumber(p.currentStock, decimals: true)} ${p.unit}',
                          ),
                          trailing: Text(
                            AppFormatters.formatCurrency(
                              p.salePrice,
                              symbol: symbol,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.emerald,
                            ),
                          ),
                          onTap: () => _addProductToCart(p),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Customer Selector Card
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: _pickCustomer,
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: AppColors.emeraldSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          color: AppColors.emerald,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedCustomer?.name ?? 'Walk-in Customer',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              _selectedCustomer == null
                                  ? 'Tap to select or add customer'
                                  : 'Balance: ${AppFormatters.formatCurrency(_selectedCustomer!.currentBalance, symbol: symbol)}',
                              style: Theme.of(context).textTheme.bodySmall,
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

                // Browse All Products Button if Cart Empty
                if (_cart.isEmpty)
                  EmptyState(
                    icon: Icons.add_shopping_cart_rounded,
                    title: 'Cart is empty',
                    subtitle:
                        'Search a product, scan barcode, or browse catalog.',
                    actionLabel: 'Browse Products',
                    onAction: () => _openProductCatalogSheet(products, symbol),
                  )
                else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cart Items (${_cart.length})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _openProductCatalogSheet(products, symbol),
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Add Item'),
                      ),
                    ],
                  ),
                  ..._cart.map((line) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(10),
                        onTap: () => _editCartLine(line),
                        child: Row(
                          children: [
                            _ProductThumb(imagePath: line.product.imagePath),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${AppFormatters.formatCurrency(line.unitPrice, symbol: symbol)} / ${line.product.unit}'
                                    '${line.discountAmount > 0 ? ' • Disc ${AppFormatters.formatCurrency(line.discountAmount, symbol: symbol)}' : ''}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _StepButton(
                                  icon: Icons.remove,
                                  onTap: () {
                                    setState(() {
                                      if (line.quantity > 1) {
                                        line.quantity -= 1;
                                      } else {
                                        _cart.remove(line);
                                      }
                                    });
                                  },
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    AppFormatters.formatNumber(
                                      line.quantity,
                                      decimals: true,
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                                _StepButton(
                                  icon: Icons.add,
                                  filled: true,
                                  onTap: () {
                                    if (line.quantity + 1 >
                                        line.product.currentStock) {
                                      _showSnack(
                                        'Max stock reached (${line.product.currentStock}).',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    setState(() => line.quantity += 1);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],

                if (_cart.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  // Payment Type Selector
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment Method',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _PayTypeChip(
                              label: 'Cash',
                              selected: _paymentType == 'CASH',
                              onTap: () =>
                                  setState(() => _paymentType = 'CASH'),
                            ),
                            const SizedBox(width: 8),
                            _PayTypeChip(
                              label: 'Partial',
                              selected: _paymentType == 'PARTIAL',
                              onTap: () {
                                if (_selectedCustomer == null) {
                                  _showSnack(
                                    'Select a customer first for Partial payment.',
                                    isError: true,
                                  );
                                  _pickCustomer();
                                  return;
                                }
                                setState(() => _paymentType = 'PARTIAL');
                              },
                            ),
                            const SizedBox(width: 8),
                            _PayTypeChip(
                              label: 'Credit',
                              selected: _paymentType == 'CREDIT',
                              onTap: () {
                                if (_selectedCustomer == null) {
                                  _showSnack(
                                    'Select a customer first for Credit (Udhaar).',
                                    isError: true,
                                  );
                                  _pickCustomer();
                                  return;
                                }
                                setState(() => _paymentType = 'CREDIT');
                              },
                            ),
                          ],
                        ),
                        if (_paymentType == 'PARTIAL') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _paidController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Paid Amount ($symbol)',
                              hintText: 'Enter amount received now',
                              suffixText:
                                  'Due: ${AppFormatters.formatCurrency(_dueAmount, symbol: symbol)}',
                            ),
                          ),
                        ],
                        if (_paymentType == 'CREDIT') ...[
                          const SizedBox(height: 10),
                          Text(
                            'Full amount (${AppFormatters.formatCurrency(_grandTotal, symbol: symbol)}) will be added to ${_selectedCustomer?.name ?? 'customer'} Udhaar.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.warningAmberDark,
                              fontWeight: FontWeight.w600,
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

          // Sticky Bottom Totals + Save Sale Bar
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
                  _TotalRow(
                    label: 'Subtotal',
                    value: AppFormatters.formatCurrency(
                      _subtotal,
                      symbol: symbol,
                    ),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: _cart.isEmpty ? null : _editInvoiceDiscount,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Discount',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                AppFormatters.formatCurrency(
                                  _itemDiscounts + _invoiceDiscount,
                                  symbol: symbol,
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.emerald,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.edit_outlined,
                                size: 14,
                                color: AppColors.emerald,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total',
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
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _saveSale,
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
                    label: Text(_saving ? 'Saving...' : 'Save Sale'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductCatalogSheet(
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
                          leading: _ProductThumb(imagePath: p.imagePath),
                          title: Text(p.name),
                          subtitle: Text(
                            'Stock: ${AppFormatters.formatNumber(p.currentStock, decimals: true)} ${p.unit}',
                            style: TextStyle(
                              color: p.currentStock <= 0
                                  ? AppColors.alertRed
                                  : AppColors.textSecondary,
                            ),
                          ),
                          trailing: Text(
                            AppFormatters.formatCurrency(
                              p.salePrice,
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

class _BarcodeScannerPage extends StatefulWidget {
  const _BarcodeScannerPage();

  @override
  State<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<_BarcodeScannerPage> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Product Barcode')),
      body: MobileScanner(
        onDetect: (BarcodeCapture capture) {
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

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    if (imagePath != null &&
        imagePath!.isNotEmpty &&
        File(imagePath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(imagePath!),
          width: 40,
          height: 40,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: const Icon(
        Icons.inventory_2_outlined,
        size: 20,
        color: AppColors.textMuted,
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: filled ? AppColors.emerald : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(6),
          border: filled ? null : Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          size: 16,
          color: filled ? Colors.white : AppColors.primaryNavy,
        ),
      ),
    );
  }
}

class _PayTypeChip extends StatelessWidget {
  const _PayTypeChip({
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

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
