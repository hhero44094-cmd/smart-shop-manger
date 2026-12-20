import 'package:intl/intl.dart';
import '../database/database_helper.dart';

class DailyChartPoint {
  final DateTime date;
  final String label;
  final double sales;
  final double profit;
  const DailyChartPoint({
    required this.date,
    required this.label,
    required this.sales,
    required this.profit,
  });
}

class TopProductStat {
  final int productId;
  final String productName;
  final String? imagePath;
  final String unit;
  final double quantitySold;
  final double totalRevenue;
  const TopProductStat({
    required this.productId,
    required this.productName,
    this.imagePath,
    required this.unit,
    required this.quantitySold,
    required this.totalRevenue,
  });
}

class ExpenseSliceStat {
  final String categoryName;
  final String colorHex;
  final double amount;
  final double percentage;
  const ExpenseSliceStat({
    required this.categoryName,
    required this.colorHex,
    required this.amount,
    required this.percentage,
  });
}

class DashboardSummary {
  final double todaySales;
  final int todayOrders;
  final double yesterdaySales;
  final double salesChangePercent;
  final double todayPurchases;
  final double todayExpenses;
  final double todayGrossProfit;
  final double todayNetProfit;
  final double weekSales;
  final int weekOrders;
  final double monthSales;
  final double monthPurchases;
  final double monthExpenses;
  final double cashInHand;
  final double totalReceivables;
  final double totalPayables;
  final double inventoryValue;
  final int lowStockCount;
  final int outOfStockCount;
  final double weekCashSales;
  final double weekCreditSales;
  final List<DailyChartPoint> dailySalesChart;
  final List<TopProductStat> topProducts;
  final List<ExpenseSliceStat> monthExpenseBreakdown;
  const DashboardSummary({
    required this.todaySales,
    required this.todayOrders,
    required this.yesterdaySales,
    required this.salesChangePercent,
    required this.todayPurchases,
    required this.todayExpenses,
    required this.todayGrossProfit,
    required this.todayNetProfit,
    required this.weekSales,
    required this.weekOrders,
    required this.monthSales,
    required this.monthPurchases,
    required this.monthExpenses,
    required this.cashInHand,
    required this.totalReceivables,
    required this.totalPayables,
    required this.inventoryValue,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.weekCashSales,
    required this.weekCreditSales,
    required this.dailySalesChart,
    required this.topProducts,
    required this.monthExpenseBreakdown,
  });
  int get totalStockAlerts => lowStockCount + outOfStockCount;
}

class DashboardRepository {
  DashboardRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;
  final DatabaseHelper _dbHelper;

