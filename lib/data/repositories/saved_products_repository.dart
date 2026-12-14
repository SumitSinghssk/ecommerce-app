import 'package:flutter/foundation.dart';

import '../../utils/result.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';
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

/// Wishlist: on the device, and in the website account while signed in.
class WishlistRepository extends SavedProductsRepository {
  WishlistRepository({required super.store, ApiClient? api})
      : _api = api,
        super(key: 'wishlist.v1');

  final ApiClient? _api;
  bool _synced = false;

  /// Adds the device's saved items to the account, then mirrors the account.
  Future<void> connectAccount() async {
    final api = _api;
    if (api == null) return;
    _synced = true;
    final result = await api.post('wishlist/merge', {'product_ids': ids});
    if (result case Ok(:final value)) _replace(value);
  }

  void disconnectAccount() => _synced = false;

  @override
  void add(int id) {
    super.add(id);
    if (_synced) _api!.post('wishlist/$id');
  }

  @override
  void remove(int id) {
    super.remove(id);
    if (_synced) _api!.delete('wishlist/$id');
  }

  void _replace(Map<String, dynamic> json) {
    final serverIds = (json['product_ids'] as List? ?? const []).map(asInt).where((id) => id > 0).toList();
    _ids = serverIds.take(limit).toList();
    _save();
  }
}

class RecentlyViewedRepository extends SavedProductsRepository {
  RecentlyViewedRepository({required super.store}) : super(key: 'recent.v1', limit: 20);
}

/// Products picked for side-by-side comparison (up to 4, like the website).
class CompareRepository extends SavedProductsRepository {
  CompareRepository({required super.store}) : super(key: 'compare.v1', limit: 4);

  bool get isFull => count >= limit;

  /// Returns false when the list is already full.
  bool tryAdd(int id) {
    if (contains(id)) return true;
    if (isFull) return false;
    _ids = [..._ids, id];
    _save();
    return true;
  }
}
