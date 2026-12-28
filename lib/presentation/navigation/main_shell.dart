import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/dashboard/sales_overview_screen.dart';
import '../screens/inventory/product_inventory_screen.dart';
import '../widgets/glossy_button.dart';
import '../widgets/glossy_card.dart';
import '../widgets/glossy_header.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String lock = '/lock';
  static const String createPin = '/create-pin';
  static const String mainShell = '/main';
  static const String newSale = '/new-sale';
  static const String salesHistory = '/sales-history';
  static const String newPurchase = '/new-purchase';
  static const String purchaseHistory = '/purchase-history';
  static const String addProduct = '/add-product';
  static const String stockManagement = '/stock-management';
  static const String categories = '/categories';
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
  static const String aiAssistant = '/ai-assistant';
  static const String backupRestore = '/backup-restore';
  static const String appSettings = '/settings';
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
  }

  void _onSelectTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _openQuickActionSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlossySectionHeader(
                  title: context.tr('quick_actions'),
                  leadingIcon: Icons.bolt_rounded,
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
                      color: AppColors.infoBlue,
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
                      color: AppColors.purpleAccent,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.customerList);
                      },
                    ),
                    _QuickActionTile(
                      icon: Icons.auto_awesome_rounded,
                      label: 'AI Assistant',
                      color: AppColors.tealAccent,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.pushNamed(context, AppRoutes.aiAssistant);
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
      extendBody: true,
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
      bottomNavigationBar: _FloatingGlossyBottomDock(
        currentIndex: _currentIndex,
        onSelectTab: _onSelectTab,
        onCenterAddTap: _openQuickActionSheet,
      ),
    );
  }
}

class _FloatingGlossyBottomDock extends StatelessWidget {
  const _FloatingGlossyBottomDock({
    required this.currentIndex,
    required this.onSelectTab,
    required this.onCenterAddTap,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCenterAddTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final dockColor = isDark ? AppColors.darkSurface : AppColors.surfaceWhite;
    final dockBorder = isDark ? AppColors.darkBorder : AppColors.border;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: SizedBox(
          height: 82,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Floating Rounded Pill Bar
              Container(
                height: 62,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: dockColor,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: dockBorder, width: 1),
                  boxShadow: AppShadows.bottomDockShadow(context),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _DockNavItem(
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      label: context.tr('home'),
                      selected: currentIndex == 0,
                      onTap: () => onSelectTab(0),
                    ),
                    _DockNavItem(
                      icon: Icons.bar_chart_outlined,
                      activeIcon: Icons.bar_chart_rounded,
                      label: context.tr('sales'),
                      selected: currentIndex == 1,
                      onTap: () => onSelectTab(1),
                    ),
                    const SizedBox(width: 62),
                    _DockNavItem(
                      icon: Icons.inventory_2_outlined,
                      activeIcon: Icons.inventory_2_rounded,
                      label: context.tr('stock'),
                      selected: currentIndex == 2,
                      onTap: () => onSelectTab(2),
                    ),
                    _DockNavItem(
                      icon: Icons.grid_view_outlined,
                      activeIcon: Icons.grid_view_rounded,
                      label: context.tr('more'),
                      selected: currentIndex == 3,
                      onTap: () => onSelectTab(3),
                    ),
                  ],
                ),
              ),

