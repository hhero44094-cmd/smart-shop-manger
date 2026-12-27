import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/formatters.dart';
import '../models/customer_model.dart';
import '../models/sale_model.dart';
import '../models/shop_settings_model.dart';

/// Bluetooth thermal (ESC/POS) receipt printer, 58mm or 80mm.
///
/// The chosen printer is remembered per phone (SharedPreferences),
/// never synced: each shop phone pairs with its own counter printer.
/// PDF invoice stays as it is; this is the paper parchi.
class ThermalPrinterService {
  ThermalPrinterService._();
  static final ThermalPrinterService instance = ThermalPrinterService._();

  static const _macKey = 'thermal_printer_mac';
  static const _nameKey = 'thermal_printer_name';
  static const _paperKey = 'thermal_printer_paper_mm';

  Future<({String? mac, String? name, int paperMm})> savedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      mac: prefs.getString(_macKey),
      name: prefs.getString(_nameKey),
      paperMm: prefs.getInt(_paperKey) ?? 58,
    );
  }

  Future<void> savePaperMm(int paperMm) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_paperKey, paperMm);
  }

  /// Asks for Bluetooth permission (Android 12+). Throws
  /// [ThermalPrinterException] with a plain message when blocked.
  Future<void> ensurePermission() async {
    final connect = await Permission.bluetoothConnect.request();
    await Permission.bluetoothScan.request();
    if (!connect.isGranted && !connect.isLimited) {
      // Older Android grants Bluetooth at install time; only block
      // when the system says it is really denied.
      final granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) {
        throw const ThermalPrinterException(
          'Bluetooth permission allow karen, phir printer connect hoga.',
        );
      }
    }
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw const ThermalPrinterException(
        'Phone ka Bluetooth ON karen, phir dobara try karen.',
      );
    }
  }

  /// Printers already paired in the phone's Bluetooth settings.
  Future<List<BluetoothInfo>> pairedPrinters() async {
    await ensurePermission();
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<void> connectAndSave(BluetoothInfo printer) async {
    await ensurePermission();
    final ok = await PrintBluetoothThermal.connect(
      macPrinterAddress: printer.macAdress,
    );
    if (!ok) {
      throw const ThermalPrinterException(
        'Printer connect nahi hua. Printer ON hai aur phone ke '
        'qareeb hai? Phir dobara try karen.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_macKey, printer.macAdress);
    await prefs.setString(_nameKey, printer.name);
  }

  Future<void> _ensureConnected() async {
    await ensurePermission();
    if (await PrintBluetoothThermal.connectionStatus) return;
    final saved = await savedPrinter();
    if (saved.mac == null) {
      throw const ThermalPrinterException(
        'Pehle Settings > Thermal Printer mein apna printer '
        'select karen.',
      );
    }
    final ok = await PrintBluetoothThermal.connect(
      macPrinterAddress: saved.mac!,
    );
    if (!ok) {
      throw const ThermalPrinterException(
        'Printer connect nahi hua. Printer ON hai aur phone ke '
        'qareeb hai? Phir dobara try karen.',
      );
    }
  }

  Future<void> printSaleReceipt({
    required Sale sale,
    required ShopSettingsModel settings,
    CustomerModel? customer,
  }) async {
    await _ensureConnected();
    final saved = await savedPrinter();
    final bytes = await buildReceiptBytes(
      sale: sale,
      settings: settings,
      customer: customer,
      paperMm: saved.paperMm,
    );
    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    if (!ok) {
      throw const ThermalPrinterException(
        'Parchi print nahi hui. Printer check karke dobara try karen.',
      );
    }
  }

  Future<void> printTest(String shopName) async {
    await _ensureConnected();
    final saved = await savedPrinter();
    final profile = await CapabilityProfile.load();
    final gen = Generator(
      saved.paperMm == 80 ? PaperSize.mm80 : PaperSize.mm58,
      profile,
    );
    final bytes = <int>[
      ...gen.text(
        _clean(shopName),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
      ...gen.text(
        'Thermal printer test',
        styles: const PosStyles(align: PosAlign.center),
      ),
      ...gen.text(
        'Parchi sahi nikal rahi hai.',
        styles: const PosStyles(align: PosAlign.center),
      ),
      ...gen.feed(2),
      ...gen.cut(),
    ];
    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    if (!ok) {
      throw const ThermalPrinterException(
        'Test parchi print nahi hui. Printer check karen.',
      );
    }
  }

  /// ESC/POS bytes for one sale receipt. Kept separate so it can be
  /// unit-tested without a printer.
  static Future<List<int>> buildReceiptBytes({
    required Sale sale,
    required ShopSettingsModel settings,
    CustomerModel? customer,
    int paperMm = 58,
  }) async {
    final profile = await CapabilityProfile.load();
    final gen = Generator(
      paperMm == 80 ? PaperSize.mm80 : PaperSize.mm58,
      profile,
    );
    final symbol = _clean(settings.currencySymbol);
    String money(double v) => AppFormatters.formatCurrency(v, symbol: symbol);

    final bytes = <int>[];
    bytes.addAll(
      gen.text(
        _clean(settings.shopName),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );
    if (settings.address.isNotEmpty) {
      bytes.addAll(
        gen.text(
          _clean(settings.address),
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    if (settings.phone.isNotEmpty) {
      bytes.addAll(
        gen.text(
          _clean(settings.phone),
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    bytes.addAll(gen.hr());
    bytes.addAll(gen.text('Invoice: ${_clean(sale.invoiceNumber)}'));
    bytes.addAll(
      gen.text(
        'Date: ${AppFormatters.formatDate(sale.saleDate, pattern: settings.dateFormat)}',
      ),
    );
    final customerName = customer?.name ?? sale.customerName;
    if (customerName.isNotEmpty) {
      bytes.addAll(gen.text('Customer: ${_clean(customerName)}'));
    }
    bytes.addAll(gen.hr());
    for (final item in sale.items) {
      bytes.addAll(
        gen.row([
          PosColumn(text: _clean(item.productName), width: 6),
          PosColumn(
            text: '${_qty(item.quantity)} x ${money(item.unitPrice)}',
            width: 3,
            styles: const PosStyles(align: PosAlign.right),
          ),
          PosColumn(
            text: money(item.totalPrice),
            width: 3,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }
    bytes.addAll(gen.hr());
    void totalRow(String label, double value, {bool bold = false}) {
      bytes.addAll(
        gen.row([
          PosColumn(
            text: label,
            width: 7,
            styles: PosStyles(bold: bold),
          ),
          PosColumn(
            text: money(value),
            width: 5,
            styles: PosStyles(align: PosAlign.right, bold: bold),
          ),
        ]),
      );
    }

    totalRow('Subtotal', sale.subtotal);
    final discount = sale.itemDiscountTotal + sale.invoiceDiscount;
    if (discount > 0) totalRow('Discount', -discount);
    totalRow('TOTAL', sale.totalAmount, bold: true);
    totalRow('Paid', sale.paidAmount);
    if (sale.dueAmount > 0) totalRow('Baki (Due)', sale.dueAmount, bold: true);
    bytes.addAll(gen.text('Payment: ${_clean(sale.paymentType)}'));
    bytes.addAll(gen.hr());
    bytes.addAll(
      gen.text(
        _clean(settings.invoiceFooter),
        styles: const PosStyles(align: PosAlign.center),
      ),
    );
    bytes.addAll(gen.feed(2));
    bytes.addAll(gen.cut());
    return bytes;
  }

  static String _qty(double q) =>
      q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(2);

  /// Thermal printers print latin text only; Urdu/other scripts would
  /// come out as garbage, so they are replaced with '?'.
  static String _clean(String text) =>
      text.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
}

class ThermalPrinterException implements Exception {
  const ThermalPrinterException(this.message);
  final String message;
  @override
  String toString() => message;
}
