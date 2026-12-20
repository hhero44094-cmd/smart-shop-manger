import 'package:flutter/foundation.dart';
import '../data/models/category_model.dart';
import '../data/models/product_model.dart';
import '../data/models/stock_movement_model.dart';
import '../data/repositories/product_repository.dart';

class ProductProvider extends ChangeNotifier {
  ProductProvider({ProductRepository? productRepository})
    : _productRepository = productRepository ?? ProductRepository();

  final ProductRepository _productRepository;

  List<ProductModel> _products = [];
  List<CategoryModel> _categories = [];
  List<ProductModel> _needReorderProducts = [];
  InventoryValuationSummary? _valuation;
  bool _isLoading = false;
  String? _errorMessage;

  List<ProductModel> get products => _products;
  List<CategoryModel> get categories => _categories;
  List<ProductModel> get needReorderProducts => _needReorderProducts;
  InventoryValuationSummary? get valuation => _valuation;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadInventory({
    String? searchQuery,
    int? categoryId,
    bool lowStockOnly = false,
    bool outOfStockOnly = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _categories = await _productRepository.getCategories();
      _products = await _productRepository.getProducts(
        searchQuery: searchQuery,
        categoryId: categoryId,
        lowStockOnly: lowStockOnly,
        outOfStockOnly: outOfStockOnly,
      );
      _needReorderProducts = await _productRepository.getNeedReorderProducts();
      _valuation = await _productRepository.getInventoryValuation();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ProductModel?> getProductById(int id) async {
    return await _productRepository.getProductById(id);
  }

  Future<ProductModel?> getProductByBarcode(String barcode) async {
    return await _productRepository.getProductByBarcode(barcode);
  }

  Future<String> generateUniqueSku() async {
    return await _productRepository.generateUniqueSku();
  }

  Future<ProductModel?> saveProduct(ProductModel product) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final ProductModel saved = product.id == null
          ? await _productRepository.createProduct(product)
          : await _productRepository.updateProduct(product);
      await loadInventory();
      return saved;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CategoryModel?> addCategory(String name, {String nameUr = ''}) async {
    try {
      final now = DateTime.now().toIso8601String();
      final created = await _productRepository.createCategory(
        CategoryModel(name: name, nameUr: nameUr, createdAt: now),
      );
      _categories = await _productRepository.getCategories();
      notifyListeners();
      return created;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<bool> adjustStock({
    required int productId,
    required double quantityDelta,
    required String movementType,
    String notes = '',
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _productRepository.adjustStock(
        productId: productId,
        quantityDelta: quantityDelta,
        movementType: movementType,
        notes: notes,
      );
      await loadInventory();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<StockMovement>> getProductMovements(int productId) async {
    return await _productRepository.getStockMovements(productId);
  }

  Future<void> deactivateProduct(int productId) async {
    await _productRepository.deactivateProduct(productId);
    await loadInventory();
  }

  void reset() {
    _products = [];
    _categories = [];
    _needReorderProducts = [];
    _valuation = null;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
