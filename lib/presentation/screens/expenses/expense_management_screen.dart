import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/expense_model.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chart_widgets.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import 'add_edit_expense_screen.dart';

class ExpenseManagementScreen extends StatefulWidget {
  const ExpenseManagementScreen({super.key});

  @override
  State<ExpenseManagementScreen> createState() =>
      _ExpenseManagementScreenState();
}

class _ExpenseManagementScreenState extends State<ExpenseManagementScreen> {
  final ExpenseRepository _expenseRepo = ExpenseRepository();

  double _monthTotal = 0;
  List<ExpenseCategorySummary> _breakdown = [];
  List<Expense> _expenses = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 0);

    final results = await Future.wait([
      _expenseRepo.getExpenseTotal(startDate: monthStart, endDate: monthEnd),
      _expenseRepo.getExpenseCategoryBreakdown(
        startDate: monthStart,
        endDate: monthEnd,
      ),
      _expenseRepo.getExpenses(limit: 100),
    ]);

    if (!mounted) return;
    setState(() {
      _monthTotal = results[0] as double;
      _breakdown = results[1] as List<ExpenseCategorySummary>;
      _expenses = results[2] as List<Expense>;
      _loading = false;
    });
  }

  Future<void> _voidExpense(Expense expense) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Void Expense?',
      message:
          'Void "${expense.title}" (${AppFormatters.formatCurrency(expense.amount)})? Cash balance will be adjusted.',
      confirmLabel: 'Void Expense',
      isDestructive: true,
    );
    if (!ok || !mounted) return;

    await _expenseRepo.voidExpense(expense.id!);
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
        title: const Text('Expense Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add Expense',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddEditExpenseScreen()),
              );
              _loadData();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: AppColors.emerald,
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                children: [
                  // Month Total & Pie Chart Card
                  AppCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total Expenses\nThis Month',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    AppFormatters.formatCurrency(
                                      _monthTotal,
                                      symbol: symbol,
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineMedium,
                                  ),
                                ],
                              ),
                            ),
                            AppDonutChart(
                              size: 110,
                              isDonut: false,
                              slices: _breakdown
                                  .map(
                                    (b) => DonutSliceData(
                                      label: b.categoryName,
                                      value: b.totalAmount,
                                      color: AppConstants.colorFromHex(
                                        b.colorHex,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                        if (_breakdown.isNotEmpty) ...[
                          const Divider(height: 20),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: _breakdown.map((b) {
                              final pct = _monthTotal > 0
                                  ? (b.totalAmount / _monthTotal) * 100
                                  : 0.0;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: AppConstants.colorFromHex(
                                        b.colorHex,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${b.categoryName} ${pct.toStringAsFixed(0)}%',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_breakdown.isNotEmpty) ...[
                    Text(
                      'Expense Categories',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _breakdown.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final b = _breakdown[i];
                          final c = AppConstants.colorFromHex(b.colorHex);
                          return SizedBox(
                            width: 122,
                            child: AppCard(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: c.withValues(
                                          alpha: 0.14,
                                        ),
                                        child: Icon(
                                          Icons.receipt_long_outlined,
                                          size: 13,
                                          color: c,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          b.categoryName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelLarge,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    AppFormatters.formatCurrency(
                                      b.totalAmount,
                                      symbol: symbol,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${b.entryCount} entries',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  Text(
                    'Recent Expenses',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (_expenses.isEmpty)
                    EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No expenses recorded',
                      subtitle:
                          'Record shop rent, utility bills, salaries, and transport.',
                      actionLabel: 'Add Expense',
                      onAction: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AddEditExpenseScreen(),
                          ),
                        );
                        _loadData();
                      },
                    )
                  else
                    ..._expenses.map((exp) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AddEditExpenseScreen(expense: exp),
                              ),
                            );
                            _loadData();
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.alertRedSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.receipt_outlined,
                                  color: AppColors.alertRed,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      exp.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${exp.categoryName} • ${AppFormatters.formatDate(exp.expenseDate, pattern: settings.dateFormat)}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(
                                  exp.amount,
                                  symbol: symbol,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.alertRed,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: AppColors.textMuted,
                                ),
                                onPressed: () => _voidExpense(exp),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AddEditExpenseScreen()),
          );
          _loadData();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
    );
  }
}
