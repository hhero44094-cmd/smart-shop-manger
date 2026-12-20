import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/localization/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'presentation/navigation/main_shell.dart';
import 'presentation/screens/auth/lock_screen.dart';
import 'presentation/screens/auth/create_pin_screen.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/ai/ai_assistant_screen.dart';
import 'presentation/screens/auth/splash_screen.dart';
import 'presentation/screens/cash/cash_history_screen.dart';
import 'presentation/screens/categories/categories_screen.dart';
import 'presentation/screens/cash/cash_management_screen.dart';
import 'presentation/screens/cash/daily_cash_closing_screen.dart';
import 'presentation/screens/customers/add_edit_customer_screen.dart';
import 'presentation/screens/customers/customer_list_screen.dart';
import 'presentation/screens/expenses/add_edit_expense_screen.dart';
import 'presentation/screens/expenses/expense_management_screen.dart';
import 'presentation/screens/inventory/add_edit_product_screen.dart';
import 'presentation/screens/inventory/stock_management_screen.dart';
import 'presentation/screens/purchases/new_purchase_screen.dart';
import 'presentation/screens/purchases/purchase_history_screen.dart';
import 'presentation/screens/reports/profit_loss_screen.dart';
import 'presentation/screens/reports/reports_dashboard_screen.dart';
import 'presentation/screens/reports/sales_report_screen.dart';
import 'presentation/screens/reports/stock_report_screen.dart';
import 'presentation/screens/sales/new_sale_screen.dart';
import 'presentation/screens/sales/sales_history_screen.dart';
import 'presentation/screens/settings/app_settings_screen.dart';
import 'presentation/screens/settings/backup_restore_screen.dart';
import 'presentation/screens/suppliers/add_edit_supplier_screen.dart';
import 'presentation/screens/suppliers/supplier_list_screen.dart';
import 'providers/settings_provider.dart';

class SmartShopApp extends StatelessWidget {
  const SmartShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();

    return MaterialApp(
      title: 'Smart Shop Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settingsProvider.themeMode,
      locale: settingsProvider.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: AppRoutes.splash,
      routes: {
        AppRoutes.splash: (_) => const SplashScreen(),
        AppRoutes.lock: (_) => const LockScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.mainShell: (_) => const MainShell(),
        AppRoutes.newSale: (_) => const NewSaleScreen(),
        AppRoutes.salesHistory: (_) => const SalesHistoryScreen(),
        AppRoutes.newPurchase: (_) => const NewPurchaseScreen(),
        AppRoutes.purchaseHistory: (_) => const PurchaseHistoryScreen(),
        AppRoutes.addProduct: (_) => const AddEditProductScreen(),
        AppRoutes.stockManagement: (_) => const StockManagementScreen(),
        AppRoutes.customerList: (_) => const CustomerListScreen(),
        AppRoutes.addCustomer: (_) => const AddEditCustomerScreen(),
        AppRoutes.supplierList: (_) => const SupplierListScreen(),
        AppRoutes.addSupplier: (_) => const AddEditSupplierScreen(),
        AppRoutes.cashManagement: (_) => const CashManagementScreen(),
        AppRoutes.cashHistory: (_) => const CashHistoryScreen(),
        AppRoutes.dailyCashClosing: (_) => const DailyCashClosingScreen(),
        AppRoutes.expenseManagement: (_) => const ExpenseManagementScreen(),
        AppRoutes.addExpense: (_) => const AddEditExpenseScreen(),
        AppRoutes.profitLoss: (_) => const ProfitLossScreen(),
        AppRoutes.reportsDashboard: (_) => const ReportsDashboardScreen(),
        AppRoutes.salesReport: (_) => const SalesReportScreen(),
        AppRoutes.stockReport: (_) => const StockReportScreen(),
        AppRoutes.backupRestore: (_) => const BackupRestoreScreen(),
        AppRoutes.appSettings: (_) => const AppSettingsScreen(),
        AppRoutes.categories: (_) => const CategoriesScreen(),
        AppRoutes.createPin: (_) => const CreatePinScreen(allowSkip: true),
        AppRoutes.aiAssistant: (_) => const AiAssistantScreen(),
      },
    );
  }
}
