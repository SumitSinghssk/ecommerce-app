import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/store_config.dart';

/// Formats a base-currency amount from the API in the shopper's currency
/// (converted with the rate from the store config).
String formatMoney(BuildContext context, double amount) {
  final config = context.read<StoreConfig>();
  amount = amount * config.currencyRate;
  final whole = amount == amount.roundToDouble();
  return NumberFormat.currency(
    locale: config.currencyCode == 'INR' ? 'en_IN' : 'en',
    symbol: config.currencySymbol,
    decimalDigits: whole ? 0 : config.currencyDecimals,
  ).format(amount);
}

/// Formats an order amount in the currency the order was placed in.
String formatOrderMoney(double amount, {String? currency, double rate = 1}) {
  final code = (currency == null || currency.isEmpty) ? 'INR' : currency;
  return NumberFormat.simpleCurrency(name: code, locale: code == 'INR' ? 'en_IN' : 'en').format(amount * rate);
}

class PriceLine extends StatelessWidget {
  const PriceLine({
    super.key,
    required this.price,
    this.regular,
    this.discount,
    this.large = false,
    this.singleLine = false,
  });

  final String price;
  final String? regular;
  final int? discount;
  final bool large;

  /// Keep to one line (cards); extra parts shrink or hide instead of wrapping.
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;
    final priceText = Text(price, style: (large ? text.headlineSmall : text.titleSmall)?.copyWith(fontWeight: FontWeight.w700));
    final regularText = regular == null
        ? null
        : Text(
            regular!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (large ? text.titleMedium : text.bodySmall)?.copyWith(
              color: muted,
              decoration: TextDecoration.lineThrough,
              decorationColor: muted,
            ),
          );
    final discountText = discount == null || discount! <= 0
        ? null
        : Text(
            '$discount% off',
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: (large ? text.titleMedium : text.labelMedium)?.copyWith(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          );

    if (singleLine) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(flex: 0, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: priceText)),
          if (regularText != null) ...[const SizedBox(width: 6), Flexible(child: regularText)],
          // Discount is already shown as a badge on the card image.
        ],
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [priceText, ?regularText, ?discountText],
    );
  }
}

class RatingLine extends StatelessWidget {
  const RatingLine({super.key, required this.rating, this.count, this.size = 14});

  final double rating;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Rated ${rating.toStringAsFixed(1)} out of 5${count != null ? ' from $count reviews' : ''}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(
              rating >= i
                  ? Icons.star_rounded
                  : rating >= i - .5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded,
              size: size,
              color: const Color(0xFFF5A623),
            ),
          if (count != null) ...[
            const SizedBox(width: 4),
            Text('($count)', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ],
        ),
      ),
    );
  }
}
