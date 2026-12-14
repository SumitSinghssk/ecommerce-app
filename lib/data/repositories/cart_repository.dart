import 'package:flutter/foundation.dart';

import '../../domain/models/cart_item.dart';
import '../mappers/json.dart';
import '../services/local_store.dart';

/// The shopper's cart, saved on the device. Every screen that shows the
/// cart (tab badge, cart page, product page) listens to this.
class CartRepository extends ChangeNotifier {
  CartRepository({required LocalStore store}) : _store = store {
    _items = [
      for (final raw in _store.readList(_key))
        if (raw is Map) ?_tryParse(raw.cast<String, dynamic>()),
    ];
  }

  static const _key = 'cart.v1';
  static const maxQuantity = 10;

  final LocalStore _store;
  late List<CartItem> _items;

  List<CartItem> get items => List.unmodifiable(_items);
  int get count => _items.fold(0, (sum, i) => sum + i.quantity);
  double get subtotal => _items.fold(0, (sum, i) => sum + i.total);
  double get savings => _items.fold(
        0,
        (sum, i) => sum + (i.regularPrice != null && i.regularPrice! > i.unitPrice ? (i.regularPrice! - i.unitPrice) * i.quantity : 0),
      );
  bool get isEmpty => _items.isEmpty;

  int quantityOf(int productId, {int? variantId}) =>
      _items.where((i) => i.productId == productId && (variantId == null || i.variantId == variantId)).fold(0, (s, i) => s + i.quantity);

  void add(CartItem item) {
    final index = _items.indexWhere((i) => i.key == item.key);
    if (index == -1) {
      _items = [..._items, item.copyWith(quantity: item.quantity.clamp(1, maxQuantity))];
    } else {
      final merged = (_items[index].quantity + item.quantity).clamp(1, maxQuantity);
      _items = [..._items]..[index] = _items[index].copyWith(quantity: merged);
    }
    _save();
  }

  void setQuantity(String key, int quantity) {
    final index = _items.indexWhere((i) => i.key == key);
    if (index == -1) return;
    _items = quantity <= 0
        ? ([..._items]..removeAt(index))
        : ([..._items]..[index] = _items[index].copyWith(quantity: quantity.clamp(1, maxQuantity)));
    _save();
  }

  void remove(String key) => setQuantity(key, 0);

  void clear() {
    _items = [];
    _save();
  }

  void _save() {
    notifyListeners();
    _store.writeList(_key, _items.map((i) => i.toJson()).toList());
  }

  static CartItem? _tryParse(Json json) {
    try {
      return CartItem.fromJson(json);
    } on Object {
      return null;
    }
  }
}
