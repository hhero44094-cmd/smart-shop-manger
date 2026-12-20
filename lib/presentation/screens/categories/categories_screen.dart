import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/expense_model.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/product_provider.dart';
import '../../widgets/empty_state.dart';

/// Manage product categories and expense categories: add, edit and
/// delete. Deletes are soft (the category leaves the dropdowns; old
/// products/expenses keep their history). A category that is still in
/// use cannot be deleted until its products/expenses are moved — this
/// protects the shop's records. Changes sync to the cloud like all
/// other data.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  final _productRepo = ProductRepository();
  final _expenseRepo = ExpenseRepository();

  late final TabController _tabs;
  List<CategoryModel> _productCategories = [];
  List<ExpenseCategory> _expenseCategories = [];
  Map<int, int> _productCounts = {};
  Map<int, int> _expenseCounts = {};
  bool _loading = true;

  static const _palette = [
    '#16A36A',
    '#2563EB',
    '#7C3AED',
    '#E05252',
    '#F59E0B',
    '#0EA5A4',
    '#DB2777',
    '#64748B',
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final products = await _productRepo.getCategories();
    final expenses = await _expenseRepo.getExpenseCategories();
    final productCounts = <int, int>{};
    for (final c in products) {
      if (c.id != null) {
        productCounts[c.id!] = await _productRepo.countProductsInCategory(
          c.id!,
        );
      }
    }
    final expenseCounts = <int, int>{};
    for (final c in expenses) {
      if (c.id != null) {
        expenseCounts[c.id!] = await _expenseRepo.countExpensesInCategory(
          c.id!,
        );
      }
    }
    if (!mounted) return;
    setState(() {
      _productCategories = products;
      _expenseCategories = expenses;
      _productCounts = productCounts;
      _expenseCounts = expenseCounts;
      _loading = false;
    });
    // Keep Add Product / Add Expense dropdowns fresh.
    context.read<ProductProvider>().loadInventory();
    context.read<ExpenseProvider>().loadExpenses();
  }

  Color _parseColor(String hex) {
    final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return value == null ? AppColors.emerald : Color(0xFF000000 | value);
  }

  String _toHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.alertRed : AppColors.emerald,
      ),
    );
  }

  Future<void> _addOrEditProductCategory([CategoryModel? existing]) async {
    final result = await _categoryFormDialog(
      title: existing == null ? 'Add Product Category' : 'Edit Category',
      name: existing?.name ?? '',
      nameUr: existing?.nameUr ?? '',
      colorHex: existing?.colorHex ?? _palette.first,
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await _productRepo.createCategory(
          CategoryModel(
            name: result.name,
            nameUr: result.nameUr,
            colorHex: result.colorHex,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
        _message('Category "${result.name}" added.');
      } else {
        await _productRepo.updateCategory(
          existing.copyWith(
            name: result.name,
            nameUr: result.nameUr,
            colorHex: result.colorHex,
          ),
        );
        _message('Category updated.');
      }
      await _load();
    } catch (e) {
      _message(e.toString().replaceFirst('Bad state: ', ''), error: true);
    }
  }

  Future<void> _addOrEditExpenseCategory([ExpenseCategory? existing]) async {
    final result = await _categoryFormDialog(
      title: existing == null ? 'Add Expense Category' : 'Edit Category',
      name: existing?.name ?? '',
      nameUr: existing?.nameUr ?? '',
      colorHex: existing?.colorHex ?? _palette.first,
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await _expenseRepo.createExpenseCategory(
          ExpenseCategory(
            name: result.name,
            nameUr: result.nameUr,
            colorHex: result.colorHex,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
        _message('Expense category "${result.name}" added.');
      } else {
        await _expenseRepo.updateExpenseCategory(
          existing.copyWith(
            name: result.name,
            nameUr: result.nameUr,
            colorHex: result.colorHex,
          ),
        );
        _message('Expense category updated.');
      }
      await _load();
    } catch (e) {
      _message(e.toString().replaceFirst('Bad state: ', ''), error: true);
    }
  }

  Future<({String name, String nameUr, String colorHex})?> _categoryFormDialog({
    required String title,
    required String name,
    required String nameUr,
    required String colorHex,
  }) async {
    final nameCtrl = TextEditingController(text: name);
    final nameUrCtrl = TextEditingController(text: nameUr);
    var selectedColor = colorHex;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Category name',
                  hintText: 'e.g. Grocery',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameUrCtrl,
                decoration: const InputDecoration(
                  labelText: 'Urdu name (optional)',
                  hintText: 'e.g. کریانہ',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Colour',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: _palette.map((hex) {
                  final selected = hex == selectedColor;
                  return InkWell(
                    onTap: () => setDlgState(() => selectedColor = hex),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _parseColor(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? AppColors.primaryNavy
                              : Colors.transparent,
                          width: 2.4,
                        ),
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  );
                }).toList(),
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
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return null;
    return (
      name: nameCtrl.text.trim(),
      nameUr: nameUrCtrl.text.trim(),
      colorHex: _toHex(_parseColor(selectedColor)),
    );
  }

  Future<void> _deleteProductCategory(CategoryModel category) async {
    final count = _productCounts[category.id] ?? 0;
    if (count > 0) {
      await _blockedDialog(
        '"${category.name}" has $count product${count == 1 ? '' : 's'}. '
        'Move those products to another category first (edit each '
        'product), then delete this category. This keeps your stock '
        'records correct.',
      );
      return;
    }
    if (!await _confirmDelete(category.name)) return;
    await _productRepo.deleteCategory(category.id!);
    _message('Category "${category.name}" deleted.');
    await _load();
  }

  Future<void> _deleteExpenseCategory(ExpenseCategory category) async {
    final count = _expenseCounts[category.id] ?? 0;
    if (count > 0) {
      await _blockedDialog(
        '"${category.name}" has $count expense${count == 1 ? '' : 's'}. '
        'Expenses already recorded keep this category, so it cannot be '
        'deleted. You can rename it instead.',
      );
      return;
    }
    if (!await _confirmDelete(category.name)) return;
    await _expenseRepo.deleteExpenseCategory(category.id!);
    _message('Expense category "${category.name}" deleted.');
    await _load();
  }

  Future<void> _blockedDialog(String text) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cannot delete yet'),
        content: Text(text),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete category?'),
        content: Text(
          '"$name" will be removed from the list. '
          'You can add it again later with the same name.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              minimumSize: const Size(90, 40),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Widget _categoryTile({
    required String name,
    required String nameUr,
    required String colorHex,
    required String countLabel,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    final color = _parseColor(colorHex);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.label_rounded, color: color, size: 21),
        ),
        title: Text(
          nameUr.isEmpty ? name : '$name  •  $nameUr',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(countLabel),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Edit',
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.alertRed,
              ),
              tooltip: 'Delete',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Product Categories'),
            Tab(text: 'Expense Categories'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabs.index == 0) {
            _addOrEditProductCategory();
          } else {
            _addOrEditExpenseCategory();
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Category'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                _productCategories.isEmpty
                    ? const EmptyState(
                        icon: Icons.category_outlined,
                        title: 'No product categories',
                        subtitle: 'Tap "Add Category" to create one.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 10, bottom: 90),
                        itemCount: _productCategories.length,
                        itemBuilder: (context, i) {
                          final c = _productCategories[i];
                          final count = _productCounts[c.id] ?? 0;
                          return _categoryTile(
                            name: c.name,
                            nameUr: c.nameUr,
                            colorHex: c.colorHex,
                            countLabel:
                                '$count product${count == 1 ? '' : 's'}',
                            onEdit: () => _addOrEditProductCategory(c),
                            onDelete: () => _deleteProductCategory(c),
                          );
                        },
                      ),
                _expenseCategories.isEmpty
                    ? const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No expense categories',
                        subtitle: 'Tap "Add Category" to create one.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 10, bottom: 90),
                        itemCount: _expenseCategories.length,
                        itemBuilder: (context, i) {
                          final c = _expenseCategories[i];
                          final count = _expenseCounts[c.id] ?? 0;
                          return _categoryTile(
                            name: c.name,
                            nameUr: c.nameUr,
                            colorHex: c.colorHex,
                            countLabel:
                                '$count expense${count == 1 ? '' : 's'}',
                            onEdit: () => _addOrEditExpenseCategory(c),
                            onDelete: () => _deleteExpenseCategory(c),
                          );
                        },
                      ),
              ],
            ),
    );
  }
}
