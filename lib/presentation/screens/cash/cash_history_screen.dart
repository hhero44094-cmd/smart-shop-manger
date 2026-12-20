import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/cash_model.dart';
import '../../../data/repositories/cash_repository.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/search_bar_widget.dart';
import '../../widgets/status_badge.dart';

class CashHistoryScreen extends StatefulWidget {
  const CashHistoryScreen({super.key});

  @override
  State<CashHistoryScreen> createState() => _CashHistoryScreenState();
}

class _CashHistoryScreenState extends State<CashHistoryScreen> {
  final CashRepository _cashRepo = CashRepository();
  final TextEditingController _searchCtrl = TextEditingController();

  String _typeFilter = 'ALL'; // ALL, IN, OUT
  List<CashTransaction> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _cashRepo.getCashTransactions(
      searchQuery: _searchCtrl.text,
      transactionType: _typeFilter == 'ALL' ? null : _typeFilter,
    );
    if (!mounted) return;
    setState(() {
      _entries = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final symbol = settings.currencySymbol;

    return Scaffold(
      appBar: AppBar(title: const Text('Cash Transaction History')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                SearchBarWidget(
                  controller: _searchCtrl,
                  hintText: 'Search cash entries...',
                  onChanged: (_) => _load(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _typeFilter == 'ALL',
                      onSelected: (_) {
                        setState(() => _typeFilter = 'ALL');
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Cash In'),
                      selected: _typeFilter == 'IN',
                      onSelected: (_) {
                        setState(() => _typeFilter = 'IN');
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Cash Out'),
                      selected: _typeFilter == 'OUT',
                      onSelected: (_) {
                        setState(() => _typeFilter = 'OUT');
                        _load();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _entries.isEmpty
                ? const EmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No cash entries found',
                    subtitle: 'All cash inflows and outflows are logged here.',
                  )
                : RefreshIndicator(
                    color: AppColors.emerald,
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: _entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final tx = _entries[index];
                        final isIn = tx.isCashIn;
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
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
                                      '${AppFormatters.formatRelativeDateTime(tx.transactionDate, datePattern: settings.dateFormat)}'
                                      '${tx.partyName.isNotEmpty ? ' • ${tx.partyName}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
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
                                  const SizedBox(height: 3),
                                  StatusBadge(
                                    label: isIn ? 'Cash In' : 'Cash Out',
                                    tone: isIn
                                        ? BadgeTone.success
                                        : BadgeTone.danger,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
