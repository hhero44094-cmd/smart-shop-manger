import '../../database/database_helper.dart';

/// Read-only shop-data tools for the AI Assistant.
///
/// The AI never touches the database. It asks for one of these tools,
/// the app runs the SQL locally and returns ONLY aggregated summary
/// numbers (no phone numbers, no addresses, no full tables). All
/// amounts are PKR (Rs). Void sales/expenses are excluded and sales
/// returns are subtracted, matching the app's own reports.
class AiDataTools {
  AiDataTools({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  static const List<String> periods = [
    'today',
    'yesterday',
    'last_7_days',
    'last_30_days',
    'this_month',
    'last_month',
    'this_year',
    'all_time',
  ];

  /// Gemini function declarations for every tool. Keep names in sync
  /// with [execute].
  static List<Map<String, dynamic>> functionDeclarations() {
    Map<String, dynamic> periodParam() => {
      'type': 'STRING',
      'enum': periods,
      'description':
          'Time period. Default this_month when the user does not say.',
    };
    Map<String, dynamic> limitParam(int max) => {
      'type': 'INTEGER',
      'description': 'How many rows to return (1-$max).',
    };
    return [
      {
        'name': 'top_selling_products',
        'description':
            'Best selling products by quantity and sales amount in a period.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam(), 'limit': limitParam(20)},
        },
      },
      {
        'name': 'sales_summary',
        'description':
            'Total sales, orders, cash collected, credit due and returns in a period.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam()},
        },
      },
      {
        'name': 'profit_summary',
        'description':
            'Net sales, cost of goods, gross profit, expenses and net profit in a period.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam()},
        },
      },
      {
        'name': 'customer_balances',
        'description':
            'ONLY customers who owe udhaar (balance above zero), highest first. Use for udhaar/debt questions, NOT for listing all customers — use list_customers for that.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(20)},
        },
      },
      {
        'name': 'low_stock_products',
        'description':
            'Active products at or below their low-stock alert level, lowest first.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(30)},
        },
      },
      {
        'name': 'expense_summary',
        'description': 'Total expenses grouped by category in a period.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam()},
        },
      },
      {
        'name': 'stock_value',
        'description':
            'Total inventory value at cost and at sale price, product count and total units in stock.',
        'parameters': {'type': 'OBJECT', 'properties': <String, dynamic>{}},
      },
      {
        'name': 'recent_sales_summary',
        'description':
            'Day-by-day sales totals for the most recent days (max 14 days).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'days': {
              'type': 'INTEGER',
              'description': 'Number of recent days (1-14). Default 7.',
            },
          },
        },
      },
      {
        'name': 'list_customers',
        'description':
            'ALL active customers with their balance (including zero and negative/advance balances) and total count. Use when user asks for all customers, customer names/list (sary customer, sab customer ke naam), or how many customers there are.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(100)},
        },
      },
      {
        'name': 'list_suppliers',
        'description':
            'ALL active suppliers with payable balance and total count. Use when user asks for all suppliers / supplier names.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(100)},
        },
      },
      {
        'name': 'list_products',
        'description':
            'Active products with stock quantity and sale price. Optional search term filters by name. Use when user asks which products/items are in the shop or about a specific product.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'search': {
              'type': 'STRING',
              'description': 'Optional product name search term.',
            },
            'limit': limitParam(100),
          },
        },
      },
      {
        'name': 'shop_overview',
        'description':
            'Overall shop snapshot: counts of products/customers/suppliers, stock value at cost, total udhaar receivable and total supplier payable. Use for general questions like app mein kya kya hai / shop ki overall halat.',
        'parameters': {'type': 'OBJECT', 'properties': <String, dynamic>{}},
      },
    ];
  }

  /// Runs [name] with AI-supplied [args] and returns a JSON-safe map.
  /// Unknown tools / bad args return an error map instead of throwing,
  /// so the AI can recover and answer gracefully.
  Future<Map<String, dynamic>> execute(
    String name,
    Map<String, dynamic> args,
  ) async {
    try {
      switch (name) {
        case 'top_selling_products':
          return await _topSellingProducts(args);
        case 'sales_summary':
          return await _salesSummary(args);
        case 'profit_summary':
          return await _profitSummary(args);
        case 'customer_balances':
          return await _customerBalances(args);
        case 'low_stock_products':
          return await _lowStockProducts(args);
        case 'expense_summary':
          return await _expenseSummary(args);
        case 'stock_value':
          return await _stockValue();
        case 'recent_sales_summary':
          return await _recentSalesSummary(args);
        case 'list_customers':
          return await _listCustomers(args);
        case 'list_suppliers':
          return await _listSuppliers(args);
        case 'list_products':
          return await _listProducts(args);
        case 'shop_overview':
          return await _shopOverview();
        default:
          return {'error': 'Unknown tool: $name'};
      }
    } catch (_) {
      // Never leak SQL or stack details to the model.
      return {'error': 'Could not read shop data for $name.'};
    }
  }

  // ---------------------------------------------------------------- period

  /// (startIso, endIso, label) for a period name. Dates are stored as
  /// local ISO strings, so plain string comparison works.
  static (String, String) periodRange(String? period, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    DateTime start;
    DateTime end = DateTime(n.year, n.month, n.day, 23, 59, 59, 999);
    switch (period) {
      case 'today':
        start = today;
      case 'yesterday':
        start = today.subtract(const Duration(days: 1));
        end = DateTime(start.year, start.month, start.day, 23, 59, 59, 999);
      case 'last_7_days':
        start = today.subtract(const Duration(days: 6));
      case 'last_30_days':
        start = today.subtract(const Duration(days: 29));
      case 'last_month':
        start = DateTime(n.year, n.month - 1, 1);
        end = DateTime(n.year, n.month, 0, 23, 59, 59, 999);
      case 'this_year':
        start = DateTime(n.year, 1, 1);
      case 'all_time':
        start = DateTime(2000, 1, 1);
      case 'this_month':
      default:
        start = DateTime(n.year, n.month, 1);
    }
    return (start.toIso8601String(), end.toIso8601String());
  }

  static int _limit(Map<String, dynamic> args, int fallback, int max) {
    final raw = args['limit'];
    final value = raw is num ? raw.toInt() : fallback;
    return value.clamp(1, max);
  }

  static double _num(Object? v) => ((v as num?) ?? 0).toDouble();
  static double _round2(double v) => (v * 100).round() / 100;

  Future<double> _scalar(String sql, List<Object?> args) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(sql, args);
    if (rows.isEmpty) return 0;
    return _num(rows.first.values.first);
  }

  // ---------------------------------------------------------------- tools

  Future<Map<String, dynamic>> _topSellingProducts(
    Map<String, dynamic> args,
  ) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT si.product_name AS name, '
      'SUM(si.quantity - si.returned_quantity) AS qty_sold, '
      'SUM(si.total_price) AS sales_amount, '
      'COUNT(DISTINCT si.sale_id) AS orders '
      'FROM sale_items si INNER JOIN sales s ON si.sale_id = s.id '
      'WHERE s.is_void = 0 AND s.sale_date >= ? AND s.sale_date <= ? '
      'GROUP BY si.product_id, si.product_name '
      'ORDER BY qty_sold DESC, sales_amount DESC LIMIT ?',
      [start, end, _limit(args, 10, 20)],
    );
    return {
      'period': period,
      'currency': 'PKR',
      'products': [
        for (final r in rows)
          {
            'name': r['name'],
            'quantity_sold': _round2(_num(r['qty_sold'])),
            'sales_amount_rs': _round2(_num(r['sales_amount'])),
            'orders': (r['orders'] as num?)?.toInt() ?? 0,
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _salesSummary(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS orders, COALESCE(SUM(total_amount),0) AS gross, '
      'COALESCE(SUM(paid_amount),0) AS collected, '
      'COALESCE(SUM(due_amount),0) AS due '
      'FROM sales WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [start, end],
    );
    final returns = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sale_returns '
      'WHERE return_date >= ? AND return_date <= ?',
      [start, end],
    );
    final r = rows.first;
    final gross = _num(r['gross']);
    final orders = (r['orders'] as num?)?.toInt() ?? 0;
    return {
      'period': period,
      'currency': 'PKR',
      'orders': orders,
      'gross_sales_rs': _round2(gross),
      'sales_returns_rs': _round2(returns),
      'net_sales_rs': _round2(gross - returns),
      'cash_collected_rs': _round2(_num(r['collected'])),
      'credit_due_rs': _round2(_num(r['due'])),
      'average_order_rs': orders > 0 ? _round2((gross - returns) / orders) : 0,
    };
  }

  Future<Map<String, dynamic>> _profitSummary(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final grossSales = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sales '
      'WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [start, end],
    );
    final salesCost = await _scalar(
      'SELECT COALESCE(SUM(total_cost),0) FROM sales '
      'WHERE is_void = 0 AND sale_date >= ? AND sale_date <= ?',
      [start, end],
    );
    final returns = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sale_returns '
      'WHERE return_date >= ? AND return_date <= ?',
      [start, end],
    );
    final returnCost = await _scalar(
      'SELECT COALESCE(SUM(sri.quantity * sri.cost_price),0) '
      'FROM sale_return_items sri '
      'INNER JOIN sale_returns sr ON sri.sale_return_id = sr.id '
      'WHERE sr.return_date >= ? AND sr.return_date <= ?',
      [start, end],
    );
    final expenses = await _scalar(
      'SELECT COALESCE(SUM(amount),0) FROM expenses '
      'WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ?',
      [start, end],
    );
    final netSales = grossSales - returns;
    final cogs = salesCost - returnCost;
    final grossProfit = netSales - cogs;
    return {
      'period': period,
      'currency': 'PKR',
      'net_sales_rs': _round2(netSales),
      'cost_of_goods_rs': _round2(cogs),
      'gross_profit_rs': _round2(grossProfit),
      'expenses_rs': _round2(expenses),
      'net_profit_rs': _round2(grossProfit - expenses),
      'gross_margin_percent': netSales > 0
          ? _round2(grossProfit / netSales * 100)
          : 0,
    };
  }

  Future<Map<String, dynamic>> _customerBalances(
    Map<String, dynamic> args,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT name, current_balance FROM customers '
      'WHERE is_active = 1 AND current_balance > 0 '
      'ORDER BY current_balance DESC LIMIT ?',
      [_limit(args, 10, 20)],
    );
    final total = await _scalar(
      'SELECT COALESCE(SUM(current_balance),0) FROM customers '
      'WHERE is_active = 1 AND current_balance > 0',
      [],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM customers '
      'WHERE is_active = 1 AND current_balance > 0',
      [],
    );
    return {
      'currency': 'PKR',
      'total_udhaar_rs': _round2(total),
      'customers_with_balance': count.toInt(),
      'top_customers': [
        for (final r in rows)
          {
            'name': r['name'],
            'balance_rs': _round2(_num(r['current_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _lowStockProducts(
    Map<String, dynamic> args,
  ) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT name, unit, current_stock, min_stock_alert FROM products '
      'WHERE is_active = 1 AND current_stock <= min_stock_alert '
      'ORDER BY current_stock ASC LIMIT ?',
      [_limit(args, 15, 30)],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM products '
      'WHERE is_active = 1 AND current_stock <= min_stock_alert',
      [],
    );
    return {
      'low_stock_count': count.toInt(),
      'products': [
        for (final r in rows)
          {
            'name': r['name'],
            'unit': r['unit'],
            'current_stock': _round2(_num(r['current_stock'])),
            'alert_level': _round2(_num(r['min_stock_alert'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _expenseSummary(
    Map<String, dynamic> args,
  ) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT category_name AS category, SUM(amount) AS total, '
      'COUNT(*) AS entries FROM expenses '
      'WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ? '
      'GROUP BY category_name ORDER BY total DESC',
      [start, end],
    );
    var total = 0.0;
    final categories = <Map<String, dynamic>>[];
    for (final r in rows) {
      total += _num(r['total']);
      categories.add({
        'category': r['category'],
        'amount_rs': _round2(_num(r['total'])),
        'entries': (r['entries'] as num?)?.toInt() ?? 0,
      });
    }
    return {
      'period': period,
      'currency': 'PKR',
      'total_expenses_rs': _round2(total),
      'by_category': categories,
    };
  }

  Future<Map<String, dynamic>> _stockValue() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS products, '
      'COALESCE(SUM(current_stock),0) AS units, '
      'COALESCE(SUM(current_stock * avg_cost_price),0) AS cost_value, '
      'COALESCE(SUM(current_stock * sale_price),0) AS sale_value '
      'FROM products WHERE is_active = 1',
    );
    final r = rows.first;
    return {
      'currency': 'PKR',
      'active_products': (r['products'] as num?)?.toInt() ?? 0,
      'total_units_in_stock': _round2(_num(r['units'])),
      'stock_value_at_cost_rs': _round2(_num(r['cost_value'])),
      'stock_value_at_sale_price_rs': _round2(_num(r['sale_value'])),
    };
  }

  Future<Map<String, dynamic>> _recentSalesSummary(
    Map<String, dynamic> args,
  ) async {
    final rawDays = args['days'];
    final days = (rawDays is num ? rawDays.toInt() : 7).clamp(1, 14);
    final now = DateTime.now();
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days - 1));
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT SUBSTR(sale_date,1,10) AS day, COUNT(*) AS orders, '
      'COALESCE(SUM(total_amount),0) AS sales '
      'FROM sales WHERE is_void = 0 AND sale_date >= ? '
      'GROUP BY day ORDER BY day ASC',
      [start.toIso8601String()],
    );
    final byDay = {
      for (final r in rows)
        r['day'] as String: (
          (r['orders'] as num?)?.toInt() ?? 0,
          _num(r['sales']),
        ),
    };
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < days; i++) {
      final d = start.add(Duration(days: i));
      final key =
          '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
      final entry = byDay[key];
      result.add({
        'date': key,
        'orders': entry?.$1 ?? 0,
        'sales_rs': _round2(entry?.$2 ?? 0),
      });
    }
    return {'currency': 'PKR', 'days': result};
  }

  Future<Map<String, dynamic>> _listCustomers(Map<String, dynamic> args) async {
    final limit = _limit(args, 100, 100);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT name, current_balance FROM customers '
      'WHERE is_active = 1 ORDER BY name COLLATE NOCASE ASC LIMIT ?',
      [limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM customers WHERE is_active = 1',
      [],
    );
    final total = count.toInt();
    return {
      'currency': 'PKR',
      'total_customers': total,
      'shown': rows.length,
      if (total > rows.length)
        'note': 'Only first ${rows.length} of $total customers shown.',
      'customers': [
        for (final r in rows)
          {
            'name': r['name'],
            'balance_rs': _round2(_num(r['current_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listSuppliers(Map<String, dynamic> args) async {
    final limit = _limit(args, 100, 100);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT company_name, current_balance FROM suppliers '
      'WHERE is_active = 1 ORDER BY company_name COLLATE NOCASE ASC LIMIT ?',
      [limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM suppliers WHERE is_active = 1',
      [],
    );
    final total = count.toInt();
    return {
      'currency': 'PKR',
      'total_suppliers': total,
      'shown': rows.length,
      if (total > rows.length)
        'note': 'Only first ${rows.length} of $total suppliers shown.',
      'suppliers': [
        for (final r in rows)
          {
            'name': r['company_name'],
            'payable_balance_rs': _round2(_num(r['current_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listProducts(Map<String, dynamic> args) async {
    final limit = _limit(args, 100, 100);
    final search = (args['search'] as String? ?? '').trim();
    final db = await _dbHelper.database;
    final where = search.isEmpty
        ? 'is_active = 1'
        : 'is_active = 1 AND name LIKE ?';
    final whereArgs = search.isEmpty ? <Object?>[] : <Object?>['%$search%'];
    final rows = await db.rawQuery(
      'SELECT name, unit, current_stock, sale_price FROM products '
      'WHERE $where ORDER BY name COLLATE NOCASE ASC LIMIT ?',
      [...whereArgs, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM products WHERE $where',
      whereArgs,
    );
    final total = count.toInt();
    return {
      'currency': 'PKR',
      if (search.isNotEmpty) 'search': search,
      'total_products': total,
      'shown': rows.length,
      if (total > rows.length)
        'note': 'Only first ${rows.length} of $total products shown.',
      'products': [
        for (final r in rows)
          {
            'name': r['name'],
            'unit': r['unit'],
            'stock_quantity': _round2(_num(r['current_stock'])),
            'sale_price_rs': _round2(_num(r['sale_price'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _shopOverview() async {
    final products = await _scalar(
      'SELECT COUNT(*) FROM products WHERE is_active = 1',
      [],
    );
    final customers = await _scalar(
      'SELECT COUNT(*) FROM customers WHERE is_active = 1',
      [],
    );
    final suppliers = await _scalar(
      'SELECT COUNT(*) FROM suppliers WHERE is_active = 1',
      [],
    );
    final stockValue = await _scalar(
      'SELECT COALESCE(SUM(current_stock * avg_cost_price),0) '
      'FROM products WHERE is_active = 1',
      [],
    );
    final udhaar = await _scalar(
      'SELECT COALESCE(SUM(current_balance),0) FROM customers '
      'WHERE is_active = 1 AND current_balance > 0',
      [],
    );
    final payable = await _scalar(
      'SELECT COALESCE(SUM(current_balance),0) FROM suppliers '
      'WHERE is_active = 1 AND current_balance > 0',
      [],
    );
    return {
      'currency': 'PKR',
      'total_products': products.toInt(),
      'total_customers': customers.toInt(),
      'total_suppliers': suppliers.toInt(),
      'stock_value_at_cost_rs': _round2(stockValue),
      'total_udhaar_receivable_rs': _round2(udhaar),
      'total_supplier_payable_rs': _round2(payable),
    };
  }
}
