import 'package:flutter/foundation.dart';

import 'product.dart';

@immutable
class CategoryNode {
  const CategoryNode({
    required this.id,
    required this.name,
    required this.slug,
    this.image,
    this.icon,
    this.count = 0,
    this.description,
    this.children = const [],
  });

  final int id;
  final String name;
  final String slug;
  final String? image;
  final String? icon;
  final int count;
  final String? description;
  final List<CategoryNode> children;
}

@immutable
class SortOption {
  const SortOption(this.key, this.label);
  final String key;
  final String label;
}

@immutable
class FacetValue {
  const FacetValue({required this.value, required this.label, this.count = 0});

  /// What is sent back to the API (a slug, a rating step, ...).
  final String value;
  final String label;
  final int count;
}

/// A group of filter values, e.g. "Size" (S, M, L) or "Material".
@immutable
class FacetGroup {
  const FacetGroup({required this.key, required this.label, required this.values, this.isColour = false});

  /// Sent back to the API: the variant key (lower-case name) or spec name.
  final String key;
  final String label;
  final List<FacetValue> values;
  final bool isColour;
}

/// Filters available for the current listing, computed by the backend.
@immutable
class ListingFacets {
  const ListingFacets({
    this.total = 0,
    this.priceMin = 0,
    this.priceMax = 0,
    this.inStockCount = 0,
    this.brands = const [],
    this.tags = const [],
    this.ratings = const [],
    this.categories = const [],
    this.variants = const [],
    this.specs = const [],
  });

  final int total;
  final int priceMin;
  final int priceMax;
  final int inStockCount;
  final List<FacetValue> brands;
  final List<FacetValue> tags;
  final List<FacetValue> ratings;
  final List<FacetValue> categories;

  /// Size, colour and other variant options (`variants[key][]`).
  final List<FacetGroup> variants;

  /// Filterable specifications (`spec[name][]`).
  final List<FacetGroup> specs;

  bool get hasPriceRange => priceMax > priceMin;
}

typedef FacetSelection = Map<String, Set<String>>;

bool _selectionEquals(FacetSelection a, FacetSelection b) =>
    a.length == b.length && a.entries.every((e) => setEquals(b[e.key], e.value));

int _selectionHash(FacetSelection s) =>
    Object.hashAllUnordered(s.entries.map((e) => Object.hash(e.key, Object.hashAllUnordered(e.value))));

/// The filters and sort the shopper picked. Turned into query parameters
/// that match the website's listing URLs, so the API filters identically.
@immutable
class ListingQuery {
  const ListingQuery({
    this.search,
    this.sort = 'latest',
    this.minPrice,
    this.maxPrice,
    this.inStock = false,
    this.rating,
    this.brands = const {},
    this.tags = const {},
    this.category,
    this.variants = const {},
    this.specs = const {},
  });

  final String? search;
  final String sort;
  final int? minPrice;
  final int? maxPrice;
  final bool inStock;
  final String? rating;
  final Set<String> brands;
  final Set<String> tags;
  final String? category;
  final FacetSelection variants;
  final FacetSelection specs;

  /// Number of active filters (not counting sort and search text).
  int get activeFilterCount =>
      (minPrice != null || maxPrice != null ? 1 : 0) +
      (inStock ? 1 : 0) +
      (rating != null ? 1 : 0) +
      brands.length +
      tags.length +
      (category != null ? 1 : 0) +
      variants.values.fold<int>(0, (s, v) => s + v.length) +
      specs.values.fold<int>(0, (s, v) => s + v.length);

  ListingQuery copyWith({
    String? search,
    String? sort,
    int? Function()? minPrice,
    int? Function()? maxPrice,
    bool? inStock,
    String? Function()? rating,
    Set<String>? brands,
    Set<String>? tags,
    String? Function()? category,
    FacetSelection? variants,
    FacetSelection? specs,
  }) {
    return ListingQuery(
      search: search ?? this.search,
      sort: sort ?? this.sort,
      minPrice: minPrice != null ? minPrice() : this.minPrice,
      maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
      inStock: inStock ?? this.inStock,
      rating: rating != null ? rating() : this.rating,
      brands: brands ?? this.brands,
      tags: tags ?? this.tags,
      category: category != null ? category() : this.category,
      variants: variants ?? this.variants,
      specs: specs ?? this.specs,
    );
  }

