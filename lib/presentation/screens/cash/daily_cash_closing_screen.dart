import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/cash_model.dart';
import '../../../data/repositories/cash_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/status_badge.dart';

class DailyCashClosingScreen extends StatefulWidget {
  const DailyCashClosingScreen({super.key});

  @override
  State<DailyCashClosingScreen> createState() => _DailyCashClosingScreenState();
}

class _DailyCashClosingScreenState extends State<DailyCashClosingScreen> {
  final CashRepository _cashRepo = CashRepository();
  final TextEditingController _countedCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  DailyCashSummary? _summary;
  List<CashClosing> _recentClosings = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _countedCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final summary = await _cashRepo.getDailyCashSummary(_selectedDate);
    final closings = await _cashRepo.getRecentCashClosings(limit: 10);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _recentClosings = closings;
      if (summary.existingClosing != null) {
        _countedCtrl.text = summary.existingClosing!.actualCashCounted
            .toStringAsFixed(0);
        _notesCtrl.text = summary.existingClosing!.notes;
      } else {
        _countedCtrl.text = summary.expectedClosingCash.toStringAsFixed(0);
        _notesCtrl.clear();
      }
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadData();
    }
  }

  Future<void> _closeDay() async {
    if (_summary == null || _summary!.existingClosing != null) return;
    final counted = double.tryParse(_countedCtrl.text.trim());
    if (counted == null || counted < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid counted cash amount.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final ok = await ConfirmDialog.show(
      context,
      title: 'Close Day (${_summary!.dateKey})?',
      message:
          'Closing will lock this day\'s cash verification record. Continue?',
      confirmLabel: 'Close Day',
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    try {
      await _cashRepo.saveDailyCashClosing(
        date: _selectedDate,
        actualCashCounted: counted,
        notes: _notesCtrl.text,
      );
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Daily cash closing saved!'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;
    final bool isClosed = _summary?.existingClosing != null;
    final double counted = double.tryParse(_countedCtrl.text.trim()) ?? 0;
    final double diff = _summary != null
        ? (isClosed
              ? _summary!.existingClosing!.difference
              : counted - _summary!.expectedClosingCash)
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Cash Closing'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: _pickDate,
          ),
        ],
      ),
      body: _loading || _summary == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  onTap: _pickDate,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: AppColors.primaryNavy,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            AppFormatters.formatDate(
                              _selectedDate,
                              pattern: settings.dateFormat,
                            ),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      isClosed
                          ? const StatusBadge(
                              label: 'Closed & Locked',
                              tone: BadgeTone.success,
                            )
                          : Text(
                              AppFormatters.formatDayName(_selectedDate),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                AppCard(
                  child: Column(
                    children: [
                      _summaryRow(
                        'Opening Cash',
                        AppFormatters.formatCurrency(
                          _summary!.openingCash,
                          symbol: symbol,
                        ),
                      ),
                      _summaryRow(
                        'Total Cash Sales',
                        AppFormatters.formatCurrency(
                          _summary!.totalCashSales,
                          symbol: symbol,
                        ),
                        valueColor: AppColors.emerald,
                      ),
                      _summaryRow(
                        'Cash from Customers',
                        AppFormatters.formatCurrency(
                          _summary!.cashFromCustomers,
                          symbol: symbol,
                        ),
                        valueColor: AppColors.emerald,
                      ),
                      if (_summary!.otherCashIn > 0)
                        _summaryRow(
                          'Other Cash In',
                          AppFormatters.formatCurrency(
                            _summary!.otherCashIn,
                            symbol: symbol,
                          ),
                          valueColor: AppColors.emerald,
                        ),
                      const Divider(height: 16),
                      _summaryRow(
                        'Total Expenses',
                        '- ${AppFormatters.formatCurrency(_summary!.totalExpenses, symbol: symbol)}',
                        valueColor: AppColors.alertRed,
                      ),
                      _summaryRow(
                        'Cash Paid to Suppliers',
                        '- ${AppFormatters.formatCurrency(_summary!.cashToSuppliers, symbol: symbol)}',
                        valueColor: AppColors.alertRed,
                      ),
                      if (_summary!.otherCashOut > 0)
                        _summaryRow(
                          'Other Cash Out',
                          '- ${AppFormatters.formatCurrency(_summary!.otherCashOut, symbol: symbol)}',
                          valueColor: AppColors.alertRed,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                AppCard(
                  color: AppColors.cardBackground,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Expected Closing Cash',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        AppFormatters.formatCurrency(
                          _summary!.expectedClosingCash,
                          symbol: symbol,
                        ),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: _countedCtrl,
                  enabled: !isClosed,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Actual Cash Counted ($symbol)',
                    prefixIcon: const Icon(Icons.calculate_outlined),
                  ),
                ),
                const SizedBox(height: 10),

                AppCard(
                  color: diff.abs() < 0.01
                      ? AppColors.emeraldSoft
                      : AppColors.warningAmberSoft,
                  borderColor: diff.abs() < 0.01
                      ? AppColors.emerald.withValues(alpha: 0.3)
                      : AppColors.warningAmber.withValues(alpha: 0.4),
                  child: Row(
                    children: [
                      Icon(
                        diff.abs() < 0.01
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        color: diff.abs() < 0.01
                            ? AppColors.emerald
                            : AppColors.warningAmberDark,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Difference',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              diff.abs() < 0.01
                                  ? 'Perfect match! Cash is balanced.'
                                  : (diff > 0
                                        ? 'Cash excess of ${AppFormatters.formatCurrency(diff, symbol: symbol)}'
                                        : 'Cash short by ${AppFormatters.formatCurrency(diff.abs(), symbol: symbol)}'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppFormatters.formatCurrency(
                          diff,
                          symbol: symbol,
                          showSign: true,
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: diff.abs() < 0.01
                              ? AppColors.emerald
                              : AppColors.warningAmberDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (!isClosed) ...[
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Closing Notes (Optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _closeDay,
                    icon: const Icon(Icons.lock_outline_rounded),
                    label: Text(_saving ? 'Closing...' : 'Close Day'),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      "Closing will lock this day's cash verification",
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],

                if (_recentClosings.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Recent Closings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  ..._recentClosings.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.closingDate,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  'Expected: ${AppFormatters.formatCurrency(c.expectedClosingCash, symbol: symbol)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppFormatters.formatCurrency(
                                    c.actualCashCounted,
                                    symbol: symbol,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  'Diff: ${AppFormatters.formatCurrency(c.difference, symbol: symbol, showSign: true)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.difference.abs() < 0.01
                                        ? AppColors.emerald
                                        : AppColors.alertRed,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}
