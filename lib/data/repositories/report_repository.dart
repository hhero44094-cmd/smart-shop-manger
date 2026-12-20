import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../database/database_helper.dart';
import '../models/product_model.dart';
import '../models/purchase_model.dart';
import '../models/sale_model.dart';
import '../models/stock_movement_model.dart';
import 'dashboard_repository.dart';
import 'product_repository.dart';

class CustomerSalesStat {
  final int? customerId;
  final String customerName;
  final int orderCount;
  final double totalAmount;
  final double dueAmount;
  const CustomerSalesStat({
    this.customerId,
    required this.customerName,
    required this.orderCount,
    required this.totalAmount,
    required this.dueAmount,
  });
}

class SalesReportData {
  final DateTime startDate;
  final DateTime endDate;
  final double grossSales;
  final double salesReturns;
  final double netSales;
  final int totalOrders;
  final double averageOrderValue;
  final double cashCollected;
  final double creditDue;
  final double totalCost;
  final double grossProfit;
  final List<DailyChartPoint> dailySeries;
  final List<TopProductStat> topProducts;
  final List<CustomerSalesStat> topCustomers;
  final List<Sale> sales;
  const SalesReportData({
    required this.startDate,
    required this.endDate,
    required this.grossSales,
    required this.salesReturns,
    required this.netSales,
    required this.totalOrders,
    required this.averageOrderValue,
    required this.cashCollected,
    required this.creditDue,
    required this.totalCost,
    required this.grossProfit,
    required this.dailySeries,
    required this.topProducts,
    required this.topCustomers,
    required this.sales,
  });
}

class SupplierPurchaseStat {
  final int supplierId;
  final String supplierName;
  final int orderCount;
  final double totalAmount;
  final double dueAmount;
  const SupplierPurchaseStat({
    required this.supplierId,
    required this.supplierName,
    required this.orderCount,
    required this.totalAmount,
    required this.dueAmount,
  });
}

class PurchaseReportData {
  final DateTime startDate;
  final DateTime endDate;
  final double grossPurchases;
  final double purchaseReturns;
  final double netPurchases;
  final int totalOrders;
  final double paidAmount;
  final double creditDue;
  final List<SupplierPurchaseStat> topSuppliers;
  final List<Purchase> purchases;
  const PurchaseReportData({
    required this.startDate,
    required this.endDate,
    required this.grossPurchases,
    required this.purchaseReturns,
    required this.netPurchases,
    required this.totalOrders,
    required this.paidAmount,
    required this.creditDue,
    required this.topSuppliers,
    required this.purchases,
  });
}

class StockReportData {
  final InventoryValuationSummary valuation;
  final List<ProductModel> allProducts;
  final List<ProductModel> lowStockProducts;
  final List<ProductModel> outOfStockProducts;
  final List<StockMovement> recentMovements;
  const StockReportData({
    required this.valuation,
    required this.allProducts,
    required this.lowStockProducts,
    required this.outOfStockProducts,
    required this.recentMovements,
  });
}

class MonthlyProfitPoint {
  final String label;
  final double netProfit;
  final double netSales;
  const MonthlyProfitPoint({
    required this.label,
    required this.netProfit,
    required this.netSales,
  });
}

class ProfitAndLossData {
  final DateTime startDate;
  final DateTime endDate;
  final double grossSales;
  final double salesReturns;
  final double netSales;
  final double costOfGoodsSold;
  final double grossProfit;
  final double totalExpenses;
  final double netProfit;
  final double grossMarginPercent;
  final double expenseRatioPercent;
  final double netMarginPercent;
  final double previousNetProfit;
  final double netProfitChangePercent;
  final List<ExpenseSliceStat> expenseBreakdown;
  final List<MonthlyProfitPoint> profitTrend;
  const ProfitAndLossData({
    required this.startDate,
    required this.endDate,
    required this.grossSales,
    required this.salesReturns,
    required this.netSales,
    required this.costOfGoodsSold,
    required this.grossProfit,
    required this.totalExpenses,
    required this.netProfit,
    required this.grossMarginPercent,
    required this.expenseRatioPercent,
    required this.netMarginPercent,
    required this.previousNetProfit,
    required this.netProfitChangePercent,
    required this.expenseBreakdown,
    required this.profitTrend,
  });
}

