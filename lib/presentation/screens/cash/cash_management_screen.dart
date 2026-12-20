import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/cash_model.dart';
import '../../../data/repositories/cash_repository.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../navigation/main_shell.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

class CashManagementScreen extends StatefulWidget {
  const CashManagementScreen({super.key});

  @override
  State<CashManagementScreen> createState() => _CashManagementScreenState();
}

class _CashManagementScreenState extends State<CashManagementScreen> {
  final CashRepository _cashRepo = CashRepository();

  double _cashInHand = 0;
  DailyCashSummary? _todaySummary;
  List<Map<String, dynamic>> _weeklyFlow = [];
  List<CashTransaction> _recentEntries = [];
  bool _loading = true;
  bool _hideBalance = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final results = await Future.wait([
      _cashRepo.getCashInHand(),
      _cashRepo.getDailyCashSummary(now),
      _cashRepo.getWeeklyCashFlow(7),
      _cashRepo.getCashTransactions(limit: 10),
    ]);
    if (!mounted) return;
    setState(() {
      _cashInHand = results[0] as double;
      _todaySummary = results[1] as DailyCashSummary;
      _weeklyFlow = results[2] as List<Map<String, dynamic>>;
      _recentEntries = results[3] as List<CashTransaction>;
      _loading = false;
    });
  }

  Future<void> _openCashEntryDialog(String type) async {
    final isCashIn = type == 'IN';
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final symbol = context.read<SettingsProvider>().currencySymbol;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCashIn ? 'Add Cash In' : 'Add Cash Out'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Title *',
                  hintText: isCashIn
                      ? 'e.g. Owner Cash Deposit'
                      : 'e.g. Owner Drawing',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(labelText: 'Amount ($symbol) *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: partyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Party / Person (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(100, 40),
              backgroundColor: isCashIn
                  ? AppColors.emerald
                  : AppColors.alertRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isCashIn ? 'Save Cash In' : 'Save Cash Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (titleCtrl.text.trim().isEmpty || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid title and amount.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    await _cashRepo.addManualCashTransaction(
      transactionType: type,
      title: titleCtrl.text.trim(),
      amount: amt,
      partyName: partyCtrl.text.trim(),
      notes: notesCtrl.text.trim(),
    );
    if (!mounted) return;
    await context.read<DashboardProvider>().loadDashboard();
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cash Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_clock_outlined),
            tooltip: 'Daily Cash Closing',
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.dailyCashClosing,
            ).then((_) => _loadData()),
          ),
        ],
      ),
      body: _loading && _todaySummary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: AppColors.emerald,
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Hero Navy Cash Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.primaryNavy,
                          AppColors.primaryNavyLight,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Cash in Hand',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () => setState(
                                      () => _hideBalance = !_hideBalance,
                                    ),
                                    child: Icon(
                                      _hideBalance
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 16,
                                      color: Colors.white60,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _hideBalance
                                    ? '$symbol ••••••'
                                    : AppFormatters.formatCurrency(
                                        _cashInHand,
                                        symbol: symbol,
                                      ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Updated ${AppFormatters.formatTime(DateTime.now())}',
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_todaySummary != null)
                    Row(
                      children: [
                        Expanded(
                          child: _FlowMiniCard(
                            label: "Today's Cash In",
                            value: AppFormatters.formatCurrency(
                              _todaySummary!.totalCashIn,
                              symbol: symbol,
                            ),
                            color: AppColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _FlowMiniCard(
                            label: "Today's Cash Out",
                            value: AppFormatters.formatCurrency(
                              _todaySummary!.totalCashOut,
                              symbol: symbol,
                            ),
                            color: AppColors.alertRed,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _FlowMiniCard(
                            label: 'Net Cash Flow',
                            value: AppFormatters.formatCurrency(
                              _todaySummary!.netCashFlow,
                              symbol: symbol,
                            ),
                            color: _todaySummary!.netCashFlow >= 0
                                ? AppColors.emerald
                                : AppColors.alertRed,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),

                  // Cash Flow Chart
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cash Flow This Week',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        AppBarChart(
                          height: 165,
                          currencySymbol: symbol,
                          showSecondary: true,
                          points: _weeklyFlow
                              .map(
                                (w) => BarPointData(
                                  label: w['label'] as String,
                                  value: w['cash_in'] as double,
                                  secondaryValue: w['cash_out'] as double,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Quick Actions
                  Text(
                    'Quick Actions',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CashActionBox(
                          icon: Icons.arrow_downward_rounded,
                          label: 'Cash In',
                          color: AppColors.emerald,
                          onTap: () => _openCashEntryDialog('IN'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CashActionBox(
                          icon: Icons.arrow_upward_rounded,
                          label: 'Cash Out',
                          color: AppColors.alertRed,
                          onTap: () => _openCashEntryDialog('OUT'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CashActionBox(
                          icon: Icons.lock_clock_outlined,
                          label: 'Daily Closing',
                          color: AppColors.infoBlue,
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.dailyCashClosing,
                          ).then((_) => _loadData()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  SectionHeader(
                    title: 'Recent Cash Entries',
                    actionLabel: 'See All',
                    onActionTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.cashHistory,
                    ).then((_) => _loadData()),
                  ),
                  const SizedBox(height: 8),
                  if (_recentEntries.isEmpty)
                    const EmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'No cash transactions yet',
                      subtitle:
                          'Sales, expenses, and manual cash entries appear here.',
                    )
                  else
                    ..._recentEntries.map((tx) {
                      final isIn = tx.isCashIn;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: isIn
                                    ? AppColors.emeraldSoft
                                    : AppColors.alertRedSoft,
                                child: Icon(
                                  isIn
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  size: 18,
                                  color: isIn
                                      ? AppColors.emerald
                                      : AppColors.alertRed,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      AppFormatters.formatRelativeDateTime(
                                        tx.transactionDate,
                                        datePattern: settings.dateFormat,
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  isIn ? tx.amount : -tx.amount,
                                  symbol: symbol,
                                  showSign: true,
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isIn
                                      ? AppColors.emerald
                                      : AppColors.alertRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _FlowMiniCard extends StatelessWidget {
  const _FlowMiniCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CashActionBox extends StatelessWidget {
  const _CashActionBox({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