  /// Toggles one value in a facet group (variants or specs).
  static FacetSelection toggle(FacetSelection current, String key, String value, bool on) {
    final next = {for (final e in current.entries) e.key: {...e.value}};
    final set = next.putIfAbsent(key, () => <String>{});
    on ? set.add(value) : set.remove(value);
    if (set.isEmpty) next.remove(key);
    return next;
  }

  ListingQuery clearFilters() => ListingQuery(search: search, sort: sort);

  Map<String, dynamic> toQueryParameters({int page = 1}) => {
        if (search != null && search!.isNotEmpty) 'q': search,
        'sort': sort,
        'page': '$page',
        if (minPrice != null) 'min_price': '$minPrice',
        if (maxPrice != null) 'max_price': '$maxPrice',
        if (inStock) 'in_stock': '1',
        if (rating != null) 'min_rating': rating,
        if (brands.isNotEmpty) 'brand[]': brands.toList(),
        if (tags.isNotEmpty) 'tag[]': tags.toList(),
        if (category != null) 'category': category,
        for (final e in variants.entries)
          if (e.value.isNotEmpty) 'variants[${e.key}][]': e.value.toList(),
        for (final e in specs.entries)
          if (e.value.isNotEmpty) 'spec[${e.key}][]': e.value.toList(),
      };

  /// Builds a query from a website URL's parameters (e.g. a banner link).
  factory ListingQuery.fromUri(Uri uri) {
    final p = uri.queryParametersAll;
    String? one(String k) => p[k]?.firstOrNull;
    FacetSelection group(String prefix) {
      final out = <String, Set<String>>{};
      final pattern = RegExp('^${RegExp.escape(prefix)}' r'\[([^\]]+)\](\[\d*\])?$');
      for (final e in p.entries) {
        final m = pattern.firstMatch(e.key);
        if (m != null) out.putIfAbsent(m.group(1)!, () => {}).addAll(e.value.where((v) => v.isNotEmpty));
      }
      out.removeWhere((_, v) => v.isEmpty);
      return out;
    }

    return ListingQuery(
      search: one('q'),
      sort: one('sort') ?? 'latest',
      minPrice: int.tryParse(one('min_price') ?? ''),
      maxPrice: int.tryParse(one('max_price') ?? ''),
      inStock: one('in_stock') == '1',
      rating: one('min_rating') ?? one('rating'),
      brands: {...?p['brand[]'], ...?p['brand']},
      tags: {...?p['tag[]'], ...?p['tag']},
      category: one('category'),
      variants: group('variants'),
      specs: group('spec'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ListingQuery &&
      other.search == search &&
      other.sort == sort &&
      other.minPrice == minPrice &&
      other.maxPrice == maxPrice &&
      other.inStock == inStock &&
      other.rating == rating &&
      setEquals(other.brands, brands) &&
      setEquals(other.tags, tags) &&
      other.category == category &&
      _selectionEquals(other.variants, variants) &&
      _selectionEquals(other.specs, specs);

  @override
  int get hashCode => Object.hash(search, sort, minPrice, maxPrice, inStock, rating, Object.hashAllUnordered(brands),
      Object.hashAllUnordered(tags), category, _selectionHash(variants), _selectionHash(specs));
}

@immutable
class ListingPage {
  const ListingPage({
    required this.products,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.sortOptions,
    required this.facets,
    this.title,
    this.description,
    this.breadcrumbs = const [],
  });

  final List<ProductSummary> products;
  final int currentPage;
  final int lastPage;
  final int total;
  final List<SortOption> sortOptions;
  final ListingFacets facets;
  final String? title;
  final String? description;
  final List<String> breadcrumbs;

  bool get hasMore => currentPage < lastPage;
}
