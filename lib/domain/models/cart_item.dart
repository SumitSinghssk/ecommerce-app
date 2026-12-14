import 'package:flutter/foundation.dart';

/// A line in the on-device cart. It stores a snapshot of what the shopper
/// saw (title, price, image) so the cart works offline; prices are
/// re-confirmed by the backend at checkout.
@immutable
class CartItem {
  const CartItem({
    required this.productId,
    required this.slug,
    required this.title,
    required this.unitPrice,
    required this.quantity,
    this.variantId,
    this.variantName,
    this.imageUrl,
    this.regularPrice,
    this.serverId,
  });

  final int productId;
  final int? variantId;
  final String slug;
  final String title;
  final String? variantName;
  final String? imageUrl;
  final double unitPrice;
  final double? regularPrice;
  final int quantity;

  /// Row id in the account cart on the server (signed-in shoppers).
  final String? serverId;

  /// Same product in a different variant is a separate cart line.
  String get key => '$productId:${variantId ?? 0}';

  double get total => unitPrice * quantity;

  CartItem copyWith({int? quantity}) => CartItem(
        productId: productId,
        variantId: variantId,
        slug: slug,
        title: title,
        variantName: variantName,
        imageUrl: imageUrl,
        unitPrice: unitPrice,
        regularPrice: regularPrice,
        quantity: quantity ?? this.quantity,
        serverId: serverId,
      );

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'variant_id': variantId,
        'slug': slug,
        'title': title,
        'variant_name': variantName,
        'image': imageUrl,
        'unit_price': unitPrice,
        'regular_price': regularPrice,
        'quantity': quantity,
        'server_id': serverId,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        productId: json['product_id'] as int,
        variantId: json['variant_id'] as int?,
        slug: json['slug'] as String,
        title: json['title'] as String,
        variantName: json['variant_name'] as String?,
        imageUrl: json['image'] as String?,
        unitPrice: (json['unit_price'] as num).toDouble(),
        regularPrice: (json['regular_price'] as num?)?.toDouble(),
        quantity: json['quantity'] as int,
        serverId: json['server_id']?.toString(),
      );

  @override
  bool operator ==(Object other) =>
      other is CartItem && other.key == key && other.quantity == quantity && other.unitPrice == unitPrice;

  @override
  int get hashCode => Object.hash(key, quantity, unitPrice);
}
