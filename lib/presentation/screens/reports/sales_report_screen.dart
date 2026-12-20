import 'dart:io';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  final ReportRepository _reportRepo = ReportRepository();

  late DateTime _startDate;
  late DateTime _endDate;
  SalesReportData? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await _reportRepo.getSalesReport(_startDate, _endDate);
    if (!mounted) return;
    setState(() {
      _report = data;
      _loading = false;
    });
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _load();
    }
  }

  Future<void> _exportPdf() async {
    if (_report == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generateSalesReportPdf(
      report: _report!,
      settings: settings,
    );
    await PdfGenerator.sharePdf(bytes, 'Sales_Report.pdf');
  }

  Future<void> _exportCsv() async {
    final csv = await _reportRepo.exportSalesCsv(_startDate, _endDate);
    final file = await _reportRepo.saveCsvToExportsFolder(
      'sales_report.csv',
      csv,
    );
    await Share.shareXFiles([XFile(file.path)], subject: 'Sales Report CSV');
  }

  Future<void> _exportExcel() async {
    if (_report == null) return;
    final workbook = xl.Excel.createExcel();
    final sheet = workbook['Sales Report'];
    sheet.appendRow([
      xl.TextCellValue('Invoice'),
      xl.TextCellValue('Date'),
      xl.TextCellValue('Customer'),
      xl.TextCellValue('Total'),
      xl.TextCellValue('Paid'),
      xl.TextCellValue('Due'),
      xl.TextCellValue('Status'),
    ]);
    for (final s in _report!.sales) {
      sheet.appendRow([
        xl.TextCellValue(s.invoiceNumber),
        xl.TextCellValue(s.saleDate),
        xl.TextCellValue(s.customerName),
        xl.DoubleCellValue(s.totalAmount),
        xl.DoubleCellValue(s.paidAmount),
        xl.DoubleCellValue(s.dueAmount),
        xl.TextCellValue(s.paymentStatus),
      ]);
    }

    final encoded = workbook.encode();
    if (encoded == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'exports', 'sales_report.xlsx'));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(encoded, flush: true);
    await Share.shareXFiles([XFile(file.path)], subject: 'Sales Report Excel');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Report'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exportPdf,
          ),
        ],
      ),
      body: _loading && _report == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  onTap: _pickRange,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: AppColors.primaryNavy,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${AppFormatters.formatDate(_startDate, pattern: settings.dateFormat)} - ${AppFormatters.formatDate(_endDate, pattern: settings.dateFormat)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (_report != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: AppCard(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Net Sales',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppFormatters.formatCurrency(
                                  _report!.netSales,
                                  symbol: symbol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppCard(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Orders',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${_report!.totalOrders}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppCard(
                          padding: const EdgeInsets.all(11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Avg Sale',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppFormatters.formatCurrency(
                                  _report!.averageOrderValue,
                                  symbol: symbol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daily Sales',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        AppBarChart(
                          height: 165,
                          currencySymbol: symbol,
                          points: _report!.dailySeries
                              .take(10)
                              .map(
                                (d) => BarPointData(
                                  label: d.label.split(' ').first,
                                  value: d.sales,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_report!.topProducts.isNotEmpty) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Top Products',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          ..._report!.topProducts
                              .take(5)
                              .map(
                                (p) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p.productName,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleSmall,
                                        ),
                                      ),
                                      Text(
                                        '${AppFormatters.formatNumber(p.quantitySold, decimals: true)} sold',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        AppFormatters.formatCurrency(
                                          p.totalRevenue,
                                          symbol: symbol,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (_report!.topCustomers.isNotEmpty) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Top Customers',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          ..._report!.topCustomers
                              .take(5)
                              .map(
                                (c) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          c.customerName,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleSmall,
                                        ),
                                      ),
                                      Text(
                                        '${c.orderCount} orders',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        AppFormatters.formatCurrency(
                                          c.totalAmount,
                                          symbol: symbol,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Export Buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _exportPdf,
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 17,
                          ),
                          label: const Text('PDF'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportCsv,
                          icon: const Icon(
                            Icons.table_chart_outlined,
                            size: 17,
                          ),
                          label: const Text('CSV'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportExcel,
                          icon: const Icon(Icons.grid_on_outlined, size: 17),
                          label: const Text('Excel'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}
