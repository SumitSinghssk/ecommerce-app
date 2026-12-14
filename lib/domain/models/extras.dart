import 'package:flutter/foundation.dart';

import 'product.dart';

@immutable
class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.comment,
    required this.author,
    this.verified = false,
    this.date,
    this.images = const [],
  });

  final int id;
  final int rating;
  final String comment;
  final String author;
  final bool verified;
  final String? date;
  final List<String> images;
}

@immutable
class ReviewPage {
  const ReviewPage({required this.reviews, required this.currentPage, required this.lastPage, required this.total});
  final List<Review> reviews;
  final int currentPage;
  final int lastPage;
  final int total;
  bool get hasMore => currentPage < lastPage;
}

@immutable
class ReviewConfig {
  const ReviewConfig({this.enabled = true, this.canReview = false, this.requirePurchase = true, this.loggedIn = false});
  final bool enabled;
  final bool canReview;
  final bool requirePurchase;
  final bool loggedIn;
}

/// Result of the website's PIN code delivery check.
@immutable
class DeliveryEstimate {
  const DeliveryEstimate({required this.serviceable, this.message, this.place, this.delivery, this.cod = false, this.shipping, this.freeAbove});
  final bool serviceable;
  final String? message;
  final String? place;
  final String? delivery;
  final bool cod;
  final String? shipping;
  final String? freeAbove;
}

@immutable
class SizeChart {
  const SizeChart({required this.name, required this.columns, required this.rows, this.unit, this.tips = const [], this.image});
  final String name;
  final String? unit;
  final List<String> columns;
  final List<List<String>> rows;
  final List<String> tips;
  final String? image;
}

@immutable
class ProductVideo {
  const ProductVideo({required this.url, required this.embedded});
  final String url;

  /// YouTube / Vimeo embed (opened in the browser) vs an uploaded file.
  final bool embedded;
}

/// A live flash sale price on a product.
@immutable
class FlashOffer {
  const FlashOffer({required this.name, this.banner, this.endsIn, this.left});
  final String name;
  final String? banner;
  final Duration? endsIn;
  final int? left;
}

@immutable
class TogetherItem {
  const TogetherItem({
    required this.productId,
    required this.title,
    required this.slug,
    required this.price,
    required this.priceFormatted,
    this.variantId,
    this.label,
    this.image,
    this.available = true,
  });

  final int productId;
  final int? variantId;
  final String title;
  final String slug;
  final double price;
  final String priceFormatted;
  final String? label;
  final String? image;
  final bool available;
}

@immutable
class BundleItem {
  const BundleItem({
    required this.productId,
    required this.title,
    required this.slug,
    required this.quantity,
    required this.price,
    this.variantId,
    this.variant,
    this.image,
    this.available = true,
    this.needsChoice = false,
  });

  final int productId;
  final int? variantId;
  final String title;
  final String slug;
  final String? variant;
  final String? image;
  final int quantity;
  final double price;
  final bool available;

  /// The bundle doesn't fix a variant (e.g. size): the shopper picks it.
  final bool needsChoice;
}

@immutable
class Bundle {
  const Bundle({
    required this.id,
    required this.title,
    required this.items,
    required this.price,
    required this.discount,
    this.inStock = true,
    this.needsChoice = false,
  });

  final int id;
  final String title;
  final List<BundleItem> items;

  /// Bundle price after the discount, and the discount amount.
  final double price;
  final double discount;
  final bool inStock;
  final bool needsChoice;
}

@immutable
class FlashSalePage {
  const FlashSalePage({required this.live, this.name, this.banner, this.endsIn, this.products = const [], this.currentPage = 1, this.lastPage = 1});
  final bool live;
  final String? name;
  final String? banner;
  final Duration? endsIn;
  final List<ProductSummary> products;
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}

@immutable
class CompareRow {
  const CompareRow({required this.label, required this.values, this.differs = false});
  final String label;
  final List<String> values;
  final bool differs;
}

@immutable
class CompareTable {
  const CompareTable({required this.products, required this.rows, this.max = 4});
  final List<ProductSummary> products;
  final List<CompareRow> rows;
  final int max;
}

@immutable
class CurrencyOption {
  const CurrencyOption({required this.code, required this.name, required this.symbol});
  final String code;
  final String name;
  final String symbol;
}
