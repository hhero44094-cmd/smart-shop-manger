import 'package:flutter_test/flutter_test.dart';
import 'package:smart_shop_manager/core/utils/whatsapp_reminder.dart';
import 'package:smart_shop_manager/data/models/sale_model.dart';
import 'package:smart_shop_manager/data/models/shop_settings_model.dart';
import 'package:smart_shop_manager/data/services/thermal_printer_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('WhatsApp phone normalize', () {
    test('local 03xx number', () {
      expect(WhatsAppReminder.normalizePhone('0300-1234567'), '923001234567');
    });
    test('already international', () {
      expect(
        WhatsAppReminder.normalizePhone('+92 300 1234567'),
        '923001234567',
      );
    });
    test('bare 3xx number', () {
      expect(WhatsAppReminder.normalizePhone('3001234567'), '923001234567');
    });
    test('bad number rejected', () {
      expect(WhatsAppReminder.normalizePhone('12345'), isNull);
      expect(WhatsAppReminder.normalizePhone(''), isNull);
      expect(WhatsAppReminder.normalizePhone(null), isNull);
    });
    test('reminder message has amount and shop', () {
      final msg = WhatsAppReminder.reminderMessage(
        customerName: 'Bilal',
        shopName: 'FJ Store',
        dueAmount: 5400,
        currencySymbol: 'Rs',
      );
      expect(msg, contains('Bilal'));
      expect(msg, contains('FJ Store'));
      expect(msg, contains('Rs 5400'));
    });
  });

  group('Thermal receipt bytes', () {
    test('builds ESC/POS receipt with items and totals', () async {
      final sale = Sale(
        id: 1,
        invoiceNumber: 'INV-1001',
        customerName: 'Bilal',
        subtotal: 1000,
        totalAmount: 950,
        paidAmount: 500,
        dueAmount: 450,
        paymentType: 'Cash',
        paymentStatus: 'Partial',
        saleDate: '2026-12-28',
        createdAt: '2026-12-28',
        updatedAt: '2026-12-28',
        items: [
          SaleItem(
            productId: 1,
            productName: 'Cheeni 1kg',
            quantity: 2,
            unitPrice: 500,
            totalPrice: 1000,
          ),
        ],
      );
      const settings = ShopSettingsModel(shopName: 'FJ Store', updatedAt: '2026-12-28');
      final bytes = await ThermalPrinterService.buildReceiptBytes(
        sale: sale,
        settings: settings,
      );
      final text = String.fromCharCodes(bytes);
      expect(text, contains('FJ Store'));
      expect(text, contains('INV-1001'));
      expect(text, contains('Cheeni 1kg'));
      expect(text, contains('TOTAL'));
      expect(bytes.length, greaterThan(200));
    });
  });
}
