import 'package:flutter/foundation.dart';

import '../../../../data/repositories/cart_repository.dart';
import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/cart_item.dart';
import '../../../../domain/models/product.dart';
import '../../../../domain/models/product_detail.dart';
import '../../../../utils/result.dart';

enum AddToCartOutcome { added, chooseOptions, unavailable }

class ProductDetailViewModel extends ChangeNotifier {
  ProductDetailViewModel({
    required this.slug,
    required StoreRepository store,
    required CartRepository cart,
    required RecentlyViewedRepository recentlyViewed,
  })  : _store = store,
        _cart = cart,
        _recent = recentlyViewed;

  final String slug;
  final StoreRepository _store;
  final CartRepository _cart;
  final RecentlyViewedRepository _recent;

  ProductDetail? _product;
  ProductDetail? get product => _product;

  bool _loading = false;
  bool get isLoading => _loading;

  String? _error;
  String? get error => _error;

  bool _notFound = false;
  bool get notFound => _notFound;

  /// Variant id to chosen option id.
  Map<int, int> _selection = {};
  Map<int, int> get selection => Map.unmodifiable(_selection);

  int _quantity = 1;
  int get quantity => _quantity;

  Future<void> load({bool refresh = false}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _store.product(slug, refresh: refresh);
    switch (result) {
      case Ok(:final value):
        _product = value;
        _selection = Map.of(value.defaultSelection)..removeWhere((variantId, _) => !value.variants.any((v) => v.id == variantId));
        _recent.add(value.id);
      case Error(:final error):
        _error = error.toString();
        _notFound = error is ApiException && error.isNotFound;
    }
    _loading = false;
    notifyListeners();
  }

  // ---- Variant selection ---------------------------------------------------

  VariantCombination? get combination => _product?.combinationFor(_selection);

  bool get selectionComplete => _product == null || _selection.length == _product!.variants.length;

  void select(Variant variant, VariantOption option) {
    _selection = {..._selection, variant.id: option.id};
    _quantity = _quantity.clamp(1, maxQuantity);
    notifyListeners();
  }

  /// Whether picking [option] (keeping the other choices) leads to a
  /// combination that is in stock.
  bool isOptionAvailable(Variant variant, VariantOption option) {
    final p = _product;
    if (p == null || p.combinations.isEmpty) return true;
    final others = {..._selection}..remove(variant.id);
    return p.combinations.any((c) =>
        c.inStock && c.optionIds.contains(option.id) && others.values.every(c.optionIds.contains));
  }

  // ---- Price, stock and images for the current selection -----------------

  String get priceFormatted => combination?.priceFormatted ?? _product?.priceFormatted ?? '';
  double get price => combination?.price ?? _product?.price ?? 0;
  String? get regularPriceFormatted =>
      combination != null ? combination!.regularPriceFormatted : _product?.regularPriceFormatted;
  double? get regularPrice => combination != null ? combination!.regularPrice : _product?.regularPrice;

  int? get discountPercent {
    final regular = regularPrice;
    if (regular == null || regular <= price || regular == 0) return null;
    return ((regular - price) / regular * 100).round();
  }

  int get stock => _product == null
      ? 0
      : _product!.hasVariants
          ? (combination?.inStock ?? false) ? combination!.quantity : 0
          : _product!.quantity;

  bool get inStock => stock > 0;

  int get maxQuantity => stock <= 0 ? 1 : stock.clamp(1, CartRepository.maxQuantity);

  List<ProductImage> get images {
    final p = _product;
    if (p == null) return const [];
    for (final v in p.variants) {
      final option = v.options.where((o) => o.id == _selection[v.id]).firstOrNull;
      if (option != null && option.images.isNotEmpty) return option.images;
    }
    return p.images;
  }

  String? get variantLabel {
    final p = _product;
    if (p == null || p.variants.isEmpty) return null;
    return [
      for (final v in p.variants)
        if (v.options.where((o) => o.id == _selection[v.id]).firstOrNull case final o?) '${v.name}: ${o.name}',
    ].join(', ');
  }

  // ---- Quantity and cart ----------------------------------------------------

  void increment() {
    if (_quantity >= maxQuantity) return;
    _quantity++;
    notifyListeners();
  }

  void decrement() {
    if (_quantity <= 1) return;
    _quantity--;
    notifyListeners();
  }

  AddToCartOutcome addToCart() {
    final p = _product;
    if (p == null) return AddToCartOutcome.unavailable;
    if (p.hasVariants && combination == null) return AddToCartOutcome.chooseOptions;
    if (!inStock) return AddToCartOutcome.unavailable;
    _cart.add(CartItem(
      productId: p.id,
      variantId: combination?.id,
      slug: p.slug,
      title: p.title,
      variantName: variantLabel,
      imageUrl: images.firstOrNull?.url,
      unitPrice: price,
      regularPrice: regularPrice,
      quantity: _quantity,
    ));
    return AddToCartOutcome.added;
  }
}
