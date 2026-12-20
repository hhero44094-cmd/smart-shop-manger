import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';

class ReportsDashboardScreen extends StatefulWidget {
  const ReportsDashboardScreen({super.key});

  @override
  State<ReportsDashboardScreen> createState() => _ReportsDashboardScreenState();
}

class _ReportsDashboardScreenState extends State<ReportsDashboardScreen> {
  final ReportRepository _reportRepo = ReportRepository();

  late DateTime _startDate;
  late DateTime _endDate;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickDateRange() async {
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
    }
  }

  Future<void> _exportCsv(String type) async {
    setState(() => _exporting = true);
    try {
      late String csv;
      late String fileName;
      switch (type) {
        case 'SALES':
          csv = await _reportRepo.exportSalesCsv(_startDate, _endDate);
          fileName = 'sales_report.csv';
          break;
        case 'PURCHASES':
          csv = await _reportRepo.exportPurchasesCsv(_startDate, _endDate);
          fileName = 'purchases_report.csv';
          break;
        case 'STOCK':
          csv = await _reportRepo.exportStockCsv();
          fileName = 'stock_report.csv';
          break;
        case 'CUSTOMERS':
          csv = await _reportRepo.exportCustomersCsv();
          fileName = 'customers_udhaar.csv';
          break;
        case 'EXPENSES':
          csv = await _reportRepo.exportExpensesCsv(_startDate, _endDate);
          fileName = 'expenses_report.csv';
          break;
        default:
          return;
      }

      final file = await _reportRepo.saveCsvToExportsFolder(fileName, csv);
      await Share.shareXFiles([XFile(file.path)], subject: fileName);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            onTap: _pickDateRange,
            child: Row(
              children: [
                const Icon(
                  Icons.date_range_outlined,
                  color: AppColors.primaryNavy,
                  size: 20,
                ),
                const SizedBox(width: 10),
                const Text('Date Range: '),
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
          const SizedBox(height: 14),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              _ReportTile(
                icon: Icons.shopping_cart_outlined,
                color: AppColors.infoBlue,
                title: 'Sales Report',
                subtitle: 'Daily, weekly & monthly',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.salesReport),
              ),
              _ReportTile(
                icon: Icons.inventory_2_outlined,
                color: AppColors.purpleAccent,
                title: 'Stock Report',
                subtitle: 'Value & movement',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.stockReport),
              ),
              _ReportTile(
                icon: Icons.trending_up_rounded,
                color: AppColors.emerald,
                title: 'Profit & Loss',
                subtitle: 'Net profit summary',
                onTap: () => Navigator.pushNamed(context, AppRoutes.profitLoss),
              ),
              _ReportTile(
                icon: Icons.local_shipping_outlined,
                color: AppColors.warningAmberDark,
                title: 'Purchase Report',
                subtitle: 'Supplier purchases',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.purchaseHistory),
              ),
              _ReportTile(
                icon: Icons.people_outline_rounded,
                color: AppColors.tealAccent,
                title: 'Customer Udhaar',
                subtitle: 'Balances & history',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.customerList),
              ),
              _ReportTile(
                icon: Icons.receipt_long_outlined,
                color: AppColors.alertRed,
                title: 'Expense Report',
                subtitle: 'Category wise',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.expenseManagement),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Text(
            'Quick CSV Exports (Offline)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _CsvRow(
                  label: 'Export Sales CSV',
                  busy: _exporting,
                  onTap: () => _exportCsv('SALES'),
                ),
                const Divider(height: 1),
                _CsvRow(
                  label: 'Export Purchases CSV',
                  busy: _exporting,
                  onTap: () => _exportCsv('PURCHASES'),
                ),
                const Divider(height: 1),
                _CsvRow(
                  label: 'Export Stock Inventory CSV',
                  busy: _exporting,
                  onTap: () => _exportCsv('STOCK'),
                ),
                const Divider(height: 1),
                _CsvRow(
                  label: 'Export Customers Udhaar CSV',
                  busy: _exporting,
                  onTap: () => _exportCsv('CUSTOMERS'),
                ),
                const Divider(height: 1),
                _CsvRow(
                  label: 'Export Expenses CSV',
                  busy: _exporting,
                  onTap: () => _exportCsv('EXPENSES'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CsvRow extends StatelessWidget {
  const _CsvRow({required this.label, required this.busy, required this.onTap});

  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.table_chart_outlined, color: AppColors.emerald),
      title: Text(label),
      trailing: const Icon(Icons.share_outlined, size: 18),
      onTap: busy ? null : onTap,
    );
  }
}
