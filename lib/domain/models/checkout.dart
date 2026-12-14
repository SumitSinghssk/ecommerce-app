import 'package:flutter/foundation.dart';

import 'account.dart';

/// The cart as priced by the server at checkout.
@immutable
class ServerCartItem {
  const ServerCartItem({
    required this.productId,
    required this.title,
    required this.quantity,
    required this.unitPrice,
    this.variantId,
    this.variantName,
    this.image,
    this.listPrice,
  });

  final int productId;
  final int? variantId;
  final String title;
  final String? variantName;
  final String? image;
  final int quantity;
  final double unitPrice;
  final double? listPrice;

  double get total => unitPrice * quantity;
}

@immutable
class CartProblem {
  const CartProblem({required this.productId, this.variantId, required this.message});
  final int productId;
  final int? variantId;
  final String message;
}

@immutable
class PaymentOption {
  const PaymentOption({required this.key, required this.title, this.description = '', this.indiaOnly = false});

  /// `cod`, `razorpay`, `phonepe`, `cashfree`, `stripe` or `paypal`.
  final String key;
  final String title;
  final String description;
  final bool indiaOnly;

  bool get isCod => key == 'cod';
}

@immutable
class CouponOffer {
  const CouponOffer({required this.code, required this.title, this.terms, this.saving, this.needed});
  final String code;
  final String title;
  final String? terms;
  final double? saving;

  /// Amount still needed to unlock it.
  final double? needed;
}

@immutable
class AppliedCoupon {
  const AppliedCoupon({required this.code, required this.discount});
  final String code;
  final double discount;
}

@immutable
class CheckoutOptions {
  const CheckoutOptions({
    required this.items,
    required this.subtotal,
    required this.paymentMethods,
    this.problems = const [],
    this.countries = const {'IN': 'India'},
    this.defaultCountry = 'IN',
    this.states = const [],
    this.savedAddresses = const [],
    this.prefillEmail,
    this.prefillPhone,
    this.prefillFirstName,
    this.prefillLastName,
    this.offers = const [],
    this.almostOffers = const [],
    this.appliedCoupon,
    this.couponNotice,
  });

  final List<ServerCartItem> items;
  final double subtotal;
  final List<CartProblem> problems;
  final List<PaymentOption> paymentMethods;

  /// Country code to name.
  final Map<String, String> countries;
  final String defaultCountry;
  final List<String> states;
  final List<Address> savedAddresses;
  final String? prefillEmail;
  final String? prefillPhone;
  final String? prefillFirstName;
  final String? prefillLastName;
  final List<CouponOffer> offers;
  final List<CouponOffer> almostOffers;
  final AppliedCoupon? appliedCoupon;
  final String? couponNotice;

  int get count => items.fold(0, (s, i) => s + i.quantity);
}

@immutable
class Charge {
  const Charge(this.label, this.amount);
  final String label;
  final double amount;
}

/// Delivery and payment availability for an address (website quote).
@immutable
class CheckoutQuote {
  const CheckoutQuote({
    required this.available,
    this.unavailableMessage,
    this.charges = const [],
    this.codAllowed = false,
    this.codMessage,
    this.codOtpRequired = false,
    this.codVerified = false,
    this.giftFee,
    this.freeAbove,
    this.daysMin,
    this.daysMax,
  });

  final bool available;
  final String? unavailableMessage;
  final List<Charge> charges;
  final bool codAllowed;
  final String? codMessage;
  final bool codOtpRequired;
  final bool codVerified;

  /// Gift wrap fee when some items can be wrapped; null when not offered.
  final double? giftFee;
  final double? freeAbove;
  final int? daysMin;
  final int? daysMax;

  double get chargesTotal => charges.fold(0, (s, c) => s + c.amount);
}

/// Response to placing an order.
@immutable
class PlacedOrder {
  const PlacedOrder({required this.orderNumber, required this.paymentMethod, required this.needsPayment, this.message});
  final String orderNumber;
  final String paymentMethod;

  /// True for online payment methods: the app must collect payment next.
  final bool needsPayment;
  final String? message;
}

/// How to collect payment for an order.
@immutable
sealed class PaymentStart {
  const PaymentStart();
}

class AlreadyPaid extends PaymentStart {
  const AlreadyPaid();
}

/// Data for the gateway's native SDK (or PayPal's approval page).
class SdkPayment extends PaymentStart {
  const SdkPayment({required this.gateway, required this.data});
  final String gateway;
  final Map<String, dynamic> data;
}

/// Fallback: the gateway's hosted page in an in-app browser.
class HostedPayment extends PaymentStart {
  const HostedPayment({required this.url, required this.returnPaths, required this.successPath});
  final String url;
  final List<String> returnPaths;
  final String successPath;
}