class ReportRepository {
  ReportRepository({
    DatabaseHelper? dbHelper,
    ProductRepository? productRepository,
    DashboardRepository? dashboardRepository,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       _productRepository = productRepository ?? ProductRepository(),
       _dashboardRepository = dashboardRepository ?? DashboardRepository();
  final DatabaseHelper _dbHelper;
  final ProductRepository _productRepository;
  final DashboardRepository _dashboardRepository;

  (DateTime, DateTime) _range(DateTime s, DateTime e) => (
    DateTime(s.year, s.month, s.day),
    DateTime(e.year, e.month, e.day, 23, 59, 59, 999),
  );

  Future<SalesReportData> getSalesReport(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await _dbHelper.database;
    final (start, end) = _range(startDate, endDate);
    final startIso = start.toIso8601String();
    final endIso = end.toIso8601String();
    final sum = await db.rawQuery(
      'SELECT COUNT(*) AS total_orders, COALESCE(SUM(total_amount),0) AS gross_sales, '
      'COALESCE(SUM(paid_amount),0) AS cash_collected, COALESCE(SUM(due_amount),0) AS credit_due, '
      'COALESCE(SUM(total_cost),0) AS sales_cost FROM sales '
      'WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [startIso, endIso],
    );
    final ret = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) AS return_amount FROM sale_returns WHERE return_date >= ? AND return_date <= ?',
      [startIso, endIso],
    );
    final retCost = await db.rawQuery(
      'SELECT COALESCE(SUM(sri.quantity * sri.cost_price),0) AS return_cost FROM sale_return_items sri '
      'INNER JOIN sale_returns sr ON sri.sale_return_id = sr.id WHERE sr.return_date >= ? AND sr.return_date <= ?',
      [startIso, endIso],
    );
    final totalOrders = (sum.first['total_orders'] as int?) ?? 0;
    final grossSales = ((sum.first['gross_sales'] as num?) ?? 0).toDouble();
    final salesReturns = ((ret.first['return_amount'] as num?) ?? 0).toDouble();
    final netSales = grossSales - salesReturns;
    final netCost =
        ((sum.first['sales_cost'] as num?) ?? 0).toDouble() -
        ((retCost.first['return_cost'] as num?) ?? 0).toDouble();
    final salesRows = await db.query(
      'sales',
      where: 'is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      whereArgs: [startIso, endIso],
      orderBy: 'sale_date DESC, id DESC',
    );
    final custRows = await db.rawQuery(
      'SELECT customer_id, customer_name, COUNT(*) AS order_count, '
      'COALESCE(SUM(total_amount),0) AS total_amount, COALESCE(SUM(due_amount),0) AS due_amount '
      'FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ? '
      'GROUP BY customer_id, customer_name ORDER BY total_amount DESC LIMIT 10',
      [startIso, endIso],
    );
    final dailyRows = await db.rawQuery(
      'SELECT SUBSTR(sale_date,1,10) AS day_key, COALESCE(SUM(total_amount),0) AS total_sales, '
      'COALESCE(SUM(total_amount - total_cost),0) AS total_profit FROM sales '
      'WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ? GROUP BY day_key ORDER BY day_key ASC',
      [startIso, endIso],
    );
    return SalesReportData(
      startDate: start,
      endDate: end,
      grossSales: grossSales,
      salesReturns: salesReturns,
      netSales: netSales,
      totalOrders: totalOrders,
      averageOrderValue: totalOrders > 0 ? netSales / totalOrders : 0.0,
      cashCollected: ((sum.first['cash_collected'] as num?) ?? 0).toDouble(),
      creditDue: ((sum.first['credit_due'] as num?) ?? 0).toDouble(),
      totalCost: netCost,
      grossProfit: netSales - netCost,
      dailySeries: dailyRows.map((r) {
        final dt = DateTime.tryParse((r['day_key'] as String?) ?? '') ?? start;
        return DailyChartPoint(
          date: dt,
          label: DateFormat('dd MMM').format(dt),
          sales: ((r['total_sales'] as num?) ?? 0).toDouble(),
          profit: ((r['total_profit'] as num?) ?? 0).toDouble(),
        );
      }).toList(),
      topProducts: await _dashboardRepository.getTopSellingProducts(
        startDate: start,
        endDate: end,
        limit: 10,
      ),
      topCustomers: custRows
          .map(
            (r) => CustomerSalesStat(
              customerId: r['customer_id'] as int?,
              customerName:
                  (r['customer_name'] as String?) ?? 'Walk-in Customer',
              orderCount: (r['order_count'] as int?) ?? 0,
              totalAmount: ((r['total_amount'] as num?) ?? 0).toDouble(),
              dueAmount: ((r['due_amount'] as num?) ?? 0).toDouble(),
            ),
          )
          .toList(),
      sales: salesRows.map((r) => Sale.fromMap(r)).toList(),
    );
  }

