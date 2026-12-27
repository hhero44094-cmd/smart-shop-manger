import 'package:url_launcher/url_launcher.dart';

/// Free WhatsApp udhaar reminder: opens WhatsApp with the message
/// already written; the shopkeeper only presses Send. No API, no cost.
class WhatsAppReminder {
  WhatsAppReminder._();

  /// Normalizes a Pakistani mobile number to international digits
  /// (92 + 10 digits) for wa.me links. Returns null when the number
  /// does not look usable.
  static String? normalizePhone(String? raw) {
    if (raw == null) return null;
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0092')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = '92${digits.substring(1)}';
    if (digits.length == 10 && digits.startsWith('3')) {
      digits = '92$digits';
    }
    if (digits.length != 12 || !digits.startsWith('92')) return null;
    return digits;
  }

  static String reminderMessage({
    required String customerName,
    required String shopName,
    required double dueAmount,
    required String currencySymbol,
  }) {
    final amount = dueAmount.toStringAsFixed(
      dueAmount == dueAmount.roundToDouble() ? 0 : 2,
    );
    if (dueAmount > 0) {
      return 'Assalam o Alaikum $customerName, $shopName par aap ke '
          'khate mein $currencySymbol $amount baki hain. Meharbani '
          'karke adaigi kar dein. Shukriya.';
    }
    return 'Assalam o Alaikum $customerName, $shopName par aap ka '
        'hisab clear hai, kuch baki nahi. Shukriya.';
  }

  /// Opens WhatsApp. Returns an error message to show, or null on
  /// success.
  static Future<String?> openReminder({
    required String? phone,
    required String customerName,
    required String shopName,
    required double dueAmount,
    required String currencySymbol,
  }) async {
    final number = normalizePhone(phone);
    if (number == null) {
      return 'Customer ka sahi mobile number add karen pehle, '
          'phir WhatsApp reminder bhejen.';
    }
    final message = reminderMessage(
      customerName: customerName,
      shopName: shopName,
      dueAmount: dueAmount,
      currencySymbol: currencySymbol,
    );
    final uri = Uri.parse(
      'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      return ok ? null : 'WhatsApp nahi khula. Phone mein WhatsApp hai?';
    } catch (_) {
      return 'WhatsApp nahi khula. Phone mein WhatsApp hai?';
    }
  }
}
