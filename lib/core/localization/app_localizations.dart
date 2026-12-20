import 'package:flutter/material.dart';

class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [Locale('en'), Locale('ur')];

  bool get isUrdu => locale.languageCode == 'ur';

  String tr(String key) {
    final lang = locale.languageCode;
    final map = _localizedValues[lang] ?? _localizedValues['en']!;
    return map[key] ?? _localizedValues['en']![key] ?? key;
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_name': 'Smart Shop Manager',
      'tagline': 'Sales, Stock & Ledger',
      'offline_badge': 'Offline-First Accounting',
      'welcome_back': 'Welcome Back',
      'enter_pin': 'Enter your PIN to continue',
      'use_fingerprint': 'Use Fingerprint',
      'secure_offline': 'Secure Offline Access',
      'wrong_pin': 'Incorrect PIN. Please try again.',
      'home': 'Home',
      'sales': 'Sales',
      'stock': 'Stock',
      'accounts': 'Accounts',
      'reports': 'Reports',
      'more': 'More',
      'good_morning': 'Good Morning',
      'todays_sales': "Today's Sales",
      'net_profit': 'Net Profit',
      'gross_profit': 'Gross Profit',
      'cash_in_hand': 'Cash in Hand',
      'orders': 'Orders',
      'low_stock_alert': 'Low Stock Alert',
      'quick_actions': 'Quick Actions',
      'new_sale': 'New Sale',
      'new_purchase': 'New Purchase',
      'add_product': 'Add Product',
      'udhaar': 'Udhaar',
      'weekly_sales': 'Weekly Sales',
      'sales_overview': 'Sales Overview',
      'sales_history': 'Sales History',
      'sale_details': 'Sale Details',
      'save_sale': 'Save Sale',
      'save_purchase': 'Save Purchase',
      'product_inventory': 'Product Inventory',
      'add_new_product': 'Add New Product',
      'product_details': 'Product Details',
      'stock_management': 'Stock Management',
      'customer_list': 'Customer List',
      'add_customer': 'Add Customer',
      'customer_profile': 'Customer Profile',
      'customer_ledger': 'Customer Ledger',
      'supplier_list': 'Supplier List',
      'add_supplier': 'Add Supplier',
      'supplier_profile': 'Supplier Profile',
      'supplier_ledger': 'Supplier Ledger',
      'cash_management': 'Cash Management',
      'cash_history': 'Cash Transaction History',
      'daily_cash_closing': 'Daily Cash Closing',
      'expense_management': 'Expense Management',
      'add_expense': 'Add Expense',
      'profit_and_loss': 'Profit & Loss',
      'sales_report': 'Sales Report',
      'stock_report': 'Stock Report',
      'purchase_report': 'Purchase Report',
      'invoice_preview': 'Invoice Preview',
      'payment_receipt': 'Payment Receipt',
      'backup_restore': 'Backup & Restore',
      'app_settings': 'App Settings',
      'shop_information': 'Shop Information',
      'app_lock_pin': 'App Lock & PIN',
      'currency': 'Currency',
      'language': 'Language',
      'invoice_settings': 'Invoice Settings',
      'dark_mode': 'Dark Mode',
      'notifications': 'Notifications',
      'about_app': 'About App',
      'search': 'Search',
      'total': 'Total',
      'subtotal': 'Subtotal',
      'discount': 'Discount',
      'grand_total': 'Grand Total',
      'paid': 'Paid',
      'credit': 'Credit',
      'partial': 'Partial',
      'unpaid': 'Unpaid',
      'cash': 'Cash',
      'save': 'Save',
      'cancel': 'Cancel',
      'confirm': 'Confirm',
      'delete': 'Delete',
      'edit': 'Edit',
      'print': 'Print',
      'share': 'Share',
      'export_pdf': 'Export PDF',
      'create_backup': 'Create Backup Now',
      'restore_backup': 'Restore from Backup',
      'no_data': 'No records found',
    },
    'ur': {
      'app_name': 'اسمارٹ شاپ مینیجر',
      'tagline': 'سیلز، اسٹاک اور کھاتہ',
      'offline_badge': 'مکمل آف لائن اکاؤنٹنگ',
      'welcome_back': 'خوش آمدید',
      'enter_pin': 'جاری رکھنے کے لیے پن درج کریں',
      'use_fingerprint': 'فنگر پرنٹ استعمال کریں',
      'secure_offline': 'محفوظ آف لائن رسائی',
      'wrong_pin': 'غلط پن۔ دوبارہ کوشش کریں۔',
      'home': 'ہوم',
      'sales': 'سیلز',
      'stock': 'اسٹاک',
      'accounts': 'کھاتہ',
      'reports': 'رپورٹس',
      'more': 'مزید',
      'good_morning': 'السلام علیکم',
      'todays_sales': 'آج کی سیلز',
      'net_profit': 'خالص منافع',
      'gross_profit': 'مجموعی منافع',
      'cash_in_hand': 'نقد کیش',
      'orders': 'آرڈرز',
      'low_stock_alert': 'کم اسٹاک الرٹ',
      'quick_actions': 'فوری اعمال',
      'new_sale': 'نئی سیل',
      'new_purchase': 'نئی خریداری',
      'add_product': 'نئی پروڈکٹ',
      'udhaar': 'ادھار',
      'weekly_sales': 'ہفتہ وار سیلز',
      'sales_overview': 'سیلز کا جائزہ',
      'sales_history': 'سیلز ہسٹری',
      'sale_details': 'سیل کی تفصیل',
      'save_sale': 'سیل محفوظ کریں',
      'save_purchase': 'خریداری محفوظ کریں',
      'product_inventory': 'پروڈکٹ انوینٹری',
      'add_new_product': 'نئی پروڈکٹ شامل کریں',
      'product_details': 'پروڈکٹ کی تفصیل',
      'stock_management': 'اسٹاک مینجمنٹ',
      'customer_list': 'کسٹمر لسٹ',
      'add_customer': 'نیا کسٹمر',
      'customer_profile': 'کسٹمر پروفائل',
      'customer_ledger': 'کسٹمر کھاتہ',
      'supplier_list': 'سپلائر لسٹ',
      'add_supplier': 'نیا سپلائر',
      'supplier_profile': 'سپلائر پروفائل',
      'supplier_ledger': 'سپلائر کھاتہ',
      'cash_management': 'کیش مینجمنٹ',
      'cash_history': 'کیش ہسٹری',
      'daily_cash_closing': 'روزانہ کیش کلوزنگ',
      'expense_management': 'اخراجات',
      'add_expense': 'نیا خرچ',
      'profit_and_loss': 'نفع و نقصان',
      'sales_report': 'سیلز رپورٹ',
      'stock_report': 'اسٹاک رپورٹ',
      'purchase_report': 'خریداری رپورٹ',
      'invoice_preview': 'انوائس پریویو',
      'payment_receipt': 'ادائیگی کی رسید',
      'backup_restore': 'بیک اپ اور بحالی',
      'app_settings': 'ایپ سیٹنگز',
      'shop_information': 'دکان کی معلومات',
      'app_lock_pin': 'ایپ لاک اور پن',
      'currency': 'کرنسی',
      'language': 'زبان',
      'invoice_settings': 'انوائس سیٹنگز',
      'dark_mode': 'ڈارک موڈ',
      'notifications': 'اطلاعات',
      'about_app': 'ایپ کے بارے میں',
      'search': 'تلاش کریں',
      'total': 'کل',
      'subtotal': 'ذیلی کل',
      'discount': 'رعایت',
      'grand_total': 'کل رقم',
      'paid': 'ادا شدہ',
      'credit': 'ادھار',
      'partial': 'جزوی',
      'unpaid': 'غیر ادا شدہ',
      'cash': 'نقد',
      'save': 'محفوظ کریں',
      'cancel': 'منسوخ کریں',
      'confirm': 'تصدیق کریں',
      'delete': 'ختم کریں',
      'edit': 'ترمیم',
      'print': 'پرنٹ',
      'share': 'شیئر',
      'export_pdf': 'پی ڈی ایف بنائیں',
      'create_backup': 'ابھی بیک اپ بنائیں',
      'restore_backup': 'بیک اپ بحال کریں',
      'no_data': 'کوئی ریکارڈ نہیں ملا',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'ur'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension LocalizationExtension on BuildContext {
  String tr(String key) => AppLocalizations.of(this).tr(key);
}