  Future<PurchaseReportData> getPurchaseReport(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await _dbHelper.database;
    final (start, end) = _range(startDate, endDate);
    final startIso = start.toIso8601String();
    final endIso = end.toIso8601String();
    final sum = await db.rawQuery(
      'SELECT COUNT(*) AS total_orders, COALESCE(SUM(total_amount),0) AS gross_purchases, '
      'COALESCE(SUM(paid_amount),0) AS paid_amount, COALESCE(SUM(due_amount),0) AS credit_due '
      'FROM purchases WHERE is_void = 0 AND purchase_date >= ? AND purchase_date <= ?',
      [startIso, endIso],
    );
    final ret = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) AS return_amount FROM purchase_returns WHERE return_date >= ? AND return_date <= ?',
      [startIso, endIso],
    );
    final gross = ((sum.first['gross_purchases'] as num?) ?? 0).toDouble();
    final returns = ((ret.first['return_amount'] as num?) ?? 0).toDouble();
    final rows = await db.query(
      'purchases',
      where: 'is_void = 0 AND purchase_date >= ? AND purchase_date <= ?',
      whereArgs: [startIso, endIso],
      orderBy: 'purchase_date DESC, id DESC',
    );
    final suppRows = await db.rawQuery(
      'SELECT supplier_id, supplier_name, COUNT(*) AS order_count, '
      'COALESCE(SUM(total_amount),0) AS total_amount, COALESCE(SUM(due_amount),0) AS due_amount '
      'FROM purchases WHERE is_void = 0 AND purchase_date >= ? AND purchase_date <= ? '
      'GROUP BY supplier_id, supplier_name ORDER BY total_amount DESC LIMIT 10',
      [startIso, endIso],
    );
    return PurchaseReportData(
      startDate: start,
      endDate: end,
      grossPurchases: gross,
      purchaseReturns: returns,
      netPurchases: gross - returns,
      totalOrders: (sum.first['total_orders'] as int?) ?? 0,
      paidAmount: ((sum.first['paid_amount'] as num?) ?? 0).toDouble(),
      creditDue: ((sum.first['credit_due'] as num?) ?? 0).toDouble(),
      topSuppliers: suppRows
          .map(
            (r) => SupplierPurchaseStat(
              supplierId: (r['supplier_id'] as int?) ?? 0,
              supplierName: (r['supplier_name'] as String?) ?? '',
              orderCount: (r['order_count'] as int?) ?? 0,
              totalAmount: ((r['total_amount'] as num?) ?? 0).toDouble(),
              dueAmount: ((r['due_amount'] as num?) ?? 0).toDouble(),
            ),
          )
          .toList(),
      purchases: rows.map((r) => Purchase.fromMap(r)).toList(),
    );
  }

  Future<StockReportData> getStockReport() async {
    return StockReportData(
      valuation: await _productRepository.getInventoryValuation(),
      allProducts: await _productRepository.getProducts(),
      lowStockProducts: await _productRepository.getLowStockProducts(),
      outOfStockProducts: await _productRepository.getOutOfStockProducts(),
      recentMovements: await _productRepository.getAllStockMovements(
        limit: 100,
      ),
    );
  }

  Future<ProfitAndLossData> getProfitAndLoss(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final (start, end) = _range(startDate, endDate);
    final current = await _pnl(start, end);
    final days = end.difference(start).inDays + 1;
    final prevEnd = start.subtract(const Duration(milliseconds: 1));
    final prevStart = DateTime(
      prevEnd.year,
      prevEnd.month,
      prevEnd.day,
    ).subtract(Duration(days: days - 1));
    final previous = await _pnl(prevStart, prevEnd);
    final prevNet = previous['netProfit']!;
    final curNet = current['netProfit']!;
    final change = prevNet.abs() > 0.01
        ? ((curNet - prevNet) / prevNet.abs()) * 100
        : (curNet > 0 ? 100.0 : 0.0);
    final db = await _dbHelper.database;
    final expRows = await db.rawQuery(
      'SELECT ec.name AS category_name, ec.color_hex, COALESCE(SUM(e.amount),0) AS total_amount '
      'FROM expenses e INNER JOIN expense_categories ec ON e.expense_category_id = ec.id '
      'WHERE e.is_void = 0 AND e.expense_date >= ? AND e.expense_date <= ? '
      'GROUP BY ec.id HAVING total_amount > 0 ORDER BY total_amount DESC',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final totalExpenses = current['totalExpenses']!;
    final trend = <MonthlyProfitPoint>[];
    for (var i = 5; i >= 0; i--) {
      final mStart = DateTime(end.year, end.month - i, 1);
      final mEnd = DateTime(mStart.year, mStart.month + 1, 0, 23, 59, 59, 999);
      final stats = await _pnl(mStart, mEnd);
      trend.add(
        MonthlyProfitPoint(
          label: DateFormat('MMM').format(mStart),
          netProfit: stats['netProfit']!,
          netSales: stats['netSales']!,
        ),
      );
    }
    final netSales = current['netSales']!;
    final grossProfit = current['grossProfit']!;
    return ProfitAndLossData(
      startDate: start,
      endDate: end,
      grossSales: current['grossSales']!,
      salesReturns: current['salesReturns']!,
      netSales: netSales,
      costOfGoodsSold: current['cogs']!,
      grossProfit: grossProfit,
      totalExpenses: totalExpenses,
      netProfit: curNet,
      grossMarginPercent: netSales > 0 ? (grossProfit / netSales) * 100 : 0.0,
      expenseRatioPercent: netSales > 0
          ? (totalExpenses / netSales) * 100
          : 0.0,
      netMarginPercent: netSales > 0 ? (curNet / netSales) * 100 : 0.0,
      previousNetProfit: prevNet,
      netProfitChangePercent: change,
      expenseBreakdown: expRows.map((r) {
        final amount = ((r['total_amount'] as num?) ?? 0).toDouble();
        return ExpenseSliceStat(
          categoryName: (r['category_name'] as String?) ?? '',
          colorHex: (r['color_hex'] as String?) ?? '#16A36A',
          amount: amount,
          percentage: totalExpenses > 0 ? (amount / totalExpenses) * 100 : 0.0,
        );
      }).toList(),
      profitTrend: trend,
    );
  }

  Future<Map<String, double>> _pnl(DateTime start, DateTime end) async {
    final db = await _dbHelper.database;
    final s = start.toIso8601String();
    final e = end.toIso8601String();
    Future<double> q(String sql) async {
      final rows = await db.rawQuery(sql, [s, e]);
      return ((rows.first.values.first as num?) ?? 0).toDouble();
    }

    final grossSales = await q(
      'SELECT COALESCE(SUM(total_amount),0) FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
    );
    final salesCost = await q(
      'SELECT COALESCE(SUM(total_cost),0) FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
    );
    final salesReturns = await q(
      'SELECT COALESCE(SUM(total_amount),0) FROM sale_returns WHERE return_date >= ? AND return_date <= ?',
    );
    final returnCost = await q(
      'SELECT COALESCE(SUM(sri.quantity * sri.cost_price),0) FROM sale_return_items sri INNER JOIN sale_returns sr ON sri.sale_return_id = sr.id WHERE sr.return_date >= ? AND sr.return_date <= ?',
    );
    final totalExpenses = await q(
      'SELECT COALESCE(SUM(amount),0) FROM expenses WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ?',
    );
    final netSales = grossSales - salesReturns;
    final cogs = salesCost - returnCost;
    final grossProfit = netSales - cogs;
    return {
      'grossSales': grossSales,
      'salesReturns': salesReturns,
      'netSales': netSales,
      'cogs': cogs,
      'grossProfit': grossProfit,
      'totalExpenses': totalExpenses,
      'netProfit': grossProfit - totalExpenses,
    };
  }

  Future<String> exportSalesCsv(DateTime startDate, DateTime endDate) async {
    final report = await getSalesReport(startDate, endDate);
    final rows = <List<dynamic>>[
      [
        'Invoice Number',
        'Date',
        'Customer',
        'Subtotal',
        'Discount',
        'Total Amount',
        'Cost',
        'Gross Profit',
        'Paid Amount',
        'Due Amount',
        'Payment Status',
      ],
      ...report.sales.map(
        (s) => [
          s.invoiceNumber,
          s.saleDate,
          s.customerName,
          s.subtotal.toStringAsFixed(2),
          s.totalDiscount.toStringAsFixed(2),
          s.totalAmount.toStringAsFixed(2),
          s.totalCost.toStringAsFixed(2),
          s.grossProfit.toStringAsFixed(2),
          s.paidAmount.toStringAsFixed(2),
          s.dueAmount.toStringAsFixed(2),
          s.paymentStatus,
        ],
      ),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  Future<String> exportPurchasesCsv(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final report = await getPurchaseReport(startDate, endDate);
    final rows = <List<dynamic>>[
      [
        'Purchase Number',
        'Date',
        'Supplier',
        'Subtotal',
        'Discount',
        'Total Amount',
        'Paid Amount',
        'Due Amount',
        'Status',
      ],
      ...report.purchases.map(
        (pr) => [
          pr.purchaseNumber,
          pr.purchaseDate,
          pr.supplierName,
          pr.subtotal.toStringAsFixed(2),
          pr.discountAmount.toStringAsFixed(2),
          pr.totalAmount.toStringAsFixed(2),
          pr.paidAmount.toStringAsFixed(2),
          pr.dueAmount.toStringAsFixed(2),
          pr.paymentStatus,
        ],
      ),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  Future<String> exportStockCsv() async {
    final products = await _productRepository.getProducts();
    final rows = <List<dynamic>>[
      [
        'SKU',
        'Barcode',
        'Product Name',
        'Category',
        'Unit',
        'Current Stock',
        'Min Alert',
        'Purchase Price',
        'Weighted Avg Cost',
        'Sale Price',
        'Stock Value',
      ],
      ...products.map(
        (prod) => [
          prod.sku,
          prod.barcode ?? '',
          prod.name,
          prod.categoryName ?? 'Uncategorized',
          prod.unit,
          prod.currentStock.toStringAsFixed(2),
          prod.minStockAlert.toStringAsFixed(2),
          prod.purchasePrice.toStringAsFixed(2),
          prod.avgCostPrice.toStringAsFixed(2),
          prod.salePrice.toStringAsFixed(2),
          prod.stockValue.toStringAsFixed(2),
        ],
      ),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  Future<String> exportCustomersCsv() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'customers',
      where: 'is_active = 1',
      orderBy: 'name ASC',
    );
    final csvRows = <List<dynamic>>[
      [
        'Customer Name',
        'Phone',
        'Address',
        'Opening Balance',
        'Current Balance Due',
        'Credit Limit',
      ],
      ...rows.map(
        (c) => [
          c['name'],
          c['phone'],
          c['address'],
          c['opening_balance'],
          c['current_balance'],
          c['credit_limit'],
        ],
      ),
    ];
    return const ListToCsvConverter().convert(csvRows);
  }

  Future<String> exportExpensesCsv(DateTime startDate, DateTime endDate) async {
    final db = await _dbHelper.database;
    final (start, end) = _range(startDate, endDate);
    final rows = await db.query(
      'expenses',
      where: 'is_void = 0 AND expense_date >= ? AND expense_date <= ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'expense_date DESC',
    );
    final csvRows = <List<dynamic>>[
      [
        'Date',
        'Category',
        'Title',
        'Paid To',
        'Amount',
        'Payment Method',
        'Notes',
      ],
      ...rows.map(
        (e) => [
          e['expense_date'],
          e['category_name'],
          e['title'],
          e['paid_to'],
          e['amount'],
          e['payment_method'],
          e['notes'],
        ],
      ),
    ];
    return const ListToCsvConverter().convert(csvRows);
  }

  Future<File> saveCsvToExportsFolder(
    String fileName,
    String csvContent,
  ) async {
    final appDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(appDir.path, 'exports'));
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final file = File(p.join(exportDir.path, fileName));
    return file.writeAsString(csvContent);
  }
}
