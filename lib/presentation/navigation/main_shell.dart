import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/sync_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../screens/auth/account_session.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/dashboard/sales_overview_screen.dart';
import '../screens/inventory/product_inventory_screen.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String lock = '/lock';
  static const String login = '/login';
  static const String mainShell = '/main';
  static const String newSale = '/new-sale';
  static const String salesHistory = '/sales-history';
  static const String newPurchase = '/new-purchase';
  static const String purchaseHistory = '/purchase-history';
  static const String addProduct = '/add-product';
  static const String stockManagement = '/stock-management';
  static const String customerList = '/customers';
  static const String addCustomer = '/add-customer';
  static const String supplierList = '/suppliers';
  static const String addSupplier = '/add-supplier';
  static const String cashManagement = '/cash-management';
  static const String cashHistory = '/cash-history';
  static const String dailyCashClosing = '/daily-cash-closing';
  static const String expenseManagement = '/expenses';
  static const String addExpense = '/add-expense';
  static const String profitLoss = '/profit-loss';
  static const String reportsDashboard = '/reports';
  static const String salesReport = '/sales-report';
  static const String stockReport = '/stock-report';
  static const String backupRestore = '/backup-restore';
  static const String appSettings = '/settings';
  static const String categories = '/categories';
  static const String createPin = '/create-pin';
  static const String aiAssistant = '/ai-assistant';
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    // When a background sync pull applies cloud changes, refresh every
    // provider so visible screens update without restarting the app.
    SyncService.instance.dataRevision.addListener(_onSyncDataChanged);
  }

  bool _reloadingFromSync = false;

  void _onSyncDataChanged() {
    if (!mounted || _reloadingFromSync) return;
    _reloadingFromSync = true;
    reloadAllProviders(context).whenComplete(() {
      _reloadingFromSync = false;
    });
  }

  @override
  void dispose() {
    SyncService.instance.dataRevision.removeListener(_onSyncDataChanged);
    super.dispose();
  }

  void _onSelectTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _openQuickActionSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('quick_actions'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    _QuickActionTile(
                      icon: Icons.shopping_cart_checkout_rounded,
                      label: context.tr('new_sale'),
                      color: AppColors.emerald,
                      filled: true,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.newSale);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.local_shipping_outlined,
                      label: context.tr('new_purchase'),
                      color: context.infoText,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.newPurchase);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.inventory_2_outlined,
                      label: context.tr('add_product'),
                      color: AppColors.emerald,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.addProduct);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.receipt_long_outlined,
                      label: context.tr('add_expense'),
                      color: AppColors.alertRed,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.addExpense);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.payments_outlined,
                      label: 'Receive Payment',
                      color: context.purpleText,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.customerList);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.lock_clock_outlined,
                      label: 'Close Day',
                      color: context.primaryText,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(
                          context,
                          AppRoutes.dailyCashClosing,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      const DashboardScreen(),
      const SalesOverviewScreen(),
      const ProductInventoryScreen(),
      _MoreModulesTab(
        onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
      ),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: _AppNavigationDrawer(
        onNavigateRoute: (route) {
          Navigator.pop(context);
          Navigator.pushNamed(context, route);
        },
        onSelectTab: (tabIdx) {
          Navigator.pop(context);
          _onSelectTab(tabIdx);
        },
      ),
      body: IndexedStack(index: _currentIndex, children: pages),
      floatingActionButton: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          gradient: AppGradients.emerald,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: AppColors.emerald.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FloatingActionButton(
          onPressed: _openQuickActionSheet,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const CircleBorder(),
          child: const Icon(Icons.add_rounded, size: 30),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A2138).withValues(alpha: 0.16),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BottomAppBar(
            shape: const CircularNotchedRectangle(),
            notchMargin: 6,
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkSurface
                : AppColors.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            elevation: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: context.tr('home'),
                  selected: _currentIndex == 0,
                  onTap: () => _onSelectTab(0),
                ),
                _NavItem(
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart_rounded,
                  label: context.tr('sales'),
                  selected: _currentIndex == 1,
                  onTap: () => _onSelectTab(1),
                ),
                const SizedBox(width: 48),
                _NavItem(
                  icon: Icons.inventory_2_outlined,
                  activeIcon: Icons.inventory_2_rounded,
                  label: context.tr('stock'),
                  selected: _currentIndex == 2,
                  onTap: () => _onSelectTab(2),
                ),
                _NavItem(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  label: context.tr('more'),
                  selected: _currentIndex == 3,
                  onTap: () => _onSelectTab(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.emerald : context.secondaryText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 18,
              height: 3,
              decoration: BoxDecoration(
                color: selected ? AppColors.emerald : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: filled
              ? null
              : Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: filled ? Colors.white : color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: filled ? Colors.white : context.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreModulesTab extends StatelessWidget {
  const _MoreModulesTab({required this.onOpenDrawer});

  final VoidCallback onOpenDrawer;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: onOpenDrawer,
        ),
        title: const Text('Accounts & Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.appSettings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        children: [
          // Shop Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.navySurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            ),
            child: Row(
              children: [
                const AppLogo(size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.shopName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        settings.phone.isNotEmpty
                            ? settings.phone
                            : '100% Offline Accounting',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.lock_outline, color: Colors.white70),
                  tooltip: 'Lock App',
                  onPressed: () {
                    context.read<AuthProvider>().lockApp();
                    Navigator.pushReplacementNamed(context, AppRoutes.lock);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionLabel(context, 'Accounts & Ledgers'),
          const SizedBox(height: 8),
          _ModuleGrid(
            items: [
              _ModuleItem(
                icon: Icons.people_outline_rounded,
                title: 'Customers (Udhaar)',
                subtitle: 'Balances & ledger',
                color: AppColors.emerald,
                route: AppRoutes.customerList,
              ),
              _ModuleItem(
                icon: Icons.local_shipping_outlined,
                title: 'Suppliers',
                subtitle: 'Payables & purchases',
                color: context.infoText,
                route: AppRoutes.supplierList,
              ),
              _ModuleItem(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Cash Management',
                subtitle: 'Cash in / out',
                color: context.primaryText,
                route: AppRoutes.cashManagement,
              ),
              _ModuleItem(
                icon: Icons.lock_clock_outlined,
                title: 'Daily Cash Closing',
                subtitle: 'Verify drawer cash',
                color: context.tealText,
                route: AppRoutes.dailyCashClosing,
              ),
              _ModuleItem(
                icon: Icons.receipt_long_outlined,
                title: 'Expenses',
                subtitle: 'Rent, bills, salary',
                color: AppColors.alertRed,
                route: AppRoutes.expenseManagement,
              ),
              _ModuleItem(
                icon: Icons.add_shopping_cart_rounded,
                title: 'Purchases',
                subtitle: 'History & returns',
                color: context.purpleText,
                route: AppRoutes.purchaseHistory,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _sectionLabel(context, 'Reports & Analytics'),
          const SizedBox(height: 8),
          _ModuleGrid(
            items: [
              _ModuleItem(
                icon: Icons.trending_up_rounded,
                title: 'Profit & Loss',
                subtitle: 'Margins & net profit',
                color: AppColors.emerald,
                route: AppRoutes.profitLoss,
              ),
              _ModuleItem(
                icon: Icons.assessment_outlined,
                title: 'Reports Center',
                subtitle: 'PDF & CSV export',
                color: context.infoText,
                route: AppRoutes.reportsDashboard,
              ),
              _ModuleItem(
                icon: Icons.history_rounded,
                title: 'Sales History',
                subtitle: 'Invoices & returns',
                color: context.amberText,
                route: AppRoutes.salesHistory,
              ),
              _ModuleItem(
                icon: Icons.auto_awesome_rounded,
                title: 'AI Assistant',
                subtitle: 'Hisaab ke sawal poochen',
                color: AppColors.emerald,
                route: AppRoutes.aiAssistant,
              ),
              _ModuleItem(
                icon: Icons.warehouse_outlined,
                title: 'Stock Alerts',
                subtitle: 'Adjust & reorder',
                color: AppColors.alertRed,
                route: AppRoutes.stockManagement,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _sectionLabel(context, 'Data & Preferences'),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.backup_outlined,
                    color: AppColors.emerald,
                  ),
                  title: Text(context.tr('backup_restore')),
                  subtitle: const Text('Local .db backup & CSV exports'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.backupRestore),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.settings_outlined,
                    color: context.primaryText,
                  ),
                  title: Text(context.tr('app_settings')),
                  subtitle: const Text('Shop profile, PIN, language, invoice'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.appSettings),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(color: context.secondaryText),
    );
  }
}

class _ModuleItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String route;

  const _ModuleItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.route,
  });
}

class _ModuleGrid extends StatelessWidget {
  const _ModuleGrid({required this.items});

  final List<_ModuleItem> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.55,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return AppCard(
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.pushNamed(context, item.route),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: item.color, size: 19),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AppNavigationDrawer extends StatelessWidget {
  const _AppNavigationDrawer({
    required this.onNavigateRoute,
    required this.onSelectTab,
  });

  final ValueChanged<String> onNavigateRoute;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              color: context.navySurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogo(size: 44),
                  const SizedBox(height: 10),
                  Text(
                    settings.shopName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Smart Shop Manager • Offline',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: Text(context.tr('home')),
              onTap: () => onSelectTab(0),
            ),
            ListTile(
              leading: const Icon(Icons.shopping_cart_outlined),
              title: Text(context.tr('new_sale')),
              onTap: () => onNavigateRoute(AppRoutes.newSale),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_outlined),
              title: Text(context.tr('sales_history')),
              onTap: () => onNavigateRoute(AppRoutes.salesHistory),
            ),
            ListTile(
              leading: const Icon(Icons.local_shipping_outlined),
              title: Text(context.tr('new_purchase')),
              onTap: () => onNavigateRoute(AppRoutes.newPurchase),
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(context.tr('product_inventory')),
              onTap: () => onSelectTab(2),
            ),
            ListTile(
              leading: const Icon(Icons.warehouse_outlined),
              title: Text(context.tr('stock_management')),
              onTap: () => onNavigateRoute(AppRoutes.stockManagement),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: Text(context.tr('customer_list')),
              onTap: () => onNavigateRoute(AppRoutes.customerList),
            ),
            ListTile(
              leading: const Icon(Icons.business_outlined),
              title: Text(context.tr('supplier_list')),
              onTap: () => onNavigateRoute(AppRoutes.supplierList),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(context.tr('cash_management')),
              onTap: () => onNavigateRoute(AppRoutes.cashManagement),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(context.tr('expense_management')),
              onTap: () => onNavigateRoute(AppRoutes.expenseManagement),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.trending_up_rounded),
              title: Text(context.tr('profit_and_loss')),
              onTap: () => onNavigateRoute(AppRoutes.profitLoss),
            ),
            ListTile(
              leading: const Icon(Icons.assessment_outlined),
              title: Text(context.tr('reports')),
              onTap: () => onNavigateRoute(AppRoutes.reportsDashboard),
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: Text(context.tr('backup_restore')),
              onTap: () => onNavigateRoute(AppRoutes.backupRestore),
            ),
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: const Text('Categories'),
              onTap: () => onNavigateRoute(AppRoutes.categories),
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome_rounded),
              title: const Text('AI Assistant'),
              onTap: () => onNavigateRoute(AppRoutes.aiAssistant),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(context.tr('app_settings')),
              onTap: () => onNavigateRoute(AppRoutes.appSettings),
            ),
          ],
        ),
      ),
    );
  }
}
