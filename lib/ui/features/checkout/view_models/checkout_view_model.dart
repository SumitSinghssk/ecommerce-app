import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/account_repository.dart';
import '../../../../data/repositories/cart_repository.dart';
import '../../../../data/repositories/checkout_repository.dart';
import '../../../../domain/models/account.dart';
import '../../../../domain/models/checkout.dart';
import '../../../../utils/result.dart';
import '../payment_launcher.dart';

sealed class CheckoutOutcome {
  const CheckoutOutcome();
}

class OrderConfirmed extends CheckoutOutcome {
  const OrderConfirmed(this.orderNumber, {this.paid = false});
  final String orderNumber;
  final bool paid;
}

/// The order exists but payment didn't complete; the shopper can retry.
class PaymentIncomplete extends CheckoutOutcome {
  const PaymentIncomplete(this.message);
  final String message;
}

class CheckoutFailed extends CheckoutOutcome {
  const CheckoutFailed(this.message);
  final String message;
}

/// Opens the payment UI and reports what happened (see [PaymentLauncher]).
typedef CollectPayment = Future<SdkResult> Function(PaymentStart start);

class CheckoutViewModel extends ChangeNotifier {
  CheckoutViewModel({
    required CheckoutRepository checkout,
    required AccountRepository account,
    required CartRepository cart,
    this.isGuest = false,
  })  : _checkout = checkout,
        _account = account,
        _cart = cart;

  final CheckoutRepository _checkout;
  final AccountRepository _account;
  final CartRepository _cart;

  /// Checking out without an account (allowed, like on the website).
  final bool isGuest;

  CheckoutOptions? _options;
  CheckoutOptions? get options => _options;

  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get error => _error;

  // ---- Shopper choices --------------------------------------------------
  Address? _address;
  Address? get address => _address;
  String _email = '';
  String get email => _email;
  String? _paymentMethod;
  String? get paymentMethod => _paymentMethod;
  bool _giftWrap = false;
  bool get giftWrap => _giftWrap;
  String giftMessage = '';
  AppliedCoupon? _coupon;
  AppliedCoupon? get coupon => _coupon;

  // ---- Server answers ----------------------------------------------------
  CheckoutQuote? _quote;
  CheckoutQuote? get quote => _quote;
  bool _quoting = false;
  bool get isQuoting => _quoting;
  String? _couponError;
  String? get couponError => _couponError;
  bool _couponBusy = false;
  bool get isCouponBusy => _couponBusy;

  bool _codOtpSent = false;
  bool get codOtpSent => _codOtpSent;
  bool _codVerified = false;
  bool get codVerified => _codVerified || (_quote?.codVerified ?? false);
  String? _codMessage;
  String? get codMessage => _codMessage;

  bool _placing = false;
  bool get isPlacing => _placing;

  /// Online order waiting for payment (retry pays this order again).
  String? _pendingOrder;
  String? get pendingOrder => _pendingOrder;

  Map<String, String> _fieldErrors = const {};
  Map<String, String> get fieldErrors => _fieldErrors;

  int _quoteRequest = 0;

