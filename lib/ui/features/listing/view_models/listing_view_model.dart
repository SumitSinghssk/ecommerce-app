import 'package:flutter/foundation.dart';

import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/catalog.dart';
import '../../../../domain/models/product.dart';
import '../../../../utils/result.dart';

/// Product listing for a category, a search, or a filtered collection, with
/// infinite scroll. Filters and sort are applied by the backend.
class ListingViewModel extends ChangeNotifier {
  ListingViewModel({
    required StoreRepository store,
    this.categorySlug,
    ListingQuery query = const ListingQuery(),
  })  : _store = store,
        _query = query;

  final StoreRepository _store;
  final String? categorySlug;

  ListingQuery _query;
  ListingQuery get query => _query;

  ListingPage? _page;
  List<ProductSummary> _products = const [];
  List<ProductSummary> get products => _products;
  ListingFacets get facets => _page?.facets ?? const ListingFacets();
  List<SortOption> get sortOptions => _page?.sortOptions ?? const [];
  int get total => _page?.total ?? 0;
  String? get title => _page?.title;
  String? get description => _page?.description;
  bool get hasMore => _page?.hasMore ?? false;
  bool get hasLoaded => _page != null;

  bool _loading = false;
  bool get isLoading => _loading;

  bool _loadingMore = false;
  bool get isLoadingMore => _loadingMore;

  String? _error;
  String? get error => _error;

  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    _loading = true;
    _error = null;
    notifyListeners();

    final result = await _store.listing(categorySlug: categorySlug, query: _query);
    if (request != _request) return; // A newer filter change superseded this one.

    switch (result) {
      case Ok(:final value):
        _page = value;
        _products = value.products;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    final page = _page;
    if (page == null || !page.hasMore || _loadingMore || _loading) return;
    final request = _request;
    _loadingMore = true;
    notifyListeners();

    final result = await _store.listing(categorySlug: categorySlug, query: _query, page: page.currentPage + 1);
    if (request != _request) return;
    if (result case Ok(:final value)) {
      _page = value;
      final seen = _products.map((p) => p.id).toSet();
      _products = [..._products, ...value.products.where((p) => seen.add(p.id))];
    }
    _loadingMore = false;
    notifyListeners();
  }

  void apply(ListingQuery query) {
    if (query == _query) return;
    _query = query;
    load();
  }

  void setSort(String sort) => apply(_query.copyWith(sort: sort));

  void clearFilters() => apply(_query.clearFilters());
}
