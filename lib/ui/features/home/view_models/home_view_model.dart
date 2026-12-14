import 'package:flutter/foundation.dart';

import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/home_section.dart';
import '../../../../domain/models/product.dart';
import '../../../../utils/result.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required StoreRepository store,
    required RecentlyViewedRepository recentlyViewed,
  })  : _store = store,
        _recent = recentlyViewed;

  bool _attached = false;

  /// Listens for changes only once the screen uses this view model, so
  /// spare instances created by router rebuilds don't stay registered.
  void _attach() {
    if (_attached) return;
    _attached = true;
    _recent.addListener(_loadRecent);
    _store.version.addListener(_reload);
  }

  void _reload() => load(refresh: true);

  final StoreRepository _store;
  final RecentlyViewedRepository _recent;

  List<HomeSection> _sections = const [];
  List<HomeSection> get sections => _sections;

  List<ProductSummary> _recentProducts = const [];
  List<ProductSummary> get recentProducts => _recentProducts;

  bool _loading = false;
  bool get isLoading => _loading;

  String? _error;
  String? get error => _error;

  Future<void> load({bool refresh = false}) async {
    _attach();
    _loading = true;
    _error = null;
    notifyListeners();

    final result = await _store.home(refresh: refresh);
    switch (result) {
      case Ok(:final value):
        _sections = value;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
    await _loadRecent();
  }

  Future<void> _loadRecent() async {
    if (!_sections.any((s) => s is RecentlyViewedSection) || _recent.ids.isEmpty) {
      if (_recentProducts.isNotEmpty) {
        _recentProducts = const [];
        notifyListeners();
      }
      return;
    }
    final result = await _store.productsByIds(_recent.ids.take(12).toList());
    if (result case Ok(:final value)) {
      _recentProducts = value;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_attached) {
      _recent.removeListener(_loadRecent);
      _store.version.removeListener(_reload);
    }
    super.dispose();
  }
}