              // Center Big Raised Glossy Emerald + Button
              Positioned(
                top: 0,
                child: GestureDetector(
                  onTap: onCenterAddTap,
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppGradients.emeraldButton,
                      border: Border.all(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        width: 4,
                      ),
                      boxShadow: AppShadows.emeraldGlow(opacity: 0.45),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockNavItem extends StatelessWidget {
  const _DockNavItem({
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
    final color = selected ? AppColors.emerald : AppColors.textSub(context);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? activeIcon : icon, color: color, size: 22),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 3,
                width: selected ? 20 : 0,
                decoration: BoxDecoration(
                  color: AppColors.emerald,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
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
    final isDark = AppColors.isDark(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: filled ? AppGradients.emeraldButton : null,
          color: filled
              ? null
              : (isDark ? AppColors.darkCard : color.withValues(alpha: 0.08)),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: filled
              ? null
              : Border.all(color: color.withValues(alpha: 0.25)),
          boxShadow: filled ? AppShadows.emeraldGlow(opacity: 0.28) : null,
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
                fontWeight: FontWeight.w700,
                color: filled ? Colors.white : AppColors.textMain(context),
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

    return GlossyScaffold(
      header: GlossyPageHeader(
        title: 'Accounts & Reports',
        showBackButton: false,
        leading: GlossyCircleIconButton(
          icon: Icons.menu_rounded,
          onTap: onOpenDrawer,
        ),
        actions: [
          GlossyCircleIconButton(
            icon: Icons.settings_outlined,
            onTap: () => Navigator.pushNamed(context, AppRoutes.appSettings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          // Shop Banner Hero Card
          GlossyHeroCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: AppGradients.emeraldButton,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                            : 'Offline-First • Sync Ready',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                GlossyCircleIconButton(
                  icon: Icons.lock_outline_rounded,
                  tooltip: 'Lock App',
                  onTap: () {
                    context.read<AuthProvider>().lockApp();
                    Navigator.pushReplacementNamed(context, AppRoutes.lock);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // AI Assistant Quick Banner
          GlossyHeroCard(
            gradient: AppGradients.aiBanner,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            onTap: () => Navigator.pushNamed(context, AppRoutes.aiAssistant),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Assistant',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        'Sab se zyada kya bika? Munafa kitna hua? Yahan poochen',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                GlossyCircleIconButton(
                  icon: Icons.chevron_right_rounded,
                  size: 32,
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.aiAssistant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const GlossySectionHeader(title: 'Accounts & Ledgers'),
          const SizedBox(height: 10),
          _ModuleGrid(
            items: [
              _ModuleItem(
                icon: Icons.people_outline_rounded,
                title: 'Customers (Udhaar)',
                subtitle: 'Balances & WhatsApp',
                color: AppColors.emerald,
                route: AppRoutes.customerList,
              ),
              _ModuleItem(
                icon: Icons.local_shipping_outlined,
                title: 'Suppliers',
                subtitle: 'Payables & purchases',
                color: AppColors.infoBlue,
                route: AppRoutes.supplierList,
              ),
              _ModuleItem(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Cash Management',
                subtitle: 'Cash in / out',
                color: AppColors.primaryNavy,
                route: AppRoutes.cashManagement,
              ),
              _ModuleItem(
                icon: Icons.lock_clock_outlined,
                title: 'Daily Cash Closing',
                subtitle: 'Verify drawer cash',
                color: AppColors.tealAccent,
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
                color: AppColors.purpleAccent,
                route: AppRoutes.purchaseHistory,
              ),
            ],
          ),
          const SizedBox(height: 18),

          const GlossySectionHeader(title: 'Reports & Catalog'),
          const SizedBox(height: 10),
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
                subtitle: 'PDF, CSV & Excel',
                color: AppColors.infoBlue,
                route: AppRoutes.reportsDashboard,
              ),
              _ModuleItem(
                icon: Icons.history_rounded,
                title: 'Sales History',
                subtitle: 'Invoices & returns',
                color: AppColors.warningAmberDark,
                route: AppRoutes.salesHistory,
              ),
              _ModuleItem(
                icon: Icons.category_outlined,
                title: 'Categories',
                subtitle: 'Products & expenses',
                color: AppColors.pinkAccent,
                route: AppRoutes.categories,
              ),
            ],
          ),
          const SizedBox(height: 18),

          const GlossySectionHeader(title: 'Data, Printer & Settings'),
          const SizedBox(height: 10),
          GlossyCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.warehouse_outlined,
                    color: AppColors.alertRed,
                  ),
                  title: const Text('Stock Management & Alerts'),
                  subtitle: const Text('Low stock, reorder & adjustments'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.stockManagement),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.backup_outlined,
                    color: AppColors.emerald,
                  ),
                  title: Text(context.tr('backup_restore')),
                  subtitle: const Text('Local .db backup, restore & CSV'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.backupRestore),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.settings_outlined,
                    color: AppColors.infoBlue,
                  ),
                  title: Text(context.tr('app_settings')),
                  subtitle: const Text(
                    'Shop, Thermal Printer, PIN, Sync & Theme',
                  ),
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
        childAspectRatio: 1.52,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return GlossyCard(
          padding: const EdgeInsets.all(12),
          bottomAccentColor: item.color,
          onTap: () => Navigator.pushNamed(context, item.route),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.14),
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
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              18,
              MediaQuery.of(context).padding.top + 18,
              18,
              18,
            ),
            decoration: const BoxDecoration(gradient: AppGradients.headerWave),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: AppGradients.emeraldButton,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                  ),
                ),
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
                  'Smart Shop Manager',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: Text(context.tr('home')),
                  onTap: () => onSelectTab(0),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.auto_awesome_outlined,
                    color: AppColors.emerald,
                  ),
                  title: const Text('AI Assistant'),
                  onTap: () => onNavigateRoute(AppRoutes.aiAssistant),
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
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Categories'),
                  onTap: () => onNavigateRoute(AppRoutes.categories),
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
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(context.tr('app_settings')),
                  onTap: () => onNavigateRoute(AppRoutes.appSettings),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
