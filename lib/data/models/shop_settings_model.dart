class ShopSettingsModel {
  final int id;
  final String shopName;
  final String ownerName;
  final String phone;
  final String address;
  final String gstNumber;
  final String? logoPath;
  final String currencyCode;
  final String currencySymbol;
  final String languageCode;
  final String dateFormat;
  final String themeMode;
  final String invoicePrefix;
  final int nextInvoiceNumber;
  final String purchasePrefix;
  final int nextPurchaseNumber;
  final String receiptPrefix;
  final int nextReceiptNumber;
  final String saleReturnPrefix;
  final int nextSaleReturnNumber;
  final String purchaseReturnPrefix;
  final int nextPurchaseReturnNumber;
  final String invoiceFooter;
  final bool showLogoOnInvoice;
  final bool showGstOnInvoice;
  final bool appLockEnabled;
  final bool notificationsEnabled;
  final bool autoBackupEnabled;
  final String updatedAt;

  const ShopSettingsModel({
    this.id = 1,
    required this.shopName,
    this.ownerName = '',
    this.phone = '',
    this.address = '',
    this.gstNumber = '',
    this.logoPath,
    this.currencyCode = 'PKR',
    this.currencySymbol = 'Rs',
    this.languageCode = 'en',
    this.dateFormat = 'dd MMM yyyy',
    this.themeMode = 'light',
    this.invoicePrefix = 'INV-',
    this.nextInvoiceNumber = 1001,
    this.purchasePrefix = 'PUR-',
    this.nextPurchaseNumber = 1001,
    this.receiptPrefix = 'REC-',
    this.nextReceiptNumber = 101,
    this.saleReturnPrefix = 'SR-',
    this.nextSaleReturnNumber = 101,
    this.purchaseReturnPrefix = 'PR-',
    this.nextPurchaseReturnNumber = 101,
    this.invoiceFooter = 'Thank you for your purchase!',
    this.showLogoOnInvoice = true,
    this.showGstOnInvoice = true,
    this.appLockEnabled = true,
    this.notificationsEnabled = true,
    this.autoBackupEnabled = false,
    required this.updatedAt,
  });

  factory ShopSettingsModel.fromMap(Map<String, dynamic> map) {
    return ShopSettingsModel(
      id: (map['id'] as int?) ?? 1,
      shopName: (map['shop_name'] as String?) ?? '',
      ownerName: (map['owner_name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      gstNumber: (map['gst_number'] as String?) ?? '',
      logoPath: map['logo_path'] as String?,
      currencyCode: (map['currency_code'] as String?) ?? 'PKR',
      currencySymbol: (map['currency_symbol'] as String?) ?? 'Rs',
      languageCode: (map['language_code'] as String?) ?? 'en',
      dateFormat: (map['date_format'] as String?) ?? 'dd MMM yyyy',
      themeMode: (map['theme_mode'] as String?) ?? 'light',
      invoicePrefix: (map['invoice_prefix'] as String?) ?? 'INV-',
      nextInvoiceNumber: (map['next_invoice_number'] as int?) ?? 1001,
      purchasePrefix: (map['purchase_prefix'] as String?) ?? 'PUR-',
      nextPurchaseNumber: (map['next_purchase_number'] as int?) ?? 1001,
      receiptPrefix: (map['receipt_prefix'] as String?) ?? 'REC-',
      nextReceiptNumber: (map['next_receipt_number'] as int?) ?? 101,
      saleReturnPrefix: (map['sale_return_prefix'] as String?) ?? 'SR-',
      nextSaleReturnNumber: (map['next_sale_return_number'] as int?) ?? 101,
      purchaseReturnPrefix: (map['purchase_return_prefix'] as String?) ?? 'PR-',
      nextPurchaseReturnNumber:
          (map['next_purchase_return_number'] as int?) ?? 101,
      invoiceFooter:
          (map['invoice_footer'] as String?) ?? 'Thank you for your purchase!',
      showLogoOnInvoice: ((map['show_logo_on_invoice'] as int?) ?? 1) == 1,
      showGstOnInvoice: ((map['show_gst_on_invoice'] as int?) ?? 1) == 1,
      appLockEnabled: ((map['app_lock_enabled'] as int?) ?? 1) == 1,
      notificationsEnabled: ((map['notifications_enabled'] as int?) ?? 1) == 1,
      autoBackupEnabled: ((map['auto_backup_enabled'] as int?) ?? 0) == 1,
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shop_name': shopName,
      'owner_name': ownerName,
      'phone': phone,
      'address': address,
      'gst_number': gstNumber,
      'logo_path': logoPath,
      'currency_code': currencyCode,
      'currency_symbol': currencySymbol,
      'language_code': languageCode,
      'date_format': dateFormat,
      'theme_mode': themeMode,
      'invoice_prefix': invoicePrefix,
      'next_invoice_number': nextInvoiceNumber,
      'purchase_prefix': purchasePrefix,
      'next_purchase_number': nextPurchaseNumber,
      'receipt_prefix': receiptPrefix,
      'next_receipt_number': nextReceiptNumber,
      'sale_return_prefix': saleReturnPrefix,
      'next_sale_return_number': nextSaleReturnNumber,
      'purchase_return_prefix': purchaseReturnPrefix,
      'next_purchase_return_number': nextPurchaseReturnNumber,
      'invoice_footer': invoiceFooter,
      'show_logo_on_invoice': showLogoOnInvoice ? 1 : 0,
      'show_gst_on_invoice': showGstOnInvoice ? 1 : 0,
      'app_lock_enabled': appLockEnabled ? 1 : 0,
      'notifications_enabled': notificationsEnabled ? 1 : 0,
      'auto_backup_enabled': autoBackupEnabled ? 1 : 0,
      'updated_at': updatedAt,
    };
  }

  ShopSettingsModel copyWith({
    int? id,
    String? shopName,
    String? ownerName,
    String? phone,
    String? address,
    String? gstNumber,
    String? logoPath,
    String? currencyCode,
    String? currencySymbol,
    String? languageCode,
    String? dateFormat,
    String? themeMode,
    String? invoicePrefix,
    int? nextInvoiceNumber,
    String? purchasePrefix,
    int? nextPurchaseNumber,
    String? receiptPrefix,
    int? nextReceiptNumber,
    String? saleReturnPrefix,
    int? nextSaleReturnNumber,
    String? purchaseReturnPrefix,
    int? nextPurchaseReturnNumber,
    String? invoiceFooter,
    bool? showLogoOnInvoice,
    bool? showGstOnInvoice,
    bool? appLockEnabled,
    bool? notificationsEnabled,
    bool? autoBackupEnabled,
    String? updatedAt,
  }) {
    return ShopSettingsModel(
      id: id ?? this.id,
      shopName: shopName ?? this.shopName,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      gstNumber: gstNumber ?? this.gstNumber,
      logoPath: logoPath ?? this.logoPath,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      languageCode: languageCode ?? this.languageCode,
      dateFormat: dateFormat ?? this.dateFormat,
      themeMode: themeMode ?? this.themeMode,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      nextInvoiceNumber: nextInvoiceNumber ?? this.nextInvoiceNumber,
      purchasePrefix: purchasePrefix ?? this.purchasePrefix,
      nextPurchaseNumber: nextPurchaseNumber ?? this.nextPurchaseNumber,
      receiptPrefix: receiptPrefix ?? this.receiptPrefix,
      nextReceiptNumber: nextReceiptNumber ?? this.nextReceiptNumber,
      saleReturnPrefix: saleReturnPrefix ?? this.saleReturnPrefix,
      nextSaleReturnNumber: nextSaleReturnNumber ?? this.nextSaleReturnNumber,
      purchaseReturnPrefix: purchaseReturnPrefix ?? this.purchaseReturnPrefix,
      nextPurchaseReturnNumber:
          nextPurchaseReturnNumber ?? this.nextPurchaseReturnNumber,
      invoiceFooter: invoiceFooter ?? this.invoiceFooter,
      showLogoOnInvoice: showLogoOnInvoice ?? this.showLogoOnInvoice,
      showGstOnInvoice: showGstOnInvoice ?? this.showGstOnInvoice,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
