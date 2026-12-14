import 'package:flutter/foundation.dart';

/// Store identity, facts and theme, all managed from the website admin.
@immutable
class StoreConfig {
  const StoreConfig({
    required this.siteName,
    required this.siteUrl,
    required this.currencySymbol,
    required this.currencyCode,
    required this.currencyDecimals,
    this.currencyRate = 1,
    this.currencySwitchable = false,
    required this.facts,
    required this.theme,
    this.logoUrl,
    this.phones = const [],
    this.emails = const [],
  });

  final String siteName;
  final String siteUrl;
  final String? logoUrl;
  final String currencySymbol;
  final String currencyCode;
  final int currencyDecimals;

  /// Multiply base-currency amounts from the API by this to display them.
  final double currencyRate;
  final bool currencySwitchable;
  final StoreFacts facts;
  final BrandTheme theme;
  final List<String> phones;
  final List<String> emails;

  /// Used before the backend answers, and if it can't be reached.
  /// Matches the website's default "Original Monochrome" theme.
  static const fallback = StoreConfig(
    siteName: 'Store',
    siteUrl: '',
    currencySymbol: '₹',
    currencyCode: 'INR',
    currencyDecimals: 2,
    facts: StoreFacts(),
    theme: BrandTheme.fallback,
  );
}

@immutable
class StoreFacts {
  const StoreFacts({
    this.freeShippingFrom,
    this.deliveryDays,
    this.returnsEnabled = false,
    this.returnDays = 0,
    this.cod = false,
  });

  final double? freeShippingFrom;
  final String? deliveryDays;
  final bool returnsEnabled;
  final int returnDays;
  final bool cod;
}

/// Colours are keyed by the website's Material 3 slot names
/// (primary, on-primary, surface, on-surface, outline, error, ...).
@immutable
class BrandTheme {
  const BrandTheme({
    required this.colors,
    this.headingFont,
    this.bodyFont,
    this.headingWeight = 600,
  });

  final Map<String, String> colors;
  final String? headingFont;
  final String? bodyFont;
  final int headingWeight;

  static const fallback = BrandTheme(
    colors: {
      'primary': '#000000',
      'on-primary': '#ffffff',
      'primary-container': '#1b1b1d',
      'on-primary-container': '#858386',
      'secondary': '#545f73',
      'on-secondary': '#ffffff',
      'secondary-container': '#d5e0f8',
      'on-secondary-container': '#586377',
      'tertiary': '#000000',
      'on-tertiary': '#ffffff',
      'tertiary-fixed': '#d1e9d1',
      'on-tertiary-fixed': '#0c2011',
      'background': '#faf9f6',
      'surface': '#faf9f6',
      'surface-container-lowest': '#ffffff',
      'surface-container-low': '#f4f3f1',
      'surface-container': '#efeeeb',
      'surface-container-high': '#e9e8e5',
      'surface-container-highest': '#e3e2e0',
      'on-surface': '#1a1c1a',
      'on-surface-variant': '#47464a',
      'outline': '#77767b',
      'outline-variant': '#c8c6ca',
      'inverse-surface': '#2f312f',
      'inverse-on-surface': '#f2f1ee',
      'error': '#ba1a1a',
      'on-error': '#ffffff',
    },
    headingFont: 'Inter',
    bodyFont: 'Inter',
  );
}
