import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _pkrStandard = NumberFormat('#,##0', 'en_US');
  static final NumberFormat _pkrDecimal = NumberFormat('#,##0.##', 'en_US');

  static String formatCurrency(
    num amount, {
    String symbol = 'Rs',
    bool showDecimals = false,
    bool showSign = false,
  }) {
    final bool isNegative = amount < 0;
    final num absValue = amount.abs();
    final String formattedNumber = showDecimals
        ? _pkrDecimal.format(absValue)
        : _pkrStandard.format(absValue.round());
    if (isNegative) return '- $symbol $formattedNumber';
    if (showSign && amount > 0) return '+ $symbol $formattedNumber';
    return '$symbol $formattedNumber';
  }

  static String formatCompactCurrency(num amount, {String symbol = 'Rs'}) {
    final bool isNegative = amount < 0;
    final double absValue = amount.abs().toDouble();
    String compact;
    if (absValue >= 10000000) {
      compact = '${(absValue / 10000000).toStringAsFixed(2)}Cr';
    } else if (absValue >= 100000) {
      compact = '${(absValue / 100000).toStringAsFixed(2)}L';
    } else if (absValue >= 1000) {
      compact = '${(absValue / 1000).toStringAsFixed(1)}k';
    } else {
      compact = absValue.toStringAsFixed(0);
    }
    return isNegative ? '- $symbol $compact' : '$symbol $compact';
  }

  static String formatNumber(num value, {bool decimals = false}) {
    if (decimals) return _pkrDecimal.format(value);
    return _pkrStandard.format(value);
  }

  static String formatPercent(num value, {int decimals = 1}) {
    return '${value.toStringAsFixed(decimals)}%';
  }

  static String formatDate(
    dynamic dateInput, {
    String pattern = 'dd MMM yyyy',
  }) {
    final DateTime? dt = _parseDate(dateInput);
    if (dt == null) return '';
    return DateFormat(pattern).format(dt);
  }

  static String formatTime(dynamic dateInput) {
    final DateTime? dt = _parseDate(dateInput);
    if (dt == null) return '';
    return DateFormat('hh:mm a').format(dt);
  }

  static String formatDateTime(
    dynamic dateInput, {
    String datePattern = 'dd MMM yyyy',
  }) {
    final DateTime? dt = _parseDate(dateInput);
    if (dt == null) return '';
    return DateFormat('$datePattern, hh:mm a').format(dt);
  }

  static String formatRelativeDateTime(
    dynamic dateInput, {
    String datePattern = 'dd MMM yyyy',
  }) {
    final DateTime? dt = _parseDate(dateInput);
    if (dt == null) return '';
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    final DateTime target = DateTime(dt.year, dt.month, dt.day);
    final String timeStr = DateFormat('h:mm a').format(dt);
    if (target == today) return 'Today, $timeStr';
    if (target == yesterday) return 'Yesterday, $timeStr';
    return '${DateFormat(datePattern).format(dt)}, $timeStr';
  }

  static String formatDayName(dynamic dateInput) {
    final DateTime? dt = _parseDate(dateInput);
    if (dt == null) return '';
    return DateFormat('EEEE').format(dt);
  }

  static String toIsoDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  static String toIsoDateTime(DateTime dt) => dt.toIso8601String();

  static DateTime? _parseDate(dynamic input) {
    if (input == null) return null;
    if (input is DateTime) return input;
    if (input is String && input.trim().isNotEmpty) {
      return DateTime.tryParse(input.trim());
    }
    return null;
  }

  static String getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
