import 'package:flutter/foundation.dart';

@immutable
class ProductImage {
  const ProductImage({required this.url, this.alt = '', this.width, this.height});

  final String url;
  final String alt;
  final int? width;
  final int? height;

  double get aspectRatio =>
      (width != null && height != null && height! > 0) ? width! / height! : 1;
}

/// A product as shown on listing cards (the website's `ProductCard`).
@immutable
class ProductSummary {
  const ProductSummary({
    required this.id,
    required this.slug,
    required this.title,
    required this.price,
    required this.priceFormatted,
    this.brand,
    this.category,
    this.image,
    this.hoverImage,
    this.regularPrice,
    this.regularPriceFormatted,
    this.discountPercentage,
    this.outOfStock = false,
    this.lowStock = false,
    this.hasVariants = false,
    this.variantCombinationId,
    this.rating = 0,
    this.reviewsCount = 0,
    this.isNew = false,
    this.isBestseller = false,
    this.isFlash = false,
  });

  final int id;
  final String slug;
  final String title;
  final String? brand;
  final String? category;
  final ProductImage? image;
  final ProductImage? hoverImage;
  final double price;
  final String priceFormatted;
  final double? regularPrice;
  final String? regularPriceFormatted;
  final int? discountPercentage;
  final bool outOfStock;
  final bool lowStock;
  final bool hasVariants;
  final int? variantCombinationId;
  final double rating;
  final int reviewsCount;
  final bool isNew;
  final bool isBestseller;
  final bool isFlash;

  bool get onSale => discountPercentage != null && discountPercentage! > 0;

  @override
  bool operator ==(Object other) => other is ProductSummary && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
