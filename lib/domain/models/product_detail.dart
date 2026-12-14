import 'package:flutter/foundation.dart';

import 'extras.dart';
import 'product.dart';

@immutable
class VariantOption {
  const VariantOption({required this.id, required this.name, this.images = const []});

  final int id;
  final String name;
  final List<ProductImage> images;
}

@immutable
class Variant {
  const Variant({
    required this.id,
    required this.name,
    required this.type,
    required this.options,
  });

  final int id;
  final String name;

  /// From the backend, e.g. `color`, `size`, `text`.
  final String type;
  final List<VariantOption> options;

  bool get isColour =>
      type.toLowerCase().contains('colo') ||
      RegExp(r'colou?r|shade|finish', caseSensitive: false).hasMatch(name);
}

/// One purchasable combination of variant options (a SKU).
@immutable
class VariantCombination {
  const VariantCombination({
    required this.id,
    required this.optionIds,
    required this.price,
    required this.priceFormatted,
    required this.quantity,
    required this.isAvailable,
    this.regularPrice,
    this.regularPriceFormatted,
    this.sku,
  });

  final int id;
  final Set<int> optionIds;
  final double price;
  final String priceFormatted;
  final double? regularPrice;
  final String? regularPriceFormatted;
  final int quantity;
  final bool isAvailable;
  final String? sku;

  bool get inStock => isAvailable && quantity > 0;
}

@immutable
class ReviewStats {
  const ReviewStats({
    this.average = 0,
    this.total = 0,
    this.distribution = const {},
  });

  final double average;
  final int total;

  /// Star (1-5) to number of reviews.
  final Map<int, int> distribution;
}

@immutable
class Spec {
  const Spec(this.name, this.value);
  final String name;
  final String value;
}

@immutable
class Crumb {
  const Crumb(this.name, this.slug);
  final String name;
  final String? slug;
}

@immutable
class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.slug,
    required this.title,
    required this.descriptionHtml,
    required this.images,
    required this.price,
    required this.priceFormatted,
    required this.quantity,
    this.regularPrice,
    this.regularPriceFormatted,
    this.category,
    this.brand,
    this.variants = const [],
    this.combinations = const [],
    this.defaultSelection = const {},
    this.specs = const [],
    this.breadcrumb = const [],
    this.reviewStats = const ReviewStats(),
    this.related = const [],
    this.returnsLabel,
    this.soldThisWeek = 0,
    this.isBestseller = false,
    this.url,
    this.sizeChart,
    this.video,
    this.flash,
    this.boughtTogether = const [],
    this.bundles = const [],
    this.reviewConfig = const ReviewConfig(),
  });

  final int id;
  final String slug;
  final String title;
  final String descriptionHtml;
  final List<ProductImage> images;
  final double price;
  final String priceFormatted;
  final double? regularPrice;
  final String? regularPriceFormatted;
  final int quantity;
  final String? category;
  final String? brand;
  final List<Variant> variants;
  final List<VariantCombination> combinations;

  /// Variant id to selected option id.
  final Map<int, int> defaultSelection;
  final List<Spec> specs;
  final List<Crumb> breadcrumb;
  final ReviewStats reviewStats;
  final List<ProductSummary> related;
  final String? returnsLabel;
  final int soldThisWeek;
  final bool isBestseller;
  final String? url;
  final SizeChart? sizeChart;
  final ProductVideo? video;
  final FlashOffer? flash;
  final List<TogetherItem> boughtTogether;
  final List<Bundle> bundles;
  final ReviewConfig reviewConfig;

  bool get hasVariants => variants.isNotEmpty;

  VariantCombination? combinationFor(Map<int, int> selection) {
    if (selection.length != variants.length) return null;
    final ids = selection.values.toSet();
    for (final combo in combinations) {
      if (setEquals(combo.optionIds, ids)) return combo;
    }
    return null;
  }
}
