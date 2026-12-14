import 'package:flutter/foundation.dart';

import '../services/local_store.dart';

/// An ordered set of product ids saved on the device. Used for the
/// wishlist and for recently viewed products; product cards are fetched
/// fresh from the API so prices and stock are always current.
class SavedProductsRepository extends ChangeNotifier {
  SavedProductsRepository({required LocalStore store, required String key, this.limit = 100})
      : _store = store,
        _key = key {
    _ids = _store.readList(_key).whereType<int>().toList();
  }

  final LocalStore _store;
  final String _key;
  final int limit;
  late List<int> _ids;

  /// Most recent first.
  List<int> get ids => List.unmodifiable(_ids);
  int get count => _ids.length;
  bool contains(int id) => _ids.contains(id);

  void add(int id) {
    _ids = [id, ..._ids.where((i) => i != id)].take(limit).toList();
    _save();
  }

  void remove(int id) {
    if (!_ids.contains(id)) return;
    _ids = _ids.where((i) => i != id).toList();
    _save();
  }

  /// Returns true when the product is now saved.
  bool toggle(int id) {
    final adding = !contains(id);
    adding ? add(id) : remove(id);
    return adding;
  }

  void _save() {
    notifyListeners();
    _store.writeList(_key, _ids);
  }
}

class WishlistRepository extends SavedProductsRepository {
  WishlistRepository({required super.store}) : super(key: 'wishlist.v1');
}

class RecentlyViewedRepository extends SavedProductsRepository {
  RecentlyViewedRepository({required super.store}) : super(key: 'recent.v1', limit: 20);
}
