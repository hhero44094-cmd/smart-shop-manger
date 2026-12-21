import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/models/customer_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/sale_model.dart';
import '../../data/models/shop_settings_model.dart';
import '../../data/repositories/report_repository.dart';
import 'formatters.dart';

/// One question/answer pair in an AI Assistant PDF report.
class AiReportEntry {
  const AiReportEntry({required this.question, required this.answer});
  final String question;
  final String answer;
}

class PdfGenerator {
  PdfGenerator._();

  static final PdfColor _navy = PdfColor.fromHex('#14243A');
  static final PdfColor _emerald = PdfColor.fromHex('#16A36A');
  static final PdfColor _cardBg = PdfColor.fromHex('#F5F7FA');
  static final PdfColor _border = PdfColor.fromHex('#E2E8F0');
  static final PdfColor _muted = PdfColor.fromHex('#64748B');
  static final PdfColor _red = PdfColor.fromHex('#E05252');

  static Future<Uint8List> generateInvoicePdf({
    required Sale sale,
    required ShopSettingsModel settings,
    CustomerModel? customer,
  }) async {
    final doc = pw.Document();
    pw.ImageProvider? logoImage;
    if (settings.showLogoOnInvoice &&
        settings.logoPath != null &&
        settings.logoPath!.isNotEmpty) {
      try {
        final file = File(settings.logoPath!);
        if (await file.exists()) {
          logoImage = pw.MemoryImage(await file.readAsBytes());
        }
      } catch (_) {}
    }

    final symbol = settings.currencySymbol;
    final dateFmt = settings.dateFormat;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logoImage != null) ...[
                    pw.Container(
                      width: 48,
                      height: 48,
                      decoration: pw.BoxDecoration(
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: _border),
                      ),
                      child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                    ),
                    pw.SizedBox(width: 12),
                  ],
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        settings.shopName,
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      if (settings.address.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 2),
                          child: pw.Text(
                            settings.address,
                            style: pw.TextStyle(fontSize: 10, color: _muted),
                          ),
                        ),
                      if (settings.phone.isNotEmpty)
                        pw.Text(
                          'Phone: ${settings.phone}',
                          style: pw.TextStyle(fontSize: 10, color: _muted),
                        ),
                      if (settings.showGstOnInvoice &&
                          settings.gstNumber.isNotEmpty)
                        pw.Text(
                          'GST: ${settings.gstNumber}',
                          style: pw.TextStyle(fontSize: 10, color: _muted),
                        ),
                    ],
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'INVOICE',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    sale.invoiceNumber,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    AppFormatters.formatDateTime(
                      sale.saleDate,
                      datePattern: dateFmt,
                    ),
                    style: pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: pw.BoxDecoration(
                      color: sale.paymentStatus == 'PAID'
                          ? PdfColor.fromHex('#E8F7F0')
                          : PdfColor.fromHex('#FEF3C7'),
                      borderRadius: pw.BorderRadius.circular(10),
                    ),
                    child: pw.Text(
                      sale.paymentStatus,
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: sale.paymentStatus == 'PAID'
                            ? _emerald
                            : PdfColor.fromHex('#D97706'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Divider(color: _border),
          pw.SizedBox(height: 10),

          // Bill To
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Bill To',
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      customer?.name ?? sale.customerName,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    if (customer != null && customer.phone.isNotEmpty)
                      pw.Text(
                        customer.phone,
                        style: pw.TextStyle(fontSize: 9.5, color: _muted),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Payment Type',
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '${sale.paymentType} Sale',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Items Table
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: _navy),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: pw.TextStyle(fontSize: 10, color: _navy),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            border: pw.TableBorder.symmetric(
              inside: pw.BorderSide(color: _border, width: 0.5),
              outside: pw.BorderSide(color: _border, width: 0.5),
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(3.2),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(1.4),
              3: const pw.FlexColumnWidth(1.2),
              4: const pw.FlexColumnWidth(1.6),
            },
            headers: ['Item', 'Qty', 'Rate', 'Disc', 'Amount'],
            data: sale.items.map((item) {
              return [
                item.productName,
                '${AppFormatters.formatNumber(item.quantity, decimals: true)} ${item.unit}',
                AppFormatters.formatCurrency(item.unitPrice, symbol: symbol),
                item.discountAmount > 0
                    ? AppFormatters.formatCurrency(
                        item.discountAmount,
                        symbol: symbol,
                      )
                    : '-',
                AppFormatters.formatCurrency(item.totalPrice, symbol: symbol),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 16),

          // Totals
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 230,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _cardBg,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  children: [
                    _pdfSummaryRow(
                      'Subtotal',
                      AppFormatters.formatCurrency(
                        sale.subtotal,
                        symbol: symbol,
                      ),
                    ),
                    _pdfSummaryRow(
                      'Discount',
                      '- ${AppFormatters.formatCurrency(sale.totalDiscount, symbol: symbol)}',
                    ),
                    pw.Divider(color: _border),
                    _pdfSummaryRow(
                      'Grand Total',
                      AppFormatters.formatCurrency(
                        sale.totalAmount,
                        symbol: symbol,
                      ),
                      bold: true,
                      fontSize: 13,
                    ),
                    pw.SizedBox(height: 4),
                    _pdfSummaryRow(
                      'Amount Paid',
                      AppFormatters.formatCurrency(
                        sale.paidAmount,
                        symbol: symbol,
                      ),
                      valueColor: _emerald,
                    ),
                    _pdfSummaryRow(
                      'Balance Due',
                      AppFormatters.formatCurrency(
                        sale.dueAmount,
                        symbol: symbol,
                      ),
                      valueColor: sale.dueAmount > 0 ? _red : _navy,
                      bold: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 24),

          // Footer + Barcode
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  settings.invoiceFooter,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.code128(),
                  data: sale.invoiceNumber,
                  width: 180,
                  height: 36,
                  drawText: true,
                  textStyle: pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> generatePaymentReceiptPdf({
    required CustomerPayment payment,
    required CustomerModel customer,
    required ShopSettingsModel settings,
  }) async {
    final doc = pw.Document();
    final symbol = settings.currencySymbol;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              settings.shopName,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            if (settings.phone.isNotEmpty)
              pw.Text(
                settings.phone,
                style: pw.TextStyle(fontSize: 9.5, color: _muted),
              ),
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#E8F7F0'),
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Text(
                'PAYMENT RECEIVED',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _emerald,
                ),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              AppFormatters.formatCurrency(payment.amount, symbol: symbol),
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.Text(
              'Method: ${payment.paymentMethod}',
              style: pw.TextStyle(fontSize: 10, color: _muted),
            ),
            pw.SizedBox(height: 14),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    customer.name,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  if (customer.phone.isNotEmpty)
                    pw.Text(
                      customer.phone,
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                  if (customer.address.isNotEmpty)
                    pw.Text(
                      customer.address,
                      style: pw.TextStyle(fontSize: 9.5, color: _muted),
                    ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            _pdfSummaryRow('Receipt No.', payment.receiptNumber, bold: true),
            _pdfSummaryRow(
              'Date & Time',
              AppFormatters.formatDateTime(
                payment.paymentDate,
                datePattern: settings.dateFormat,
              ),
            ),
            pw.Divider(color: _border),
            _pdfSummaryRow(
              'Previous Balance',
              AppFormatters.formatCurrency(
                payment.previousBalance,
                symbol: symbol,
              ),
            ),
            _pdfSummaryRow(
              'Amount Received',
              AppFormatters.formatCurrency(payment.amount, symbol: symbol),
              valueColor: _emerald,
              bold: true,
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: payment.remainingBalance > 0
                    ? PdfColor.fromHex('#FDECEC')
                    : PdfColor.fromHex('#E8F7F0'),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: _pdfSummaryRow(
                'Remaining Balance',
                AppFormatters.formatCurrency(
                  payment.remainingBalance,
                  symbol: symbol,
                ),
                valueColor: payment.remainingBalance > 0 ? _red : _emerald,
                bold: true,
              ),
            ),
            pw.Spacer(),
            pw.Text(
              'Received with thanks.',
              style: pw.TextStyle(fontSize: 10, color: _muted),
            ),
            pw.SizedBox(height: 8),
            pw.BarcodeWidget(
              barcode: pw.Barcode.code128(),
              data: payment.receiptNumber,
              width: 160,
              height: 32,
              drawText: true,
              textStyle: pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> generateSalesReportPdf({
    required SalesReportData report,
    required ShopSettingsModel settings,
  }) async {
    final doc = pw.Document();
    final symbol = settings.currencySymbol;
    final dateRange =
        '${AppFormatters.formatDate(report.startDate, pattern: settings.dateFormat)} - ${AppFormatters.formatDate(report.endDate, pattern: settings.dateFormat)}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    settings.shopName,
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    'Sales Report ($dateRange)',
                    style: pw.TextStyle(fontSize: 11, color: _muted),
                  ),
                ],
              ),
              pw.Text(
                'Generated: ${AppFormatters.formatDate(DateTime.now())}',
                style: pw.TextStyle(fontSize: 9, color: _muted),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _metricCol(
                  'Net Sales',
                  AppFormatters.formatCurrency(report.netSales, symbol: symbol),
                ),
                _metricCol('Orders', '${report.totalOrders}'),
                _metricCol(
                  'Avg Sale',
                  AppFormatters.formatCurrency(
                    report.averageOrderValue,
                    symbol: symbol,
                  ),
                ),
                _metricCol(
                  'Gross Profit',
                  AppFormatters.formatCurrency(
                    report.grossProfit,
                    symbol: symbol,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Top Selling Products',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: _navy),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: pw.TextStyle(fontSize: 9.5, color: _navy),
            headers: ['Product', 'Qty Sold', 'Revenue'],
            data: report.topProducts
                .map(
                  (tp) => [
                    tp.productName,
                    '${AppFormatters.formatNumber(tp.quantitySold, decimals: true)} ${tp.unit}',
                    AppFormatters.formatCurrency(
                      tp.totalRevenue,
                      symbol: symbol,
                    ),
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Invoices',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: _navy),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: pw.TextStyle(fontSize: 9, color: _navy),
            headers: ['Invoice', 'Date', 'Customer', 'Total', 'Paid', 'Status'],
            data: report.sales
                .map(
                  (s) => [
                    s.invoiceNumber,
                    AppFormatters.formatDate(
                      s.saleDate,
                      pattern: settings.dateFormat,
                    ),
                    s.customerName,
                    AppFormatters.formatCurrency(s.totalAmount, symbol: symbol),
                    AppFormatters.formatCurrency(s.paidAmount, symbol: symbol),
                    s.paymentStatus,
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> generateStockReportPdf({
    required StockReportData report,
    required ShopSettingsModel settings,
  }) async {
    final doc = pw.Document();
    final symbol = settings.currencySymbol;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Text(
            '${settings.shopName} — Stock Valuation Report',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.Text(
            'Generated: ${AppFormatters.formatDateTime(DateTime.now())}',
            style: pw.TextStyle(fontSize: 9.5, color: _muted),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _metricCol(
                  'Total Stock Value',
                  AppFormatters.formatCurrency(
                    report.valuation.totalCostValue,
                    symbol: symbol,
                  ),
                ),
                _metricCol('Products', '${report.valuation.totalProducts}'),
                _metricCol('Low Stock', '${report.valuation.lowStockCount}'),
                _metricCol(
                  'Out of Stock',
                  '${report.valuation.outOfStockCount}',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: _navy),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: pw.TextStyle(fontSize: 8.5, color: _navy),
            headers: [
              'SKU',
              'Product',
              'Category',
              'Stock',
              'Avg Cost',
              'Sale Price',
              'Value',
            ],
            data: report.allProducts
                .map(
                  (prod) => [
                    prod.sku,
                    prod.name,
                    prod.categoryName ?? '-',
                    '${AppFormatters.formatNumber(prod.currentStock, decimals: true)} ${prod.unit}',
                    AppFormatters.formatCurrency(
                      prod.avgCostPrice,
                      symbol: symbol,
                    ),
                    AppFormatters.formatCurrency(
                      prod.salePrice,
                      symbol: symbol,
                    ),
                    AppFormatters.formatCurrency(
                      prod.stockValue,
                      symbol: symbol,
                    ),
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> generateProfitLossPdf({
    required ProfitAndLossData pnl,
    required ShopSettingsModel settings,
  }) async {
    final doc = pw.Document();
    final symbol = settings.currencySymbol;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${settings.shopName} — Profit & Loss Statement',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.Text(
              'Period: ${AppFormatters.formatDate(pnl.startDate)} to ${AppFormatters.formatDate(pnl.endDate)}',
              style: pw.TextStyle(fontSize: 10, color: _muted),
            ),
            pw.SizedBox(height: 18),
            _pdfSummaryRow(
              'Gross Sales',
              AppFormatters.formatCurrency(pnl.grossSales, symbol: symbol),
            ),
            _pdfSummaryRow(
              'Less: Sales Returns',
              '- ${AppFormatters.formatCurrency(pnl.salesReturns, symbol: symbol)}',
              valueColor: _red,
            ),
            pw.Divider(color: _border),
            _pdfSummaryRow(
              'Net Sales',
              AppFormatters.formatCurrency(pnl.netSales, symbol: symbol),
              bold: true,
            ),
            _pdfSummaryRow(
              'Less: Cost of Goods Sold (Weighted Avg)',
              '- ${AppFormatters.formatCurrency(pnl.costOfGoodsSold, symbol: symbol)}',
              valueColor: _red,
            ),
            pw.Divider(color: _border),
            _pdfSummaryRow(
              'Gross Profit (${pnl.grossMarginPercent.toStringAsFixed(1)}%)',
              AppFormatters.formatCurrency(pnl.grossProfit, symbol: symbol),
              bold: true,
              valueColor: _emerald,
            ),
            _pdfSummaryRow(
              'Less: Operating Expenses (${pnl.expenseRatioPercent.toStringAsFixed(1)}%)',
              '- ${AppFormatters.formatCurrency(pnl.totalExpenses, symbol: symbol)}',
              valueColor: _red,
            ),
            pw.Divider(color: _navy, thickness: 1.5),
            _pdfSummaryRow(
              'Net Profit (${pnl.netMarginPercent.toStringAsFixed(1)}%)',
              AppFormatters.formatCurrency(pnl.netProfit, symbol: symbol),
              bold: true,
              fontSize: 14,
              valueColor: pnl.netProfit >= 0 ? _emerald : _red,
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// Clean A4 PDF of AI Assistant question/answer pairs (one answer or
  /// the whole chat). Long answers flow across pages.
  static Future<Uint8List> generateAiReportPdf({
    required String shopName,
    required List<AiReportEntry> entries,
    DateTime? generatedAt,
  }) async {
    final doc = pw.Document();
    final now = generatedAt ?? DateTime.now();
    final name = shopName.trim().isEmpty ? 'Smart Shop Manager' : shopName;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'AI Assistant report',
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ],
        ),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _pdfSafe(name),
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    'AI Assistant Report',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                ],
              ),
              pw.Text(
                AppFormatters.formatDateTime(now),
                style: pw.TextStyle(fontSize: 9.5, color: _muted),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Divider(color: _border),
          pw.SizedBox(height: 6),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) ...[
              pw.SizedBox(height: 10),
              pw.Divider(color: _border),
              pw.SizedBox(height: 10),
            ],
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#E8F7F0'),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Sawal',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    _pdfSafe(entries[i].question),
                    style: pw.TextStyle(
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Jawab',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _muted,
              ),
            ),
            pw.SizedBox(height: 4),
            ..._pdfParagraphs(entries[i].answer),
          ],
        ],
      ),
    );

    return doc.save();
  }

  /// Answer text as wrapped paragraphs (one widget per line so long
  /// answers break cleanly across pages).
  static List<pw.Widget> _pdfParagraphs(String text) {
    final widgets = <pw.Widget>[];
    for (final rawLine in text.split('\n')) {
      final line = _pdfSafe(rawLine).trimRight();
      if (line.trim().isEmpty) {
        widgets.add(pw.SizedBox(height: 6));
      } else {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Text(
              line,
              style: pw.TextStyle(fontSize: 11, color: _navy, lineSpacing: 3),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  /// Built-in PDF fonts cover Latin-1 only; Roman Urdu/English is fine,
  /// but map common punctuation and drop anything else (e.g. Urdu script)
  /// instead of letting it render as broken glyphs.
  static String _pdfSafe(String text) {
    final mapped = text
        .replaceAll('…', '...')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('•', '-')
        .replaceAll('\u00A0', ' ');
    return String.fromCharCodes(
      mapped.runes.where((r) => r == 10 || (r >= 32 && r <= 255)),
    );
  }

  /// Professional table report PDF (customers, udhaar, stock, suppliers,
  /// sales): shop header, date, navy table header repeated per page,
  /// optional bold totals row, page numbers in the footer.
  static Future<Uint8List> generateTableReportPdf({
    required String shopName,
    required String title,
    String? subtitle,
    required List<String> headers,
    required List<List<String>> rows,
    List<String>? totalsRow,
    Map<int, pw.Alignment>? cellAlignments,
    Map<int, pw.TableColumnWidth>? columnWidths,
    DateTime? generatedAt,
  }) async {
    final doc = pw.Document();
    final now = generatedAt ?? DateTime.now();
    final name = shopName.trim().isEmpty ? 'Smart Shop Manager' : shopName;
    final data = <List<String>>[
      for (final row in rows) [for (final cell in row) _pdfSafe(cell)],
      if (totalsRow != null) [for (final cell in totalsRow) _pdfSafe(cell)],
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              _pdfSafe(title),
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ],
        ),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _pdfSafe(name),
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    _pdfSafe(title),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: _emerald,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 2),
                      child: pw.Text(
                        _pdfSafe(subtitle),
                        style: pw.TextStyle(fontSize: 9.5, color: _muted),
                      ),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Date',
                    style: pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                  pw.Text(
                    AppFormatters.formatDate(now),
                    style: pw.TextStyle(
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    AppFormatters.formatTime(now),
                    style: pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          if (rows.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Text(
                'Koi record nahi hai.',
                style: pw.TextStyle(fontSize: 11, color: _muted),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(color: _navy),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
              headerAlignment: pw.Alignment.centerLeft,
              cellStyle: pw.TextStyle(fontSize: 9.5, color: _navy),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 5,
              ),
              cellAlignments: cellAlignments ?? const {},
              columnWidths: columnWidths,
              oddRowDecoration: pw.BoxDecoration(color: _cardBg),
              border: pw.TableBorder.symmetric(
                inside: pw.BorderSide(color: _border, width: 0.5),
                outside: pw.BorderSide(color: _border, width: 0.5),
              ),
              headers: [for (final h in headers) _pdfSafe(h)],
              data: data,
              // Bold the totals row (last row) when present.
              textStyleBuilder: (index, cell, rowNum) {
                if (totalsRow != null && rowNum == data.length) {
                  return pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  );
                }
                return null;
              },
              cellDecoration: (index, cell, rowNum) {
                if (totalsRow != null && rowNum == data.length) {
                  return pw.BoxDecoration(color: PdfColor.fromHex('#E8F7F0'));
                }
                return const pw.BoxDecoration();
              },
            ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> printPdf(Uint8List bytes, String title) async {
    await Printing.layoutPdf(name: title, onLayout: (_) async => bytes);
  }

  static Future<void> sharePdf(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path)], subject: fileName);
  }

  static pw.Widget _pdfSummaryRow(
    String label,
    String value, {
    bool bold = false,
    double fontSize = 10.5,
    PdfColor? valueColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: _navy,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: valueColor ?? _navy,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _metricCol(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 9, color: _muted)),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _navy,
          ),
        ),
      ],
    );
  }
}
