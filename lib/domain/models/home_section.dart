import 'package:flutter/foundation.dart';

import 'product.dart';

/// One admin-configured block of the home page. The order and content come
/// from the website's Home Sections settings, so the app updates without a
/// new release when the admin rearranges the home page.
@immutable
sealed class HomeSection {
  const HomeSection({required this.id, this.title, this.subtitle});

  final String id;
  final String? title;
  final String? subtitle;
}

@immutable
class BannerSlide {
  const BannerSlide({
    required this.id,
    required this.desktopImage,
    required this.mobileImage,
    this.title,
    this.subtitle,
    this.buttonText,
    this.link,
    this.alt,
  });

  final int id;
  final String desktopImage;
  final String mobileImage;
  final String? title;
  final String? subtitle;
  final String? buttonText;
  final String? link;
  final String? alt;
}

class HeroSection extends HomeSection {
  const HeroSection({
    required super.id,
    required this.slides,
    this.autoplay = true,
    this.delay = const Duration(milliseconds: 5500),
  });

  final List<BannerSlide> slides;
  final bool autoplay;
  final Duration delay;
}

@immutable
class CategoryTile {
  const CategoryTile({
    required this.name,
    required this.slug,
    this.image,
    this.count = 0,
  });

  final String name;
  final String slug;
  final String? image;
  final int count;
}

class CategoriesSection extends HomeSection {
  const CategoriesSection({
    required super.id,
    super.title,
    super.subtitle,
    required this.categories,
  });

  final List<CategoryTile> categories;
}

@immutable
class CollectionTab {
  const CollectionTab(this.key, this.label);
  final String key;
  final String label;
}

class ProductCollectionSection extends HomeSection {
  const ProductCollectionSection({
    required super.id,
    super.title,
    super.subtitle,
    required this.products,
    this.viewAllLink,
    this.tabs = const [],
    this.panels = const {},
  });

  final List<ProductSummary> products;
  final String? viewAllLink;
  final List<CollectionTab> tabs;

  /// Tab key to product ids shown under that tab.
  final Map<String, List<int>> panels;

  List<ProductSummary> productsFor(String? tabKey) {
    final ids = tabKey == null ? null : panels[tabKey];
    if (ids == null) return products;
    final byId = {for (final p in products) p.id: p};
    return [for (final id in ids) ?byId[id]];
  }
}

@immutable
class PriceBand {
  const PriceBand({required this.label, required this.link, this.eyebrow, this.image});

  final String label;
  final String link;
  final String? eyebrow;
  final String? image;
}

class PriceBandsSection extends HomeSection {
  const PriceBandsSection({
    required super.id,
    super.title,
    super.subtitle,
    required this.bands,
  });

  final List<PriceBand> bands;
}

@immutable
class DealTile {
  const DealTile({
    required this.name,
    required this.slug,
    this.maxDiscount = 0,
    this.items = 0,
    this.image,
  });

  final String name;
  final String slug;
  final int maxDiscount;
  final int items;
  final String? image;
}

class DealsSection extends HomeSection {
  const DealsSection({
    required super.id,
    super.title,
    super.subtitle,
    this.tiles = const [],
    this.products = const [],
  });

  final List<DealTile> tiles;
  final List<ProductSummary> products;
}

class PromoBannerSection extends HomeSection {
  const PromoBannerSection({
    required super.id,
    super.title,
    super.subtitle,
    required this.desktopImage,
    required this.mobileImage,
    this.buttonText,
    this.link,
    this.position = 'left',
    this.darkText = false,
  });

  final String desktopImage;
  final String mobileImage;
  final String? buttonText;
  final String? link;
  final String position;
  final bool darkText;
}

@immutable
class CustomerReview {
  const CustomerReview({
    required this.name,
    required this.rating,
    required this.comment,
    this.verified = false,
    this.productTitle,
    this.productSlug,
  });

  final String name;
  final int rating;
  final String comment;
  final bool verified;
  final String? productTitle;
  final String? productSlug;
}

class ReviewsSection extends HomeSection {
  const ReviewsSection({
    required super.id,
    super.title,
    super.subtitle,
    required this.reviews,
    this.average = 0,
    this.total = 0,
  });

  final List<CustomerReview> reviews;
  final double average;
  final int total;
}

@immutable
class TrustPerk {
  const TrustPerk({required this.icon, required this.title, required this.text});

  /// Material Symbols name from the website, e.g. `local_shipping`.
  final String icon;
  final String title;
  final String text;
}

class TrustStripSection extends HomeSection {
  const TrustStripSection({required super.id, required this.perks});
  final List<TrustPerk> perks;
}

@immutable
class BlogPost {
  const BlogPost({required this.title, required this.url, this.excerpt, this.image, this.date});

  final String title;
  final String url;
  final String? excerpt;
  final String? image;
  final String? date;
}

class BlogPostsSection extends HomeSection {
  const BlogPostsSection({required super.id, super.title, super.subtitle, required this.posts});
  final List<BlogPost> posts;
}

@immutable
class BrandLogo {
  const BrandLogo({required this.name, required this.slug, this.logo});

  final String name;
  final String slug;
  final String? logo;
}

class BrandLogosSection extends HomeSection {
  const BrandLogosSection({required super.id, super.title, super.subtitle, required this.brands});
  final List<BrandLogo> brands;
}

/// Products in the live flash sale, with a countdown.
class FlashSaleSection extends HomeSection {
  const FlashSaleSection({required super.id, super.title, super.subtitle, required this.products, this.endsIn});
  final List<ProductSummary> products;
  final Duration? endsIn;
}

/// Filled on the device from the shopper's own browsing history.
class RecentlyViewedSection extends HomeSection {
  const RecentlyViewedSection({required super.id, super.title, super.subtitle, this.limit = 8});
  final int limit;
}
