import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/formatters.dart';
import '../../core/utils/pdf_generator.dart';
import '../database/database_helper.dart';

/// Proper detailed report PDFs generated directly from app data
/// (full tables, not AI chat text): customers, udhaar, stock,
/// suppliers and this month's sales.
enum ShopReportType { customers, udhaar, stock, suppliers, salesThisMonth }

class ReportPdfService {
  ReportPdfService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  static const Map<ShopReportType, String> labels = {
    ShopReportType.customers: 'Customer PDF',
    ShopReportType.udhaar: 'Udhaar PDF',
    ShopReportType.stock: 'Stock PDF',
    ShopReportType.suppliers: 'Supplier PDF',
    ShopReportType.salesThisMonth: 'Sales PDF',
  };

  Future<({Uint8List bytes, String fileName})> build(
    ShopReportType type, {
    required String shopName,
    String currencySymbol = 'Rs',
  }) async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${now.year}-${two(now.month)}-${two(now.day)}';
    final money = (num v) =>
        AppFormatters.formatCurrency(v, symbol: currencySymbol);
    final db = await _dbHelper.database;

    switch (type) {
      case ShopReportType.customers:
      case ShopReportType.udhaar:
        final udhaarOnly = type == ShopReportType.udhaar;
        final rows = await db.rawQuery(
          'SELECT name, phone, current_balance FROM customers '
          'WHERE is_active = 1 ${udhaarOnly ? 'AND current_balance > 0 ' : ''}'
          'ORDER BY ${udhaarOnly ? 'current_balance DESC' : 'name COLLATE NOCASE ASC'}',
        );
        var total = 0.0;
        final data = <List<String>>[];
        for (var i = 0; i < rows.length; i++) {
          final balance = _num(rows[i]['current_balance']);
          total += balance;
          data.add([
            '${i + 1}',
            '${rows[i]['name'] ?? ''}',
            '${rows[i]['phone'] ?? ''}',
            money(balance),
            balance > 0
                ? 'Udhaar baqi'
                : balance < 0
                ? 'Advance'
                : 'Clear',
          ]);
        }
        final bytes = await PdfGenerator.generateTableReportPdf(
          shopName: shopName,
          title: udhaarOnly ? 'Udhaar Report' : 'Customer Report',
          subtitle: udhaarOnly
              ? '${rows.length} customer jin ka udhaar baqi hai'
              : 'Saaray customer (${rows.length})',
          headers: const ['#', 'Customer', 'Phone', 'Balance', 'Status'],
          rows: data,
          totalsRow: ['', 'Total', '', money(total), ''],
          cellAlignments: const {
            0: pw.Alignment.center,
            3: pw.Alignment.centerRight,
          },
          columnWidths: const {
            0: pw.FixedColumnWidth(30),
            1: pw.FlexColumnWidth(2.4),
            2: pw.FlexColumnWidth(1.8),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FlexColumnWidth(1.2),
          },
        );
        return (
          bytes: bytes,
          fileName: '${udhaarOnly ? 'udhaar' : 'customers'}-report-$stamp.pdf',
        );

      case ShopReportType.stock:
        final rows = await db.rawQuery(
          'SELECT name, unit, current_stock, sale_price FROM products '
          'WHERE is_active = 1 ORDER BY name COLLATE NOCASE ASC',
        );
        var totalValue = 0.0;
        var totalQty = 0.0;
        final data = <List<String>>[];
        for (var i = 0; i < rows.length; i++) {
          final qty = _num(rows[i]['current_stock']);
          final price = _num(rows[i]['sale_price']);
          final value = qty * price;
          totalQty += qty;
          totalValue += value;
          data.add([
            '${i + 1}',
            '${rows[i]['name'] ?? ''}',
            '${AppFormatters.formatNumber(qty, decimals: true)} ${rows[i]['unit'] ?? ''}',
            money(price),
            money(value),
          ]);
        }
        final bytes = await PdfGenerator.generateTableReportPdf(
          shopName: shopName,
          title: 'Stock Report',
          subtitle: 'Saari products (${rows.length}) - value sale price par',
          headers: const ['#', 'Product', 'Stock', 'Sale Price', 'Value'],
          rows: data,
          totalsRow: [
            '',
            'Total',
            AppFormatters.formatNumber(totalQty, decimals: true),
            '',
            money(totalValue),
          ],
          cellAlignments: const {
            0: pw.Alignment.center,
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
          },
          columnWidths: const {
            0: pw.FixedColumnWidth(34),
            1: pw.FlexColumnWidth(3),
            2: pw.FlexColumnWidth(1.4),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FlexColumnWidth(1.6),
          },
        );
        return (bytes: bytes, fileName: 'stock-report-$stamp.pdf');

      case ShopReportType.suppliers:
        final rows = await db.rawQuery(
          'SELECT company_name, phone, current_balance FROM suppliers '
          'WHERE is_active = 1 ORDER BY company_name COLLATE NOCASE ASC',
        );
        var total = 0.0;
        final data = <List<String>>[];
        for (var i = 0; i < rows.length; i++) {
          final balance = _num(rows[i]['current_balance']);
          total += balance;
          data.add([
            '${i + 1}',
            '${rows[i]['company_name'] ?? ''}',
            '${rows[i]['phone'] ?? ''}',
            money(balance),
            balance > 0
                ? 'Dena hai'
                : balance < 0
                ? 'Advance diya'
                : 'Clear',
          ]);
        }
        final bytes = await PdfGenerator.generateTableReportPdf(
          shopName: shopName,
          title: 'Supplier Report',
          subtitle: 'Saaray supplier (${rows.length})',
          headers: const ['#', 'Supplier', 'Phone', 'Payable', 'Status'],
          rows: data,
          totalsRow: ['', 'Total dena hai', '', money(total), ''],
          cellAlignments: const {
            0: pw.Alignment.center,
            3: pw.Alignment.centerRight,
          },
          columnWidths: const {
            0: pw.FixedColumnWidth(30),
            1: pw.FlexColumnWidth(2.4),
            2: pw.FlexColumnWidth(1.8),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FlexColumnWidth(1.2),
          },
        );
        return (bytes: bytes, fileName: 'suppliers-report-$stamp.pdf');

      case ShopReportType.salesThisMonth:
        final start = DateTime(now.year, now.month, 1);
        final rows = await db.rawQuery(
          'SELECT sale_date, invoice_number, customer_name, total_amount, '
          'paid_amount, due_amount FROM sales '
          'WHERE is_void = 0 AND sale_date >= ? '
          'ORDER BY sale_date ASC, id ASC',
          [start.toIso8601String()],
        );
        var total = 0.0;
        var paid = 0.0;
        var due = 0.0;
        final data = <List<String>>[];
        for (final r in rows) {
          total += _num(r['total_amount']);
          paid += _num(r['paid_amount']);
          due += _num(r['due_amount']);
          data.add([
            AppFormatters.formatDate(r['sale_date'], pattern: 'dd MMM'),
            '${r['invoice_number'] ?? ''}',
            '${r['customer_name'] ?? ''}',
            money(_num(r['total_amount'])),
            money(_num(r['paid_amount'])),
            money(_num(r['due_amount'])),
          ]);
        }
        final monthLabel = AppFormatters.formatDate(now, pattern: 'MMMM yyyy');
        final bytes = await PdfGenerator.generateTableReportPdf(
          shopName: shopName,
          title: 'Sales Report',
          subtitle: '$monthLabel - ${rows.length} sales',
          headers: const [
            'Date',
            'Invoice',
            'Customer',
            'Total',
            'Paid',
            'Due',
          ],
          rows: data,
          totalsRow: ['', '', 'Total', money(total), money(paid), money(due)],
          cellAlignments: const {
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
          },
          columnWidths: const {
            0: pw.FlexColumnWidth(1.1),
            1: pw.FlexColumnWidth(1.3),
            2: pw.FlexColumnWidth(2.2),
            3: pw.FlexColumnWidth(1.3),
            4: pw.FlexColumnWidth(1.3),
            5: pw.FlexColumnWidth(1.3),
          },
        );
        return (bytes: bytes, fileName: 'sales-report-$stamp.pdf');
    }
  }

  double _num(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
}
