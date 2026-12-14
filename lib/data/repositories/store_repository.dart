import 'package:flutter/foundation.dart';

import '../../domain/models/catalog.dart';
import '../../domain/models/home_section.dart';
import '../../domain/models/product.dart';
import '../../domain/models/product_detail.dart';
import '../../domain/models/store_config.dart';
import '../../utils/result.dart';
import '../mappers/mappers.dart';
import '../services/api_client.dart';

/// Single source of truth for storefront data from the backend. Keeps short
/// in-memory caches so moving between tabs doesn't refetch everything.
class StoreRepository {
  StoreRepository({required ApiClient api}) : _api = api;

  final ApiClient _api;

  StoreConfig? _config;
  List<HomeSection>? _home;
  List<CategoryNode>? _categories;
  final _details = <String, ProductDetail>{};

  StoreConfig get config => _config ?? StoreConfig.fallback;

  /// Changes when store data must be reloaded (e.g. the currency changed).
  final ValueNotifier<int> version = ValueNotifier(0);

  /// The latest store config; the app re-themes / re-prices when it changes.
  final ValueNotifier<StoreConfig?> configListenable = ValueNotifier(null);

  /// After switching currency: prices from the server change everywhere.
  Future<void> refreshAll() async {
    _home = null;
    _categories = null;
    _details.clear();
    await loadConfig();
    version.value++;
  }

  Future<Result<StoreConfig>> loadConfig() async {
    final result = await _api.get('config');
    switch (result) {
      case Ok(:final value):
        _config = Mappers.config(value);
        configListenable.value = _config;
        return Result.ok(_config!);
      case Error(:final error):
        return Result.error(error);
    }
  }

  Future<Result<List<HomeSection>>> home({bool refresh = false}) async {
    if (!refresh && _home != null) return Result.ok(_home!);
    return _map(await _api.get('home'), (json) => _home = Mappers.homeSections(json));
  }

  Future<Result<List<CategoryNode>>> categories({bool refresh = false}) async {
    if (!refresh && _categories != null) return Result.ok(_categories!);
    return _map(
      await _api.get('categories'),
      (json) => _categories = (json['categories'] as List? ?? const [])
          .whereType<Map>()
          .map((c) => Mappers.category(c.cast<String, dynamic>()))
          .toList(),
    );
  }

  /// A category listing, or a search when [categorySlug] is null.
  Future<Result<ListingPage>> listing({
    String? categorySlug,
    required ListingQuery query,
    int page = 1,
  }) async {
    final path = categorySlug == null ? 'search' : 'categories/${Uri.encodeComponent(categorySlug)}';
    return _map(await _api.get(path, query: query.toQueryParameters(page: page)), Mappers.listing);
  }

  /// Quick product suggestions while typing (website's header search).
  Future<Result<List<ProductSummary>>> suggest(String text) async =>
      _map(await _api.get('search/suggest', query: {'q': text}), (json) => Mappers.productCards(json['products']));

  Future<Result<ProductDetail>> product(String slug, {bool refresh = false}) async {
    if (!refresh && _details[slug] != null) return Result.ok(_details[slug]!);
    return _map(
      await _api.get('products/${Uri.encodeComponent(slug)}'),
      (json) => _details[slug] = Mappers.productDetail(json),
    );
  }

  Future<Result<List<ProductSummary>>> productsByIds(List<int> ids) async {
    if (ids.isEmpty) return const Result.ok([]);
    return _map(
      await _api.get('products/cards', query: {'ids': ids.join(',')}),
      (json) => Mappers.productCards(json['products']),
    );
  }

  Result<T> _map<T>(Result<Map<String, dynamic>> result, T Function(Map<String, dynamic>) convert) {
    switch (result) {
      case Ok(:final value):
        try {
          return Result.ok(convert(value));
        } on Object catch (e) {
          return Result.error(ApiException('Could not read the store response ($e).'));
        }
      case Error(:final error):
        return Result.error(error);
    }
  }
}
