import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/product_model.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';

class AddEditProductScreen extends StatefulWidget {
  const AddEditProductScreen({super.key, this.product});

  final ProductModel? product;

  @override
  State<AddEditProductScreen> createState() => _AddEditProductScreenState();
}

class _AddEditProductScreenState extends State<AddEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _purchasePriceCtrl = TextEditingController();
  final _salePriceCtrl = TextEditingController();
  final _openingStockCtrl = TextEditingController();
  final _minAlertCtrl = TextEditingController();

  int? _categoryId;
  String _unit = 'pcs';
  String? _imagePath;
  bool _saving = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _nameCtrl.text = p.name;
      _skuCtrl.text = p.sku;
      _barcodeCtrl.text = p.barcode ?? '';
      _purchasePriceCtrl.text = p.purchasePrice.toStringAsFixed(0);
      _salePriceCtrl.text = p.salePrice.toStringAsFixed(0);
      _openingStockCtrl.text = p.currentStock.toStringAsFixed(0);
      _minAlertCtrl.text = p.minStockAlert.toStringAsFixed(0);
      _categoryId = p.categoryId;
      _unit = p.unit;
      _imagePath = p.imagePath;
    } else {
      _minAlertCtrl.text = '5';
      _openingStockCtrl.text = '0';
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final provider = context.read<ProductProvider>();
        await provider.loadInventory();
        final sku = await provider.generateUniqueSku();
        if (mounted) {
          setState(() {
            _skuCtrl.text = sku;
            if (_categoryId == null && provider.categories.isNotEmpty) {
              _categoryId = provider.categories.first.id;
            }
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _purchasePriceCtrl.dispose();
    _salePriceCtrl.dispose();
    _openingStockCtrl.dispose();
    _minAlertCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 80);
    if (picked != null && mounted) {
      setState(() => _imagePath = picked.path);
    }
  }

  void _showImagePickerSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            if (_imagePath != null)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.alertRed,
                ),
                title: const Text('Remove Photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _imagePath = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _ProductBarcodeScanPage()),
    );
    if (code != null && mounted) {
      setState(() => _barcodeCtrl.text = code);
    }
  }

  void _generateBarcode() {
    final rand = Random();
    final digits = List.generate(12, (_) => rand.nextInt(10)).join();
    setState(() => _barcodeCtrl.text = '896$digits'.substring(0, 13));
  }

  Future<void> _addCategoryDialog() async {
    final ctrl = TextEditingController();
    final createdName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Category'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (createdName != null && createdName.isNotEmpty && mounted) {
      final cat = await context.read<ProductProvider>().addCategory(
        createdName,
      );
      if (cat != null && mounted) {
        setState(() => _categoryId = cat.id);
      }
    }
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final now = DateTime.now().toIso8601String();
    final purchasePrice = double.tryParse(_purchasePriceCtrl.text.trim()) ?? 0;
    final salePrice = double.tryParse(_salePriceCtrl.text.trim()) ?? 0;
    final openingStock = double.tryParse(_openingStockCtrl.text.trim()) ?? 0;
    final minAlert = double.tryParse(_minAlertCtrl.text.trim()) ?? 5;

    final model = ProductModel(
      id: widget.product?.id,
      categoryId: _categoryId,
      name: _nameCtrl.text.trim(),
      sku: _skuCtrl.text.trim(),
      barcode: _barcodeCtrl.text.trim().isEmpty
          ? null
          : _barcodeCtrl.text.trim(),
      unit: _unit,
      imagePath: _imagePath,
      purchasePrice: purchasePrice,
      avgCostPrice: _isEditing
          ? (widget.product!.avgCostPrice > 0
                ? widget.product!.avgCostPrice
                : purchasePrice)
          : purchasePrice,
      salePrice: salePrice,
      currentStock: _isEditing ? widget.product!.currentStock : openingStock,
      minStockAlert: minAlert,
      damagedStock: widget.product?.damagedStock ?? 0,
      isActive: true,
      createdAt: widget.product?.createdAt ?? now,
      updatedAt: now,
    );

    final provider = context.read<ProductProvider>();
    final saved = await provider.saveProduct(model);
    if (!mounted) return;

    if (saved != null) {
      await context.read<DashboardProvider>().loadDashboard();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing ? 'Product updated!' : 'Product added to inventory!',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
      Navigator.of(context).pop(saved);
    } else {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Unable to save product.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final symbol = context.watch<SettingsProvider>().currencySymbol;
    final val = provider.valuation;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Product' : 'Add New Product'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Photo Picker Box
            GestureDetector(
              onTap: _showImagePickerSheet,
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: AppColors.border),
                ),
                child: _imagePath != null && File(_imagePath!).existsSync()
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusLg,
                            ),
                            child: Image.file(
                              File(_imagePath!),
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.emerald,
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        children: [
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 30,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Add Product Photo',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const Text(
                                  'JPG, PNG up to 5MB',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.emerald,
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),

            if (val != null) ...[
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Products',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '${val.totalProducts}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Stock Value',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            AppFormatters.formatCurrency(
                              val.totalCostValue,
                              symbol: symbol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],

            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Product Name *',
                hintText: 'e.g. Basmati Rice 5kg',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter product name' : null,
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: provider.categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: provider.categories
                        .map(
                          (c) => DropdownMenuItem<int?>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _addCategoryDialog,
                  icon: const Icon(Icons.add),
                  tooltip: 'Add Category',
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _skuCtrl,
                    decoration: const InputDecoration(labelText: 'SKU *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'SKU required' : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: AppConstants.productUnits.contains(_unit)
                        ? _unit
                        : 'pcs',
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: AppConstants.productUnits
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _unit = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _barcodeCtrl,
              decoration: InputDecoration(
                labelText: 'Barcode (Optional)',
                hintText: 'Scan or enter barcode',
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.auto_awesome, size: 19),
                      tooltip: 'Generate',
                      onPressed: _generateBarcode,
                    ),
                    IconButton(
                      icon: const Icon(Icons.qr_code_scanner, size: 20),
                      tooltip: 'Scan',
                      onPressed: _scanBarcode,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _purchasePriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Purchase Price ($symbol) *',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v?.trim() ?? '');
                      if (n == null || n < 0) return 'Invalid price';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _salePriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Sale Price ($symbol) *',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v?.trim() ?? '');
                      if (n == null || n < 0) return 'Invalid price';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _openingStockCtrl,
                    enabled: !_isEditing,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _isEditing ? 'Current Stock' : 'Opening Stock',
                      suffixText: _unit,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _minAlertCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Low Stock Alert',
                      suffixIcon: Icon(Icons.notifications_none, size: 19),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            ElevatedButton.icon(
              onPressed: _saving ? null : _saveProduct,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                _saving
                    ? 'Saving...'
                    : (_isEditing ? 'Update Product' : 'Save Product'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductBarcodeScanPage extends StatefulWidget {
  const _ProductBarcodeScanPage();

  @override
  State<_ProductBarcodeScanPage> createState() =>
      _ProductBarcodeScanPageState();
}

class _ProductBarcodeScanPageState extends State<_ProductBarcodeScanPage> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode')),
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
