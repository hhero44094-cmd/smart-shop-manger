import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/pdf_generator.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';

class ProfitLossScreen extends StatefulWidget {
  const ProfitLossScreen({super.key});

  @override
  State<ProfitLossScreen> createState() => _ProfitLossScreenState();
}

class _ProfitLossScreenState extends State<ProfitLossScreen> {
  final ReportRepository _reportRepo = ReportRepository();

  String _period = 'THIS_MONTH'; // THIS_MONTH, LAST_MONTH, THIS_YEAR, CUSTOM
  late DateTime _startDate;
  late DateTime _endDate;
  ProfitAndLossData? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _applyPreset('THIS_MONTH');
  }

  void _applyPreset(String preset) {
    final now = DateTime.now();
    _period = preset;
    if (preset == 'THIS_MONTH') {
      _startDate = DateTime(now.year, now.month, 1);
      _endDate = DateTime(now.year, now.month, now.day);
    } else if (preset == 'LAST_MONTH') {
      _startDate = DateTime(now.year, now.month - 1, 1);
      _endDate = DateTime(now.year, now.month, 0);
    } else if (preset == 'THIS_YEAR') {
      _startDate = DateTime(now.year, 1, 1);
      _endDate = DateTime(now.year, now.month, now.day);
    }
    _loadData();
  }

  Future<void> _pickCustomRange() async {
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (range != null) {
      setState(() {
        _period = 'CUSTOM';
        _startDate = range.start;
        _endDate = range.end;
      });
      _loadData();
    }
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final pnl = await _reportRepo.getProfitAndLoss(_startDate, _endDate);
    if (!mounted) return;
    setState(() {
      _data = pnl;
      _loading = false;
    });
  }

  Future<void> _exportPdf() async {
    if (_data == null) return;
    final settings = context.read<SettingsProvider>().settings;
    final bytes = await PdfGenerator.generateProfitLossPdf(
      pnl: _data!,
      settings: settings,
    );
    await PdfGenerator.sharePdf(bytes, 'Profit_and_Loss.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profit & Loss'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Export PDF',
            onPressed: _exportPdf,
          ),
        ],
      ),
      body: _loading && _data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('This Month'),
                        selected: _period == 'THIS_MONTH',
                        onSelected: (_) => _applyPreset('THIS_MONTH'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Last Month'),
                        selected: _period == 'LAST_MONTH',
                        onSelected: (_) => _applyPreset('LAST_MONTH'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('This Year'),
                        selected: _period == 'THIS_YEAR',
                        onSelected: (_) => _applyPreset('THIS_YEAR'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Custom'),
                        selected: _period == 'CUSTOM',
                        onSelected: (_) => _pickCustomRange(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (_data != null) ...[
                  // Hero Net Profit Navy Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.primaryNavy,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Net Profit',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppFormatters.formatCurrency(
                            _data!.netProfit,
                            symbol: symbol,
                          ),
                          style: TextStyle(
                            color: _data!.netProfit >= 0
                                ? Colors.white
                                : const Color(0xFFFCA5A5),
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                              child: Text(
                                '${_data!.netProfitChangePercent >= 0 ? '↑' : '↓'} ${_data!.netProfitChangePercent.abs().toStringAsFixed(0)}% vs previous period',
                                style: TextStyle(
                                  color: _data!.netProfitChangePercent >= 0
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFFFCA5A5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${AppFormatters.formatDate(_startDate, pattern: settings.dateFormat)} - ${AppFormatters.formatDate(_endDate, pattern: settings.dateFormat)}',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4 KPI Cards Grid
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 2.05,
                    children: [
                      _PnlMetricCard(
                        label: 'Net Sales',
                        value: AppFormatters.formatCurrency(
                          _data!.netSales,
                          symbol: symbol,
                        ),
                        sub:
                            'Returns: ${AppFormatters.formatCurrency(_data!.salesReturns, symbol: symbol)}',
                        subColor: AppColors.emerald,
                      ),
                      _PnlMetricCard(
                        label: 'Cost of Goods',
                        value: AppFormatters.formatCurrency(
                          _data!.costOfGoodsSold,
                          symbol: symbol,
                        ),
                        sub: 'Weighted Avg Cost',
                        subColor: AppColors.textSecondary,
                      ),
                      _PnlMetricCard(
                        label: 'Gross Profit',
                        value: AppFormatters.formatCurrency(
                          _data!.grossProfit,
                          symbol: symbol,
                        ),
                        sub:
                            'Margin: ${_data!.grossMarginPercent.toStringAsFixed(1)}%',
                        subColor: AppColors.emerald,
                      ),
                      _PnlMetricCard(
                        label: 'Total Expenses',
                        value: AppFormatters.formatCurrency(
                          _data!.totalExpenses,
                          symbol: symbol,
                        ),
                        sub:
                            'Ratio: ${_data!.expenseRatioPercent.toStringAsFixed(1)}%',
                        subColor: AppColors.alertRed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Profit Trend Line Chart
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profit Trend (6 Months)',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        AppLineChart(
                          height: 170,
                          currencySymbol: symbol,
                          points: _data!.profitTrend
                              .map(
                                (p) => LinePointData(
                                  label: p.label,
                                  value: p.netProfit,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Breakdown Margin Bars
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Margin Breakdown',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        _MarginProgressRow(
                          label: 'Gross Margin',
                          percent: _data!.grossMarginPercent,
                          color: AppColors.emerald,
                        ),
                        const SizedBox(height: 10),
                        _MarginProgressRow(
                          label: 'Expense Ratio',
                          percent: _data!.expenseRatioPercent,
                          color: AppColors.alertRed,
                        ),
                        const SizedBox(height: 10),
                        _MarginProgressRow(
                          label: 'Net Margin',
                          percent: _data!.netMarginPercent,
                          color: AppColors.infoBlue,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  ElevatedButton.icon(
                    onPressed: _exportPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export Profit & Loss PDF'),
                  ),
                ],
              ],
            ),
    );
  }
}

class _PnlMetricCard extends StatelessWidget {
  const _PnlMetricCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.subColor,
  });

  final String label;
  final String value;
  final String sub;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MarginProgressRow extends StatelessWidget {
  const _MarginProgressRow({
    required this.label,
    required this.percent,
    required this.color,
  });

  final String label;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final normalized = (percent.abs() / 100).clamp(0.0, 1.0);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: normalized,
            minHeight: 7,
            backgroundColor: AppColors.cardBackground,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
