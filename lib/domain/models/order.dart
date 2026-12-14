import 'package:flutter/foundation.dart';

import 'checkout.dart';
import 'support.dart';

@immutable
class OrderSummary {
  const OrderSummary({
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    required this.total,
    this.paymentMethod,
    this.itemsCount = 0,
    this.firstItem,
    this.image,
    this.createdAt,
  });

  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String? paymentMethod;
  final double total;
  final int itemsCount;
  final String? firstItem;
  final String? image;
  final DateTime? createdAt;
}

@immutable
class OrderLine {
  const OrderLine({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.variantName,
    this.slug,
    this.image,
  });

  final String name;
  final String? variantName;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String? slug;
  final String? image;
}

/// One step of the order timeline (placed, processing, shipped, ...).
@immutable
class OrderEvent {
  const OrderEvent(this.label, this.at);
  final String label;
  final DateTime at;
}

@immutable
class OrderDetail {
  const OrderDetail({
    this.orderId = 0,
    this.currency,
    this.exchangeRate = 1,
    this.canCancel = false,
    this.returns,
    required this.summary,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.charges,
    required this.shipTo,
    required this.shipAddress,
    this.couponCode,
    this.phone,
    this.trackingNumber,
    this.trackingUrl,
    this.courier,
    this.timeline = const [],
    this.statusReason,
    this.invoiceUrl,
  });

  final int orderId;

  /// Currency and rate the order was placed in (amounts are in base currency).
  final String? currency;
  final double exchangeRate;
  final bool canCancel;
  final ReturnOptions? returns;
  final OrderSummary summary;
  final List<OrderLine> lines;
  final double subtotal;
  final double discount;
  final String? couponCode;
  final List<Charge> charges;
  final String shipTo;
  final String shipAddress;
  final String? phone;
  final String? trackingNumber;
  final String? trackingUrl;
  final String? courier;
  final List<OrderEvent> timeline;
  final String? statusReason;
  final String? invoiceUrl;
}

/// An order looked up with order number + phone (no sign-in).
@immutable
class TrackedOrder {
  const TrackedOrder({
    required this.orderNumber,
    required this.status,
    required this.statusLabel,
    required this.total,
    this.currency,
    this.exchangeRate = 1,
    this.paymentStatus,
    this.destination,
    this.courier,
    this.trackingNumber,
    this.trackingUrl,
    this.timeline = const [],
    this.events = const [],
    this.lines = const [],
  });

  final String orderNumber;
  final String status;
  final String statusLabel;
  final double total;
  final String? currency;
  final double exchangeRate;
  final String? paymentStatus;
  final String? destination;
  final String? courier;
  final String? trackingNumber;
  final String? trackingUrl;
  final List<OrderEvent> timeline;

  /// Courier scan events: (status, location, time).
  final List<({String status, String? location, String? time})> events;
  final List<OrderLine> lines;
}
