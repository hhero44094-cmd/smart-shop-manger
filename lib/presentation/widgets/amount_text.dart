import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/formatters.dart';
import '../../providers/settings_provider.dart';

class AmountText extends StatelessWidget {
  const AmountText(
    this.amount, {
    super.key,
    this.style,
    this.showDecimals = false,
    this.showSign = false,
    this.compact = false,
    this.maxLines = 1,
  });

  final num amount;
  final TextStyle? style;
  final bool showDecimals;
  final bool showSign;
  final bool compact;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final symbol = context.select<SettingsProvider, String>(
      (s) => s.currencySymbol,
    );

    final String formatted = compact
        ? AppFormatters.formatCompactCurrency(amount, symbol: symbol)
        : AppFormatters.formatCurrency(
            amount,
            symbol: symbol,
            showDecimals: showDecimals,
            showSign: showSign,
          );

    return Text(
      formatted,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: style ?? Theme.of(context).textTheme.titleMedium,
    );
  }
}