  Future<DashboardSummary> getDashboardSummary({int chartDays = 7}) async {
    final db = await _dbHelper.database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final yesterdayEnd = DateTime(
      yesterdayStart.year,
      yesterdayStart.month,
      yesterdayStart.day,
      23,
      59,
      59,
      999,
    );
    final weekStart = todayStart.subtract(Duration(days: chartDays - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    final todayMap = await _netSales(
      todayStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final yesterdayMap = await _netSales(
      yesterdayStart.toIso8601String(),
      yesterdayEnd.toIso8601String(),
    );
    final todaySales = todayMap['netSales']!;
    final yesterdaySales = yesterdayMap['netSales']!;
    final todayGross = todayMap['grossProfit']!;
    final change = yesterdaySales > 0
        ? ((todaySales - yesterdaySales) / yesterdaySales) * 100
        : (todaySales > 0 ? 100.0 : 0.0);
    final todayPurchases = await _netPurchases(
      todayStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final todayExpenses = await _expenseTotal(
      todayStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final weekMap = await _netSales(
      weekStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final monthMap = await _netSales(
      monthStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final monthPurchases = await _netPurchases(
      monthStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );
    final monthExpenses = await _expenseTotal(
      monthStart.toIso8601String(),
      todayEnd.toIso8601String(),
    );

    Future<double> scalar(String sql) async {
      final rows = await db.rawQuery(sql);
      return ((rows.first.values.first as num?) ?? 0).toDouble();
    }

    final cashInHand = await scalar(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type='IN' THEN amount ELSE -amount END),0) FROM cash_transactions WHERE is_void = 0",
    );
    final receivables = await scalar(
      'SELECT COALESCE(SUM(CASE WHEN current_balance > 0 THEN current_balance ELSE 0 END),0) FROM customers WHERE is_active = 1',
    );
    final payables = await scalar(
      'SELECT COALESCE(SUM(CASE WHEN current_balance > 0 THEN current_balance ELSE 0 END),0) FROM suppliers WHERE is_active = 1',
    );
    final invRows = await db.rawQuery(
      'SELECT COALESCE(SUM(current_stock * CASE WHEN avg_cost_price > 0 THEN avg_cost_price ELSE purchase_price END),0) AS inv_value, '
      'COALESCE(SUM(CASE WHEN current_stock > 0 AND current_stock <= min_stock_alert THEN 1 ELSE 0 END),0) AS low_stock, '
      'COALESCE(SUM(CASE WHEN current_stock <= 0 THEN 1 ELSE 0 END),0) AS out_of_stock '
      'FROM products WHERE is_active = 1',
    );
    final splitRows = await db.rawQuery(
      'SELECT COALESCE(SUM(paid_amount),0) AS cash_sales, COALESCE(SUM(due_amount),0) AS credit_sales '
      'FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [weekStart.toIso8601String(), todayEnd.toIso8601String()],
    );

    final chart = <DailyChartPoint>[];
    for (var i = chartDays - 1; i >= 0; i--) {
      final d = todayStart.subtract(Duration(days: i));
      final dEnd = DateTime(d.year, d.month, d.day, 23, 59, 59, 999);
      final m = await _netSales(d.toIso8601String(), dEnd.toIso8601String());
      chart.add(
        DailyChartPoint(
          date: d,
          label: DateFormat('EEE').format(d),
          sales: m['netSales']!,
          profit: m['grossProfit']!,
        ),
      );
    }

    return DashboardSummary(
      todaySales: todaySales,
      todayOrders: todayMap['orderCount']!.toInt(),
      yesterdaySales: yesterdaySales,
      salesChangePercent: change,
      todayPurchases: todayPurchases,
      todayExpenses: todayExpenses,
      todayGrossProfit: todayGross,
      todayNetProfit: todayGross - todayExpenses,
      weekSales: weekMap['netSales']!,
      weekOrders: weekMap['orderCount']!.toInt(),
      monthSales: monthMap['netSales']!,
      monthPurchases: monthPurchases,
      monthExpenses: monthExpenses,
      cashInHand: cashInHand,
      totalReceivables: receivables,
      totalPayables: payables,
      inventoryValue: ((invRows.first['inv_value'] as num?) ?? 0).toDouble(),
      lowStockCount: (invRows.first['low_stock'] as int?) ?? 0,
      outOfStockCount: (invRows.first['out_of_stock'] as int?) ?? 0,
      weekCashSales: ((splitRows.first['cash_sales'] as num?) ?? 0).toDouble(),
      weekCreditSales: ((splitRows.first['credit_sales'] as num?) ?? 0)
          .toDouble(),
      dailySalesChart: chart,
      topProducts: await getTopSellingProducts(
        startDate: weekStart,
        endDate: todayEnd,
        limit: 5,
      ),
      monthExpenseBreakdown: await _expenseBreakdown(
        monthStart.toIso8601String(),
        todayEnd.toIso8601String(),
        monthExpenses,
      ),
    );
  }

  Future<List<TopProductStat>> getTopSellingProducts({
    required DateTime startDate,
    required DateTime endDate,
    int limit = 5,
  }) async {
    final db = await _dbHelper.database;
    final startIso = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    ).toIso8601String();
    final endIso = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    ).toIso8601String();
    final rows = await db.rawQuery(
      'SELECT si.product_id, COALESCE(p.name, si.product_name) AS product_name, p.image_path, '
      'COALESCE(p.unit, si.unit) AS unit, '
      'COALESCE(SUM(si.quantity - si.returned_quantity),0) AS qty_sold, '
      'COALESCE(SUM(CASE WHEN si.quantity > 0 THEN (si.total_price / si.quantity) * (si.quantity - si.returned_quantity) ELSE 0 END),0) AS revenue '
      'FROM sale_items si INNER JOIN sales s ON si.sale_id = s.id '
      'LEFT JOIN products p ON si.product_id = p.id '
      'WHERE s.is_void = 0 AND s.sale_date >= ? AND s.sale_date <= ? '
      'GROUP BY si.product_id HAVING qty_sold > 0 ORDER BY revenue DESC LIMIT ?',
      [startIso, endIso, limit],
    );
    return rows
        .map(
          (r) => TopProductStat(
            productId: (r['product_id'] as int?) ?? 0,
            productName: (r['product_name'] as String?) ?? '',
            imagePath: r['image_path'] as String?,
            unit: (r['unit'] as String?) ?? 'pcs',
            quantitySold: ((r['qty_sold'] as num?) ?? 0).toDouble(),
            totalRevenue: ((r['revenue'] as num?) ?? 0).toDouble(),
          ),
        )
        .toList();
  }

  Future<Map<String, double>> _netSales(String startIso, String endIso) async {
    final db = await _dbHelper.database;
    final saleRows = await db.rawQuery(
      'SELECT COUNT(*) AS order_count, COALESCE(SUM(total_amount),0) AS gross_sales, COALESCE(SUM(total_cost),0) AS sales_cost '
      'FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [startIso, endIso],
    );
    final retRows = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) AS return_amount FROM sale_returns WHERE return_date >= ? AND return_date <= ?',
      [startIso, endIso],
    );
    final retCostRows = await db.rawQuery(
      'SELECT COALESCE(SUM(sri.quantity * sri.cost_price),0) AS return_cost FROM sale_return_items sri '
      'INNER JOIN sale_returns sr ON sri.sale_return_id = sr.id WHERE sr.return_date >= ? AND sr.return_date <= ?',
      [startIso, endIso],
    );
    final orderCount = ((saleRows.first['order_count'] as num?) ?? 0)
        .toDouble();
    final grossSales = ((saleRows.first['gross_sales'] as num?) ?? 0)
        .toDouble();
    final salesCost = ((saleRows.first['sales_cost'] as num?) ?? 0).toDouble();
    final returnAmount = ((retRows.first['return_amount'] as num?) ?? 0)
        .toDouble();
    final returnCost = ((retCostRows.first['return_cost'] as num?) ?? 0)
        .toDouble();
    final netSales = grossSales - returnAmount;
    final netCost = salesCost - returnCost;
    return {
      'orderCount': orderCount,
      'grossSales': grossSales,
      'returnAmount': returnAmount,
      'netSales': netSales,
      'netCost': netCost,
      'grossProfit': netSales - netCost,
    };
  }

  Future<double> _netPurchases(String startIso, String endIso) async {
    final db = await _dbHelper.database;
    final a = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) AS total FROM purchases WHERE is_void = 0 AND purchase_date >= ? AND purchase_date <= ?',
      [startIso, endIso],
    );
    final b = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) AS total FROM purchase_returns WHERE return_date >= ? AND return_date <= ?',
      [startIso, endIso],
    );
    return ((a.first['total'] as num?) ?? 0).toDouble() -
        ((b.first['total'] as num?) ?? 0).toDouble();
  }

  Future<double> _expenseTotal(String startIso, String endIso) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount),0) AS total FROM expenses WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ?',
      [startIso, endIso],
    );
    return ((rows.first['total'] as num?) ?? 0).toDouble();
  }

  Future<List<ExpenseSliceStat>> _expenseBreakdown(
    String startIso,
    String endIso,
    double totalExpenses,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT ec.name AS category_name, ec.color_hex, COALESCE(SUM(e.amount),0) AS total_amount '
      'FROM expenses e INNER JOIN expense_categories ec ON e.expense_category_id = ec.id '
      'WHERE e.is_void = 0 AND e.expense_date >= ? AND e.expense_date <= ? '
      'GROUP BY ec.id HAVING total_amount > 0 ORDER BY total_amount DESC',
      [startIso, endIso],
    );
    return rows.map((r) {
      final amount = ((r['total_amount'] as num?) ?? 0).toDouble();
      return ExpenseSliceStat(
        categoryName: (r['category_name'] as String?) ?? '',
        colorHex: (r['color_hex'] as String?) ?? '#16A36A',
        amount: amount,
        percentage: totalExpenses > 0 ? (amount / totalExpenses) * 100 : 0.0,
      );
    }).toList();
  }
}
