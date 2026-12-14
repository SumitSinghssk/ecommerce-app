import 'package:flutter/foundation.dart';

import '../../domain/models/cart_item.dart';
import '../../utils/result.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';
import '../services/local_store.dart';

/// The shopper's cart. Always kept on the device so it works offline; while
/// signed in it is also the website account's cart, so items added in the
/// app appear on the website and the other way round.
class CartRepository extends ChangeNotifier {
  CartRepository({required LocalStore store, ApiClient? api})
      : _store = store,
        _api = api {
    _items = [
      for (final raw in _store.readList(_key))
        if (raw is Map) ?_tryParse(raw.cast<String, dynamic>()),
    ];
  }

  static const _key = 'cart.v1';
  static const maxQuantity = 10;

  final LocalStore _store;
  final ApiClient? _api;
  late List<CartItem> _items;
  bool _synced = false;

  /// Shown to the shopper when the server rejects a change (e.g. stock).
  void Function(String message)? onError;

  List<CartItem> get items => List.unmodifiable(_items);
  int get count => _items.fold(0, (sum, i) => sum + i.quantity);
  double get subtotal => _items.fold(0, (sum, i) => sum + i.total);
  double get savings => _items.fold(
        0,
        (sum, i) => sum + (i.regularPrice != null && i.regularPrice! > i.unitPrice ? (i.regularPrice! - i.unitPrice) * i.quantity : 0),
      );
  bool get isEmpty => _items.isEmpty;
  bool get isSynced => _synced;

  int quantityOf(int productId, {int? variantId}) =>
      _items.where((i) => i.productId == productId && (variantId == null || i.variantId == variantId)).fold(0, (s, i) => s + i.quantity);

  // ---- Account sync -------------------------------------------------------

  /// After sign-in (or app start while signed in): adds items saved on the
  /// device that aren't in the account yet, then mirrors the account cart.
  Future<void> connectAccount() async {
    final api = _api;
    if (api == null) return;
    _synced = true;
    final unsynced = _items.where((i) => i.serverId == null).toList();
    final result = unsynced.isEmpty
        ? await api.get('cart')
        : await api.post('cart/merge', {
            'items': [
              for (final i in unsynced) {'product_id': i.productId, 'variant_id': i.variantId, 'qty': i.quantity},
            ],
          });
    if (result case Ok(:final value)) _applyServer(value);
  }

  /// After sign-out the device keeps a guest copy of the cart.
  void disconnectAccount() {
    _synced = false;
    _items = [for (final i in _items) _withServerId(i, null)];
    _save();
  }

  // ---- Changes ----------------------------------------------------------

  void add(CartItem item) {
    final before = _items;
    final index = _items.indexWhere((i) => i.key == item.key);
    if (index == -1) {
      _items = [..._items, item.copyWith(quantity: item.quantity.clamp(1, maxQuantity))];
    } else {
      final merged = (_items[index].quantity + item.quantity).clamp(1, maxQuantity);
      _items = [..._items]..[index] = _items[index].copyWith(quantity: merged);
    }
    _save();
    if (_synced) {
      _remote(() => _api!.post('cart', {'product_id': item.productId, 'variant_id': item.variantId, 'qty': item.quantity}), before);
    }
  }

  void setQuantity(String key, int quantity) {
    final index = _items.indexWhere((i) => i.key == key);
    if (index == -1) return;
    final before = _items;
    final serverId = _items[index].serverId;
    _items = quantity <= 0
        ? ([..._items]..removeAt(index))
        : ([..._items]..[index] = _items[index].copyWith(quantity: quantity.clamp(1, maxQuantity)));
    _save();
    if (_synced && serverId != null) {
      _remote(
        () => quantity <= 0
            ? _api!.delete('cart/$serverId')
            : _api!.put('cart/$serverId', {'qty': quantity.clamp(1, maxQuantity)}),
        before,
      );
    }
  }

  void remove(String key) => setQuantity(key, 0);

  /// After an order: the server empties the account cart itself.
  void clear() {
    _items = [];
    _save();
  }

  Future<void> _remote(Future<Result<Map<String, dynamic>>> Function() call, List<CartItem> before) async {
    final result = await call();
    switch (result) {
      case Ok(:final value):
        _applyServer(value);
      case Error(:final error):
        if (error is ApiException && !error.isOffline) {
          // The website rejected it (stock, variant...): undo and explain.
          _items = before;
          _save();
          onError?.call(error.message);
        }
    }
  }

  void _applyServer(Map<String, dynamic> json) {
    _items = [
      for (final i in asMapList(json['items']))
        CartItem(
          productId: asInt(i['product_id']),
          variantId: asIntOrNull(i['variant_id']),
          slug: asString(i['slug']),
          title: asString(i['title']),
          variantName: asStringOrNull(i['variant_name']),
          imageUrl: asStringOrNull(i['image']),
          unitPrice: asDouble(i['unit_price']),
          regularPrice: asDoubleOrNull(i['list_price']),
          quantity: asInt(i['quantity'], 1),
          serverId: asStringOrNull(i['id']),
        ),
    ];
    _save();
  }

  void _save() {
    notifyListeners();
    _store.writeList(_key, _items.map((i) => i.toJson()).toList());
  }

  static CartItem _withServerId(CartItem i, String? id) => CartItem(
        productId: i.productId,
        variantId: i.variantId,
        slug: i.slug,
        title: i.title,
        variantName: i.variantName,
        imageUrl: i.imageUrl,
        unitPrice: i.unitPrice,
        regularPrice: i.regularPrice,
        quantity: i.quantity,
        serverId: id,
      );

  static CartItem? _tryParse(Json json) {
    try {
      return CartItem.fromJson(json);
    } on Object {
      return null;
    }
  }
}
