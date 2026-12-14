import 'package:flutter/foundation.dart';

import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/product.dart';
import '../../../../utils/result.dart';

/// Wishlist ids live on the device; cards are fetched fresh so prices and
/// stock are current.
class WishlistViewModel extends ChangeNotifier {
  WishlistViewModel({required StoreRepository store, required WishlistRepository wishlist})
      : _store = store,
        _wishlist = wishlist;

  bool _attached = false;

  final StoreRepository _store;
  final WishlistRepository _wishlist;

  List<ProductSummary> _products = const [];
  List<ProductSummary> get products => _products;

  bool _loading = false;
  bool get isLoading => _loading;

  String? _error;
  String? get error => _error;

  Future<void> load() async {
    if (!_attached) {
      _attached = true;
      _wishlist.addListener(_onWishlistChanged);
    }
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _store.productsByIds(_wishlist.ids);
    switch (result) {
      case Ok(:final value):
        _products = value;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  void _onWishlistChanged() {
    final ids = _wishlist.ids.toSet();
    final kept = _products.where((p) => ids.contains(p.id)).toList();
    if (kept.length != ids.length) {
      load();
    } else {
      _products = kept;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_attached) _wishlist.removeListener(_onWishlistChanged);
    super.dispose();
  }
}