  Future<void> start() async {
    _loading = true;
    _error = null;
    notifyListeners();

    final result = await _checkout.start(_cart.items);
    switch (result) {
      case Ok(:final value):
        _options = value;
        _coupon = value.appliedCoupon;
        _email = value.prefillEmail ?? '';
        _address = value.savedAddresses.where((a) => a.isDefault).firstOrNull ?? value.savedAddresses.firstOrNull;
        _paymentMethod = value.paymentMethods.where((m) => !m.isCod).firstOrNull?.key ?? value.paymentMethods.firstOrNull?.key;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
    if (_address != null) unawaited(_requote());
  }

  // ---- Totals (estimate; the server computes the final amount) ---------

  double get subtotal => _options?.subtotal ?? 0;
  double get discount => _coupon?.discount ?? 0;
  double get giftFee => _giftWrap ? (_quote?.giftFee ?? 0) : 0;
  double get total => (subtotal - discount + (_quote?.chargesTotal ?? 0) + giftFee).clamp(0, double.infinity);

  bool get needsCodOtp => _paymentMethod == 'cod' && (_quote?.codOtpRequired ?? false) && !codVerified;

  String? get blocker {
    if (_options == null) return 'Loading…';
    if (_options!.items.isEmpty) return 'Your cart is empty.';
    if (_address == null) return 'Add a delivery address.';
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email)) return 'Enter your email for order updates.';
    if (_paymentMethod == null) return 'Choose a payment method.';
    if (_quote != null && !_quote!.available) return _quote!.unavailableMessage ?? 'We cannot deliver to this address.';
    if (_paymentMethod == 'cod' && _quote != null && !_quote!.codAllowed) {
      return _quote!.codMessage ?? 'Cash on delivery is not available for this order.';
    }
    if (needsCodOtp) return 'Confirm your phone number for cash on delivery.';
    return null;
  }

  // ---- Choices ------------------------------------------------------------

  void setEmail(String value) {
    _email = value.trim();
    notifyListeners();
  }

  void selectAddress(Address address) {
    _address = address;
    _codOtpSent = false;
    _codVerified = false;
    notifyListeners();
    _requote();
  }

  /// Saves a new or edited address to the address book, then selects it.
  /// Guests have no address book: the address is used for this order only.
  Future<String?> saveAddress(Address address) async {
    if (isGuest) {
      final local = Address(
        id: address.id ?? -DateTime.now().millisecondsSinceEpoch,
        label: address.label,
        firstName: address.firstName,
        lastName: address.lastName,
        phone: address.phone,
        address: address.address,
        city: address.city,
        state: address.state,
        postalCode: address.postalCode,
        country: address.country,
      );
      if (_options != null) _options = _copyOptions(savedAddresses: [...?_options?.savedAddresses.where((a) => a.id != local.id), local]);
      selectAddress(local);
      return null;
    }
    final result = await _account.saveAddress(address);
    switch (result) {
      case Ok(:final value):
        final list = [...?_options?.savedAddresses.where((a) => a.id != value.id), value];
        if (_options != null) _options = _copyOptions(savedAddresses: list);
        selectAddress(value);
        return null;
      case Error(:final error):
        return error.toString();
    }
  }

  void setPaymentMethod(String key) {
    if (_paymentMethod == key) return;
    _paymentMethod = key;
    _pendingOrder = null;
    notifyListeners();
    _requote();
  }

  void setGiftWrap(bool value) {
    _giftWrap = value;
    notifyListeners();
    _requote();
  }

  Future<void> applyCoupon(String code) async {
    if (code.trim().isEmpty) return;
    _couponBusy = true;
    _couponError = null;
    notifyListeners();
    final result = await _checkout.applyCoupon(code);
    switch (result) {
      case Ok(:final value):
        _coupon = value;
      case Error(:final error):
        _couponError = error.toString();
    }
    _couponBusy = false;
    notifyListeners();
  }

  Future<void> removeCoupon() async {
    _couponBusy = true;
    notifyListeners();
    await _checkout.removeCoupon();
    _coupon = null;
    _couponBusy = false;
    notifyListeners();
  }

  Future<void> sendCodOtp() async {
    final phone = _address?.phone;
    if (phone == null) return;
    final result = await _checkout.sendCodOtp(phone, email: _email);
    switch (result) {
      case Ok(:final value):
        _codOtpSent = true;
        _codMessage = value;
      case Error(:final error):
        _codMessage = error.toString();
    }
    notifyListeners();
  }

  Future<bool> verifyCodOtp(String code) async {
    final phone = _address?.phone;
    if (phone == null) return false;
    final result = await _checkout.verifyCodOtp(phone, code);
    switch (result) {
      case Ok():
        _codVerified = true;
        _codMessage = 'Phone number confirmed.';
      case Error(:final error):
        _codMessage = error.toString();
    }
    notifyListeners();
    return _codVerified;
  }

  Future<void> _requote() async {
    final address = _address;
    if (address == null) return;
    final request = ++_quoteRequest;
    _quoting = true;
    notifyListeners();
    final result = await _checkout.quote(address: address, paymentMethod: _paymentMethod, giftWrap: _giftWrap, email: _email);
    if (request != _quoteRequest) return;
    if (result case Ok(:final value)) _quote = value;
    _quoting = false;
    notifyListeners();
  }

  // ---- Place order and pay ----------------------------------------------

  Future<CheckoutOutcome> placeOrder({required CollectPayment collect}) async {
    if (_placing) return const CheckoutFailed('Please wait…');
    final problem = blocker;
    if (problem != null) return CheckoutFailed(problem);

    _placing = true;
    _fieldErrors = const {};
    notifyListeners();
    try {
      var orderNumber = _pendingOrder;
      if (orderNumber == null) {
        final placed = await _checkout.placeOrder(
          address: _address!,
          email: _email,
          paymentMethod: _paymentMethod!,
          giftWrap: _giftWrap,
          giftMessage: giftMessage,
        );
        switch (placed) {
          case Error(:final error):
            if (error is ApiException) {
              _fieldErrors = error.fieldErrors;
              if (error.data['cod_otp_required'] == true) {
                _quote = _copyQuote(codOtpRequired: true);
              }
            }
            return CheckoutFailed(error.toString());
          case Ok(:final value):
            if (!value.needsPayment) {
              _cart.clear();
              return OrderConfirmed(value.orderNumber);
            }
            orderNumber = value.orderNumber;
            _pendingOrder = orderNumber;
        }
      }
      return await _pay(orderNumber, collect);
    } finally {
      _placing = false;
      notifyListeners();
    }
  }

  Future<CheckoutOutcome> _pay(String orderNumber, CollectPayment collect) async {
    final start = await _checkout.startPayment(orderNumber);
    switch (start) {
      case Error(:final error):
        return PaymentIncomplete(error.toString());
      case Ok(value: AlreadyPaid()):
        return _paid(orderNumber);
      case Ok(:final value):
        final sdk = await collect(value);
        if (sdk is SdkCancelled) return const PaymentIncomplete('Payment cancelled. Your order is saved — you can pay again.');
        if (sdk is SdkFailed) {
          // Still ask the server: some SDKs report failure after a slow success.
          final check = await _checkout.verifyPayment(orderNumber, const {});
          if (check case Ok(value: true)) return _paid(orderNumber);
          return PaymentIncomplete(sdk.message);
        }
        final verify = await _checkout.verifyPayment(orderNumber, (sdk as SdkFinished).params);
        return switch (verify) {
          Ok(value: true) => _paid(orderNumber),
          Ok() => const PaymentIncomplete('We could not confirm the payment yet. If money was deducted it will be confirmed shortly.'),
          Error(:final error) => PaymentIncomplete(error.toString()),
        };
    }
  }

  CheckoutOutcome _paid(String orderNumber) {
    _pendingOrder = null;
    _cart.clear();
    return OrderConfirmed(orderNumber, paid: true);
  }

  CheckoutOptions _copyOptions({List<Address>? savedAddresses}) {
    final o = _options!;
    return CheckoutOptions(
      items: o.items,
      subtotal: o.subtotal,
      problems: o.problems,
      paymentMethods: o.paymentMethods,
      countries: o.countries,
      defaultCountry: o.defaultCountry,
      states: o.states,
      savedAddresses: savedAddresses ?? o.savedAddresses,
      prefillEmail: o.prefillEmail,
      prefillPhone: o.prefillPhone,
      prefillFirstName: o.prefillFirstName,
      prefillLastName: o.prefillLastName,
      offers: o.offers,
      almostOffers: o.almostOffers,
      appliedCoupon: _coupon,
      couponNotice: o.couponNotice,
    );
  }

  CheckoutQuote _copyQuote({bool? codOtpRequired}) {
    final q = _quote ?? const CheckoutQuote(available: true, codAllowed: true);
    return CheckoutQuote(
      available: q.available,
      unavailableMessage: q.unavailableMessage,
      charges: q.charges,
      codAllowed: q.codAllowed,
      codMessage: q.codMessage,
      codOtpRequired: codOtpRequired ?? q.codOtpRequired,
      codVerified: q.codVerified,
      giftFee: q.giftFee,
      freeAbove: q.freeAbove,
      daysMin: q.daysMin,
      daysMax: q.daysMax,
    );
  }
}
