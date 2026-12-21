import '../../database/database_helper.dart';

/// Read-only shop-data tools for the AI Assistant.
///
/// The AI never touches the database. It asks for one of these tools
/// and the app runs the SQL locally. FJ explicitly approved FULL read
/// access to shop data (including customer/supplier phone numbers and
/// addresses) so any question about app information can be answered.
/// The only things never sent: PIN/passwords, the Gemini API key and
/// other credentials. All amounts are PKR (Rs). Void records are
/// excluded and sales returns are subtracted in summaries, matching
/// the app's own reports. Lists are capped (with a note) so one tool
/// result stays a reasonable size.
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
    Map<String, dynamic> searchParam(String what) => {
      'type': 'STRING',
      'description': 'Name/number to search for ($what). Partial match ok.',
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
            'ALL active customers with name, PHONE NUMBER, address, balance (including zero and negative/advance) and total count. Use when user asks for all customers, customer names/numbers/list (sary customer, sab customer ke naam aur number), or how many customers there are.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(100)},
        },
      },
      {
        'name': 'customer_detail',
        'description':
            'Full detail of one customer by name or phone search: phone, address, balance, credit limit, notes, recent sales and recent payments received. Use for questions about a specific customer.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'search': searchParam('customer name or phone')},
          'required': ['search'],
        },
      },
      {
        'name': 'list_suppliers',
        'description':
            'ALL active suppliers with company name, contact person, PHONE NUMBER, address, payable balance and total count. Use when user asks for all suppliers / supplier names and numbers.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'limit': limitParam(100)},
        },
      },
      {
        'name': 'supplier_detail',
        'description':
            'Full detail of one supplier by name or phone search: contact person, phone, address, payable balance, notes, recent purchases and recent payments made. Use for questions about a specific supplier.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'search': searchParam('supplier name or phone')},
          'required': ['search'],
        },
      },
      {
        'name': 'list_products',
        'description':
            'Active products with name, SKU, barcode, category, unit, stock quantity, cost price and sale price. Optional search filters by name/SKU/barcode. Use when user asks which products/items are in the shop.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'search': searchParam('optional product name, SKU or barcode'),
            'limit': limitParam(100),
          },
        },
      },
      {
        'name': 'product_detail',
        'description':
            'Full detail of one product by name/SKU/barcode search: category, stock, cost and sale price, low-stock alert level, damaged stock, recent stock movements.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'search': searchParam('product name, SKU or barcode')},
          'required': ['search'],
        },
      },
      {
        'name': 'list_sales',
        'description':
            'Sales invoices in a period: invoice number, date, customer, total, paid, due, payment status/type. Optional customer name filter. Use for sale list / kis kis ko becha / aaj ki sales list questions.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'period': periodParam(),
            'customer': searchParam('optional customer name'),
            'limit': limitParam(100),
          },
        },
      },
      {
        'name': 'sale_detail',
        'description':
            'One sale invoice in full by invoice number (e.g. INV-1008): customer, date, items with quantity and price, total, paid, due, status, notes.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'invoice_number': searchParam('invoice number')},
          'required': ['invoice_number'],
        },
      },
      {
        'name': 'list_purchases',
        'description':
            'Purchases in a period: purchase number, date, supplier, total, paid, due, payment status. Optional supplier name filter.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'period': periodParam(),
            'supplier': searchParam('optional supplier name'),
            'limit': limitParam(100),
          },
        },
      },
      {
        'name': 'purchase_detail',
        'description':
            'One purchase in full by purchase number: supplier, date, items with quantity and purchase price, total, paid, due, status, notes.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'purchase_number': searchParam('purchase number')},
          'required': ['purchase_number'],
        },
      },
      {
        'name': 'list_expenses',
        'description':
            'Individual expense entries in a period: date, category, title, paid to, amount, payment method, notes. Use for kharcha list/detail questions.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam(), 'limit': limitParam(100)},
        },
      },
      {
        'name': 'cash_summary',
        'description':
            'Cash position: current cash balance, cash in and cash out in a period, grouped by source (sales, customer payments, expenses, supplier payments etc.).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam()},
        },
      },
      {
        'name': 'list_cash_transactions',
        'description':
            'Individual cash in/out transactions in a period: date, type, title, party, amount, running balance.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam(), 'limit': limitParam(100)},
        },
      },
      {
        'name': 'list_payments',
        'description':
            'Payments in a period: money received from customers and money paid to suppliers, with receipt number, party name, amount, method and date.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam(), 'limit': limitParam(100)},
        },
      },
      {
        'name': 'list_categories',
        'description':
            'All product categories and expense categories with product count per category.',
        'parameters': {'type': 'OBJECT', 'properties': <String, dynamic>{}},
      },
      {
        'name': 'shop_info',
        'description':
            'Shop profile and safe settings: shop name, owner name, phone, address, GST number, currency, language, invoice prefixes. Never includes PIN or passwords.',
        'parameters': {'type': 'OBJECT', 'properties': <String, dynamic>{}},
      },
      {
        'name': 'list_returns',
        'description':
            'Sale returns and purchase returns in a period: return number, date, party, original invoice/purchase number, total, refund, reason.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {'period': periodParam(), 'limit': limitParam(100)},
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
        case 'customer_detail':
          return await _customerDetail(args);
        case 'list_suppliers':
          return await _listSuppliers(args);
        case 'supplier_detail':
          return await _supplierDetail(args);
        case 'list_products':
          return await _listProducts(args);
        case 'product_detail':
          return await _productDetail(args);
        case 'list_sales':
          return await _listSales(args);
        case 'sale_detail':
          return await _saleDetail(args);
        case 'list_purchases':
          return await _listPurchases(args);
        case 'purchase_detail':
          return await _purchaseDetail(args);
        case 'list_expenses':
          return await _listExpenses(args);
        case 'cash_summary':
          return await _cashSummary(args);
        case 'list_cash_transactions':
          return await _listCashTransactions(args);
        case 'list_payments':
          return await _listPayments(args);
        case 'list_categories':
          return await _listCategories();
        case 'shop_info':
          return await _shopInfo();
        case 'list_returns':
          return await _listReturns(args);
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
  static String _str(Object? v) => (v as String? ?? '').trim();
  static String _date(Object? v) {
    final s = _str(v);
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  static String _search(Map<String, dynamic> args, [String key = 'search']) =>
      _str(args[key]);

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
      'SELECT name, phone, address, current_balance, credit_limit '
      'FROM customers '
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
            'phone': _str(r['phone']),
            'address': _str(r['address']),
            'balance_rs': _round2(_num(r['current_balance'])),
            'credit_limit_rs': _round2(_num(r['credit_limit'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listSuppliers(Map<String, dynamic> args) async {
    final limit = _limit(args, 100, 100);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT company_name, contact_person, phone, address, '
      'current_balance FROM suppliers '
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
            'contact_person': _str(r['contact_person']),
            'phone': _str(r['phone']),
            'address': _str(r['address']),
            'payable_balance_rs': _round2(_num(r['current_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listProducts(Map<String, dynamic> args) async {
    final limit = _limit(args, 100, 100);
    final search = _search(args);
    final db = await _dbHelper.database;
    final where = search.isEmpty
        ? 'p.is_active = 1'
        : 'p.is_active = 1 AND (p.name LIKE ? OR p.sku LIKE ? '
              'OR p.barcode LIKE ?)';
    final whereArgs = search.isEmpty
        ? <Object?>[]
        : <Object?>['%$search%', '%$search%', '%$search%'];
    final rows = await db.rawQuery(
      'SELECT p.name, p.sku, p.barcode, p.unit, p.current_stock, '
      'p.purchase_price, p.avg_cost_price, p.sale_price, '
      'p.min_stock_alert, c.name AS category '
      'FROM products p LEFT JOIN categories c ON p.category_id = c.id '
      'WHERE $where ORDER BY p.name COLLATE NOCASE ASC LIMIT ?',
      [...whereArgs, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM products p WHERE $where',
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
            'sku': _str(r['sku']),
            'barcode': _str(r['barcode']),
            'category': _str(r['category']),
            'unit': r['unit'],
            'stock_quantity': _round2(_num(r['current_stock'])),
            'cost_price_rs': _round2(_num(r['avg_cost_price'])),
            'purchase_price_rs': _round2(_num(r['purchase_price'])),
            'sale_price_rs': _round2(_num(r['sale_price'])),
            'low_stock_alert': _round2(_num(r['min_stock_alert'])),
          },
      ],
    };
  }

  // ---------------------------------------------------------- full access
  // FJ approved full read access incl. phone numbers (21 Dec 2026).
  // Still never: PIN/passwords, API key, credentials.

  Future<Map<String, dynamic>> _customerDetail(
    Map<String, dynamic> args,
  ) async {
    final search = _search(args);
    if (search.isEmpty) return {'error': 'Customer name chahiye.'};
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT * FROM customers WHERE is_active = 1 AND '
      '(name LIKE ? OR phone LIKE ?) '
      'ORDER BY name COLLATE NOCASE ASC LIMIT 5',
      ['%$search%', '%$search%'],
    );
    if (rows.isEmpty) {
      return {
        'found': false,
        'search': search,
        'message': 'Customer nahi mila.',
      };
    }
    final c = rows.first;
    final id = c['id'];
    final sales = await db.rawQuery(
      'SELECT invoice_number, sale_date, total_amount, paid_amount, '
      'due_amount, payment_status FROM sales '
      'WHERE customer_id = ? AND is_void = 0 '
      'ORDER BY sale_date DESC, id DESC LIMIT 10',
      [id],
    );
    final payments = await db.rawQuery(
      'SELECT receipt_number, payment_date, amount, payment_method, '
      'remaining_balance FROM customer_payments '
      'WHERE customer_id = ? AND is_void = 0 '
      'ORDER BY payment_date DESC, id DESC LIMIT 10',
      [id],
    );
    final totalSales = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sales '
      'WHERE customer_id = ? AND is_void = 0',
      [id],
    );
    return {
      'found': true,
      'currency': 'PKR',
      if (rows.length > 1)
        'note':
            '${rows.length} customer match hue, pehla dikhaya hai: '
            '${rows.map((r) => r['name']).join(', ')}',
      'customer': {
        'name': c['name'],
        'phone': _str(c['phone']),
        'address': _str(c['address']),
        'balance_rs': _round2(_num(c['current_balance'])),
        'opening_balance_rs': _round2(_num(c['opening_balance'])),
        'credit_limit_rs': _round2(_num(c['credit_limit'])),
        'notes': _str(c['notes']),
        'total_sales_rs': _round2(totalSales),
        'customer_since': _date(c['created_at']),
      },
      'recent_sales': [
        for (final r in sales)
          {
            'invoice': r['invoice_number'],
            'date': _date(r['sale_date']),
            'total_rs': _round2(_num(r['total_amount'])),
            'paid_rs': _round2(_num(r['paid_amount'])),
            'due_rs': _round2(_num(r['due_amount'])),
            'status': r['payment_status'],
          },
      ],
      'recent_payments_received': [
        for (final r in payments)
          {
            'receipt': r['receipt_number'],
            'date': _date(r['payment_date']),
            'amount_rs': _round2(_num(r['amount'])),
            'method': r['payment_method'],
            'remaining_balance_rs': _round2(_num(r['remaining_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _supplierDetail(
    Map<String, dynamic> args,
  ) async {
    final search = _search(args);
    if (search.isEmpty) return {'error': 'Supplier name chahiye.'};
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT * FROM suppliers WHERE is_active = 1 AND '
      '(company_name LIKE ? OR contact_person LIKE ? OR phone LIKE ?) '
      'ORDER BY company_name COLLATE NOCASE ASC LIMIT 5',
      ['%$search%', '%$search%', '%$search%'],
    );
    if (rows.isEmpty) {
      return {
        'found': false,
        'search': search,
        'message': 'Supplier nahi mila.',
      };
    }
    final s = rows.first;
    final id = s['id'];
    final purchases = await db.rawQuery(
      'SELECT purchase_number, purchase_date, total_amount, paid_amount, '
      'due_amount, payment_status FROM purchases '
      'WHERE supplier_id = ? AND is_void = 0 '
      'ORDER BY purchase_date DESC, id DESC LIMIT 10',
      [id],
    );
    final payments = await db.rawQuery(
      'SELECT receipt_number, payment_date, amount, payment_method, '
      'remaining_balance FROM supplier_payments '
      'WHERE supplier_id = ? AND is_void = 0 '
      'ORDER BY payment_date DESC, id DESC LIMIT 10',
      [id],
    );
    final totalPurchases = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM purchases '
      'WHERE supplier_id = ? AND is_void = 0',
      [id],
    );
    return {
      'found': true,
      'currency': 'PKR',
      if (rows.length > 1)
        'note':
            '${rows.length} supplier match hue, pehla dikhaya hai: '
            '${rows.map((r) => r['company_name']).join(', ')}',
      'supplier': {
        'name': s['company_name'],
        'contact_person': _str(s['contact_person']),
        'phone': _str(s['phone']),
        'address': _str(s['address']),
        'payable_balance_rs': _round2(_num(s['current_balance'])),
        'opening_balance_rs': _round2(_num(s['opening_balance'])),
        'notes': _str(s['notes']),
        'total_purchases_rs': _round2(totalPurchases),
      },
      'recent_purchases': [
        for (final r in purchases)
          {
            'purchase_number': r['purchase_number'],
            'date': _date(r['purchase_date']),
            'total_rs': _round2(_num(r['total_amount'])),
            'paid_rs': _round2(_num(r['paid_amount'])),
            'due_rs': _round2(_num(r['due_amount'])),
            'status': r['payment_status'],
          },
      ],
      'recent_payments_made': [
        for (final r in payments)
          {
            'receipt': r['receipt_number'],
            'date': _date(r['payment_date']),
            'amount_rs': _round2(_num(r['amount'])),
            'method': r['payment_method'],
            'remaining_balance_rs': _round2(_num(r['remaining_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _productDetail(Map<String, dynamic> args) async {
    final search = _search(args);
    if (search.isEmpty) return {'error': 'Product name chahiye.'};
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT p.*, c.name AS category FROM products p '
      'LEFT JOIN categories c ON p.category_id = c.id '
      'WHERE p.is_active = 1 AND (p.name LIKE ? OR p.sku LIKE ? '
      'OR p.barcode LIKE ?) ORDER BY p.name COLLATE NOCASE ASC LIMIT 5',
      ['%$search%', '%$search%', '%$search%'],
    );
    if (rows.isEmpty) {
      return {
        'found': false,
        'search': search,
        'message': 'Product nahi mila.',
      };
    }
    final p = rows.first;
    final movements = await db.rawQuery(
      'SELECT movement_type, quantity, new_stock, movement_date, notes '
      'FROM stock_movements WHERE product_id = ? '
      'ORDER BY movement_date DESC, id DESC LIMIT 10',
      [p['id']],
    );
    final soldQty = await _scalar(
      'SELECT COALESCE(SUM(si.quantity - si.returned_quantity),0) '
      'FROM sale_items si INNER JOIN sales s ON si.sale_id = s.id '
      'WHERE si.product_id = ? AND s.is_void = 0',
      [p['id']],
    );
    return {
      'found': true,
      'currency': 'PKR',
      if (rows.length > 1)
        'note':
            '${rows.length} product match hue, pehla dikhaya hai: '
            '${rows.map((r) => r['name']).join(', ')}',
      'product': {
        'name': p['name'],
        'sku': _str(p['sku']),
        'barcode': _str(p['barcode']),
        'category': _str(p['category']),
        'unit': p['unit'],
        'stock_quantity': _round2(_num(p['current_stock'])),
        'damaged_stock': _round2(_num(p['damaged_stock'])),
        'low_stock_alert': _round2(_num(p['min_stock_alert'])),
        'cost_price_rs': _round2(_num(p['avg_cost_price'])),
        'purchase_price_rs': _round2(_num(p['purchase_price'])),
        'sale_price_rs': _round2(_num(p['sale_price'])),
        'total_quantity_sold': _round2(soldQty),
      },
      'recent_stock_movements': [
        for (final r in movements)
          {
            'type': r['movement_type'],
            'quantity': _round2(_num(r['quantity'])),
            'stock_after': _round2(_num(r['new_stock'])),
            'date': _date(r['movement_date']),
            'notes': _str(r['notes']),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listSales(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final customer = _search(args, 'customer');
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final where =
        'is_void = 0 AND sale_date >= ? AND sale_date <= ?'
        '${customer.isEmpty ? '' : ' AND customer_name LIKE ?'}';
    final whereArgs = <Object?>[
      start,
      end,
      if (customer.isNotEmpty) '%$customer%',
    ];
    final rows = await db.rawQuery(
      'SELECT invoice_number, sale_date, customer_name, total_amount, '
      'paid_amount, due_amount, payment_type, payment_status FROM sales '
      'WHERE $where ORDER BY sale_date DESC, id DESC LIMIT ?',
      [...whereArgs, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM sales WHERE $where',
      whereArgs,
    );
    final total = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sales WHERE $where',
      whereArgs,
    );
    return {
      'period': period,
      'currency': 'PKR',
      if (customer.isNotEmpty) 'customer_filter': customer,
      'total_sales_count': count.toInt(),
      'total_amount_rs': _round2(total),
      'shown': rows.length,
      if (count.toInt() > rows.length)
        'note': 'Only latest ${rows.length} of ${count.toInt()} sales shown.',
      'sales': [
        for (final r in rows)
          {
            'invoice': r['invoice_number'],
            'date': _date(r['sale_date']),
            'customer': r['customer_name'],
            'total_rs': _round2(_num(r['total_amount'])),
            'paid_rs': _round2(_num(r['paid_amount'])),
            'due_rs': _round2(_num(r['due_amount'])),
            'payment_type': r['payment_type'],
            'status': r['payment_status'],
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _saleDetail(Map<String, dynamic> args) async {
    final invoice = _search(args, 'invoice_number');
    if (invoice.isEmpty) return {'error': 'Invoice number chahiye.'};
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT * FROM sales WHERE invoice_number LIKE ? LIMIT 1',
      ['%$invoice%'],
    );
    if (rows.isEmpty) {
      return {
        'found': false,
        'search': invoice,
        'message': 'Invoice nahi mila.',
      };
    }
    final s = rows.first;
    final items = await db.rawQuery(
      'SELECT product_name, unit, quantity, returned_quantity, unit_price, '
      'discount_amount, total_price FROM sale_items WHERE sale_id = ?',
      [s['id']],
    );
    return {
      'found': true,
      'currency': 'PKR',
      'sale': {
        'invoice': s['invoice_number'],
        'date': _date(s['sale_date']),
        'customer': s['customer_name'],
        'subtotal_rs': _round2(_num(s['subtotal'])),
        'discount_rs': _round2(
          _num(s['item_discount_total']) + _num(s['invoice_discount']),
        ),
        'total_rs': _round2(_num(s['total_amount'])),
        'paid_rs': _round2(_num(s['paid_amount'])),
        'due_rs': _round2(_num(s['due_amount'])),
        'payment_type': s['payment_type'],
        'status': _num(s['is_void']) == 1 ? 'VOID' : s['payment_status'],
        'notes': _str(s['notes']),
      },
      'items': [
        for (final r in items)
          {
            'product': r['product_name'],
            'quantity': _round2(_num(r['quantity'])),
            'unit': r['unit'],
            'returned_quantity': _round2(_num(r['returned_quantity'])),
            'unit_price_rs': _round2(_num(r['unit_price'])),
            'discount_rs': _round2(_num(r['discount_amount'])),
            'total_rs': _round2(_num(r['total_price'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listPurchases(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final supplier = _search(args, 'supplier');
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final where =
        'is_void = 0 AND purchase_date >= ? AND purchase_date <= ?'
        '${supplier.isEmpty ? '' : ' AND supplier_name LIKE ?'}';
    final whereArgs = <Object?>[
      start,
      end,
      if (supplier.isNotEmpty) '%$supplier%',
    ];
    final rows = await db.rawQuery(
      'SELECT purchase_number, purchase_date, supplier_name, total_amount, '
      'paid_amount, due_amount, payment_type, payment_status '
      'FROM purchases WHERE $where '
      'ORDER BY purchase_date DESC, id DESC LIMIT ?',
      [...whereArgs, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM purchases WHERE $where',
      whereArgs,
    );
    final total = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM purchases WHERE $where',
      whereArgs,
    );
    return {
      'period': period,
      'currency': 'PKR',
      if (supplier.isNotEmpty) 'supplier_filter': supplier,
      'total_purchases_count': count.toInt(),
      'total_amount_rs': _round2(total),
      'shown': rows.length,
      if (count.toInt() > rows.length)
        'note':
            'Only latest ${rows.length} of ${count.toInt()} purchases shown.',
      'purchases': [
        for (final r in rows)
          {
            'purchase_number': r['purchase_number'],
            'date': _date(r['purchase_date']),
            'supplier': r['supplier_name'],
            'total_rs': _round2(_num(r['total_amount'])),
            'paid_rs': _round2(_num(r['paid_amount'])),
            'due_rs': _round2(_num(r['due_amount'])),
            'payment_type': r['payment_type'],
            'status': r['payment_status'],
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _purchaseDetail(
    Map<String, dynamic> args,
  ) async {
    final number = _search(args, 'purchase_number');
    if (number.isEmpty) return {'error': 'Purchase number chahiye.'};
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT * FROM purchases WHERE purchase_number LIKE ? LIMIT 1',
      ['%$number%'],
    );
    if (rows.isEmpty) {
      return {
        'found': false,
        'search': number,
        'message': 'Purchase nahi mili.',
      };
    }
    final p = rows.first;
    final items = await db.rawQuery(
      'SELECT product_name, unit, quantity, returned_quantity, '
      'purchase_price, total_price FROM purchase_items '
      'WHERE purchase_id = ?',
      [p['id']],
    );
    return {
      'found': true,
      'currency': 'PKR',
      'purchase': {
        'purchase_number': p['purchase_number'],
        'date': _date(p['purchase_date']),
        'supplier': p['supplier_name'],
        'subtotal_rs': _round2(_num(p['subtotal'])),
        'discount_rs': _round2(_num(p['discount_amount'])),
        'total_rs': _round2(_num(p['total_amount'])),
        'paid_rs': _round2(_num(p['paid_amount'])),
        'due_rs': _round2(_num(p['due_amount'])),
        'payment_type': p['payment_type'],
        'status': _num(p['is_void']) == 1 ? 'VOID' : p['payment_status'],
        'notes': _str(p['notes']),
      },
      'items': [
        for (final r in items)
          {
            'product': r['product_name'],
            'quantity': _round2(_num(r['quantity'])),
            'unit': r['unit'],
            'returned_quantity': _round2(_num(r['returned_quantity'])),
            'purchase_price_rs': _round2(_num(r['purchase_price'])),
            'total_rs': _round2(_num(r['total_price'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listExpenses(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT expense_date, category_name, title, paid_to, amount, '
      'payment_method, notes FROM expenses '
      'WHERE is_void = 0 AND expense_date >= ? AND expense_date <= ? '
      'ORDER BY expense_date DESC, id DESC LIMIT ?',
      [start, end, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM expenses WHERE is_void = 0 '
      'AND expense_date >= ? AND expense_date <= ?',
      [start, end],
    );
    final total = await _scalar(
      'SELECT COALESCE(SUM(amount),0) FROM expenses WHERE is_void = 0 '
      'AND expense_date >= ? AND expense_date <= ?',
      [start, end],
    );
    return {
      'period': period,
      'currency': 'PKR',
      'total_expenses_count': count.toInt(),
      'total_amount_rs': _round2(total),
      'shown': rows.length,
      if (count.toInt() > rows.length)
        'note':
            'Only latest ${rows.length} of ${count.toInt()} expenses shown.',
      'expenses': [
        for (final r in rows)
          {
            'date': _date(r['expense_date']),
            'category': r['category_name'],
            'title': r['title'],
            'paid_to': _str(r['paid_to']),
            'amount_rs': _round2(_num(r['amount'])),
            'method': r['payment_method'],
            'notes': _str(r['notes']),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _cashSummary(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final db = await _dbHelper.database;
    final currentBalance = await _scalar(
      "SELECT COALESCE(SUM(CASE WHEN transaction_type = 'IN' "
      'THEN amount ELSE -amount END),0) FROM cash_transactions '
      'WHERE is_void = 0',
      [],
    );
    final rows = await db.rawQuery(
      'SELECT transaction_type, source_type, SUM(amount) AS total, '
      'COUNT(*) AS entries FROM cash_transactions '
      'WHERE is_void = 0 AND transaction_date >= ? AND transaction_date <= ? '
      'GROUP BY transaction_type, source_type ORDER BY transaction_type',
      [start, end],
    );
    var cashIn = 0.0;
    var cashOut = 0.0;
    final breakdown = <Map<String, dynamic>>[];
    for (final r in rows) {
      final amount = _num(r['total']);
      final type = _str(r['transaction_type']).toUpperCase();
      if (type == 'OUT') {
        cashOut += amount.abs();
      } else {
        cashIn += amount.abs();
      }
      breakdown.add({
        'type': r['transaction_type'],
        'source': r['source_type'],
        'amount_rs': _round2(amount),
        'entries': (r['entries'] as num?)?.toInt() ?? 0,
      });
    }
    return {
      'period': period,
      'currency': 'PKR',
      'current_cash_balance_rs': _round2(currentBalance),
      'cash_in_rs': _round2(cashIn),
      'cash_out_rs': _round2(cashOut),
      'net_cash_flow_rs': _round2(cashIn - cashOut),
      'breakdown': breakdown,
    };
  }

  Future<Map<String, dynamic>> _listCashTransactions(
    Map<String, dynamic> args,
  ) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT transaction_date, transaction_type, source_type, '
      'reference_number, title, party_name, amount, running_balance '
      'FROM cash_transactions WHERE is_void = 0 '
      'AND transaction_date >= ? AND transaction_date <= ? '
      'ORDER BY transaction_date DESC, id DESC LIMIT ?',
      [start, end, limit],
    );
    final count = await _scalar(
      'SELECT COUNT(*) FROM cash_transactions WHERE is_void = 0 '
      'AND transaction_date >= ? AND transaction_date <= ?',
      [start, end],
    );
    return {
      'period': period,
      'currency': 'PKR',
      'total_transactions': count.toInt(),
      'shown': rows.length,
      if (count.toInt() > rows.length)
        'note':
            'Only latest ${rows.length} of ${count.toInt()} transactions shown.',
      'transactions': [
        for (final r in rows)
          {
            'date': _date(r['transaction_date']),
            'type': r['transaction_type'],
            'source': r['source_type'],
            'reference': _str(r['reference_number']),
            'title': r['title'],
            'party': _str(r['party_name']),
            'amount_rs': _round2(_num(r['amount'])),
            'running_balance_rs': _round2(_num(r['running_balance'])),
          },
      ],
    };
  }

  Future<Map<String, dynamic>> _listPayments(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final received = await db.rawQuery(
      'SELECT cp.receipt_number, cp.payment_date, c.name AS party, '
      'cp.amount, cp.payment_method, cp.remaining_balance '
      'FROM customer_payments cp '
      'INNER JOIN customers c ON cp.customer_id = c.id '
      'WHERE cp.is_void = 0 AND cp.payment_date >= ? '
      'AND cp.payment_date <= ? '
      'ORDER BY cp.payment_date DESC, cp.id DESC LIMIT ?',
      [start, end, limit],
    );
    final paid = await db.rawQuery(
      'SELECT sp.receipt_number, sp.payment_date, s.company_name AS party, '
      'sp.amount, sp.payment_method, sp.remaining_balance '
      'FROM supplier_payments sp '
      'INNER JOIN suppliers s ON sp.supplier_id = s.id '
      'WHERE sp.is_void = 0 AND sp.payment_date >= ? '
      'AND sp.payment_date <= ? '
      'ORDER BY sp.payment_date DESC, sp.id DESC LIMIT ?',
      [start, end, limit],
    );
    final totalReceived = await _scalar(
      'SELECT COALESCE(SUM(amount),0) FROM customer_payments '
      'WHERE is_void = 0 AND payment_date >= ? AND payment_date <= ?',
      [start, end],
    );
    final totalPaid = await _scalar(
      'SELECT COALESCE(SUM(amount),0) FROM supplier_payments '
      'WHERE is_void = 0 AND payment_date >= ? AND payment_date <= ?',
      [start, end],
    );
    Map<String, dynamic> row(Map<String, Object?> r) => {
      'receipt': r['receipt_number'],
      'date': _date(r['payment_date']),
      'party': r['party'],
      'amount_rs': _round2(_num(r['amount'])),
      'method': r['payment_method'],
      'remaining_balance_rs': _round2(_num(r['remaining_balance'])),
    };
    return {
      'period': period,
      'currency': 'PKR',
      'total_received_from_customers_rs': _round2(totalReceived),
      'total_paid_to_suppliers_rs': _round2(totalPaid),
      'payments_received': [for (final r in received) row(r)],
      'payments_made': [for (final r in paid) row(r)],
    };
  }

  Future<Map<String, dynamic>> _listCategories() async {
    final db = await _dbHelper.database;
    final productCats = await db.rawQuery(
      'SELECT c.name, COUNT(p.id) AS products FROM categories c '
      'LEFT JOIN products p ON p.category_id = c.id AND p.is_active = 1 '
      'WHERE c.is_active = 1 GROUP BY c.id, c.name '
      'ORDER BY c.name COLLATE NOCASE ASC',
    );
    final expenseCats = await db.rawQuery(
      'SELECT name FROM expense_categories WHERE is_active = 1 '
      'ORDER BY name COLLATE NOCASE ASC',
    );
    return {
      'product_categories': [
        for (final r in productCats)
          {
            'name': r['name'],
            'products': (r['products'] as num?)?.toInt() ?? 0,
          },
      ],
      'expense_categories': [
        for (final r in expenseCats) {'name': r['name']},
      ],
    };
  }

  Future<Map<String, dynamic>> _shopInfo() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT shop_name, owner_name, phone, address, gst_number, '
      'currency_code, currency_symbol, language_code, invoice_prefix, '
      'next_invoice_number, purchase_prefix, invoice_footer '
      'FROM shop_settings WHERE id = 1 LIMIT 1',
    );
    if (rows.isEmpty)
      return {'found': false, 'message': 'Shop settings nahi mile.'};
    final r = rows.first;
    // Safe fields only — never PIN, passwords or API keys.
    return {
      'found': true,
      'shop_name': r['shop_name'],
      'owner_name': _str(r['owner_name']),
      'phone': _str(r['phone']),
      'address': _str(r['address']),
      'gst_number': _str(r['gst_number']),
      'currency_code': r['currency_code'],
      'currency_symbol': r['currency_symbol'],
      'language_code': r['language_code'],
      'invoice_prefix': r['invoice_prefix'],
      'next_invoice_number': (r['next_invoice_number'] as num?)?.toInt() ?? 0,
      'purchase_prefix': r['purchase_prefix'],
      'invoice_footer': _str(r['invoice_footer']),
    };
  }

  Future<Map<String, dynamic>> _listReturns(Map<String, dynamic> args) async {
    final period = args['period'] as String? ?? 'this_month';
    final (start, end) = periodRange(period);
    final limit = _limit(args, 50, 100);
    final db = await _dbHelper.database;
    final saleReturns = await db.rawQuery(
      'SELECT return_number, return_date, invoice_number, customer_name, '
      'total_amount, refund_amount, refund_method, reason '
      'FROM sale_returns WHERE return_date >= ? AND return_date <= ? '
      'ORDER BY return_date DESC, id DESC LIMIT ?',
      [start, end, limit],
    );
    final purchaseReturns = await db.rawQuery(
      'SELECT return_number, return_date, purchase_number, supplier_name, '
      'total_amount, refund_amount, refund_method, reason '
      'FROM purchase_returns WHERE return_date >= ? AND return_date <= ? '
      'ORDER BY return_date DESC, id DESC LIMIT ?',
      [start, end, limit],
    );
    final saleTotal = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM sale_returns '
      'WHERE return_date >= ? AND return_date <= ?',
      [start, end],
    );
    final purchaseTotal = await _scalar(
      'SELECT COALESCE(SUM(total_amount),0) FROM purchase_returns '
      'WHERE return_date >= ? AND return_date <= ?',
      [start, end],
    );
    return {
      'period': period,
      'currency': 'PKR',
      'total_sale_returns_rs': _round2(saleTotal),
      'total_purchase_returns_rs': _round2(purchaseTotal),
      'sale_returns': [
        for (final r in saleReturns)
          {
            'return_number': r['return_number'],
            'date': _date(r['return_date']),
            'invoice': r['invoice_number'],
            'customer': r['customer_name'],
            'total_rs': _round2(_num(r['total_amount'])),
            'refund_rs': _round2(_num(r['refund_amount'])),
            'refund_method': r['refund_method'],
            'reason': _str(r['reason']),
          },
      ],
      'purchase_returns': [
        for (final r in purchaseReturns)
          {
            'return_number': r['return_number'],
            'date': _date(r['return_date']),
            'purchase_number': r['purchase_number'],
            'supplier': r['supplier_name'],
            'total_rs': _round2(_num(r['total_amount'])),
            'refund_rs': _round2(_num(r['refund_amount'])),
            'refund_method': r['refund_method'],
            'reason': _str(r['reason']),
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
