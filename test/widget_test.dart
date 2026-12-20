import 'package:flutter_test/flutter_test.dart';
import 'package:smart_shop_manager/core/utils/formatters.dart';
import 'package:smart_shop_manager/core/utils/security_utils.dart';

void main() {
  test('currency formatting', () {
    expect(AppFormatters.formatCurrency(12500), 'Rs 12,500');
    expect(AppFormatters.formatCurrency(-500), '- Rs 500');
  });

  test('pin hashing and format', () {
    expect(SecurityUtils.isValidPinFormat('1234'), isTrue);
    expect(SecurityUtils.isValidPinFormat('12'), isFalse);
    expect(SecurityUtils.hashPin('1234'), SecurityUtils.hashPin('1234'));
    expect(SecurityUtils.hashPin('1234') == SecurityUtils.hashPin('4321'),
        isFalse);
  });
}
