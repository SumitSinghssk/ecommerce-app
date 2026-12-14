import '../../domain/models/account.dart';
import '../../domain/models/cart_item.dart';
import '../../domain/models/checkout.dart';
import '../../utils/result.dart';
import '../mappers/account_mappers.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';

/// Checkout calls. The server applies the website's rules for stock,
/// coupons, delivery, COD and order placement.
class CheckoutRepository {
  CheckoutRepository({required ApiClient api}) : _api = api;

  final ApiClient _api;

  /// Sends the on-device cart to the server, then loads checkout data.
  Future<Result<CheckoutOptions>> start(List<CartItem> cart) async {
    final synced = await _api.post('checkout/cart', {
      'items': [
        for (final i in cart) {'product_id': i.productId, 'variant_id': i.variantId, 'qty': i.quantity},
      ],
    });
    if (synced case Error(:final error)) return Result.error(error);
    final problems = asMapList((synced as Ok<Map<String, dynamic>>).value['problems']);

    final options = await _api.get('checkout/options');
    return switch (options) {
      Ok(:final value) => Result.ok(AccountMappers.options({...value, 'problems': problems})),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<CheckoutOptions>> refresh() async => _map(await _api.get('checkout/options'), AccountMappers.options);

  Future<Result<CheckoutQuote>> quote({
    required Address address,
    required String? paymentMethod,
    required bool giftWrap,
    String? email,
  }) async =>
      _map(
        await _api.post('checkout/quote', {
          'country': address.country,
          'state': address.state,
          'postal_code': address.postalCode,
          'phone': address.phone,
          if (email != null && email.isNotEmpty) 'email': email,
          'payment_method': ?paymentMethod,
          'gift_wrap': giftWrap,
        }),
        AccountMappers.quote,
      );

  Future<Result<AppliedCoupon>> applyCoupon(String code) async => _map(
        await _api.post('checkout/coupon/apply', {'code': code.trim()}),
        (j) => AccountMappers.appliedCoupon(j['coupon'])!,
      );

  Future<Result<void>> removeCoupon() async => _map(await _api.post('checkout/coupon/remove'), (_) {});

  Future<Result<String>> sendCodOtp(String phone, {String? email}) async => _map(
        await _api.post('checkout/cod-otp/send', {'phone': phone, if (email != null && email.isNotEmpty) 'email': email}),
        (j) => asString(j['message'], 'Code sent.'),
      );

  Future<Result<void>> verifyCodOtp(String phone, String code) async =>
      _map(await _api.post('checkout/cod-otp/verify', {'phone': phone, 'code': code}), (_) {});

  Future<Result<PlacedOrder>> placeOrder({
    required Address address,
    required String email,
    required String paymentMethod,
    bool giftWrap = false,
    String? giftMessage,
    String? notes,
    bool whatsappUpdates = false,
  }) async =>
      _map(
        await _api.post('checkout/order', {
          ...address.toJson()..remove('label')..remove('is_default'),
          'email': email,
          'payment_method': paymentMethod,
          'gift_wrap': giftWrap,
          if (giftWrap && giftMessage != null && giftMessage.isNotEmpty) 'gift_message': giftMessage,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
          'whatsapp_updates': whatsappUpdates,
        }),
        (j) {
          final type = asString(j['type'], paymentMethod);
          final orderNumber = asStringOrNull(j['order_number']) ??
              Uri.tryParse(asString(j['redirect_url']))?.pathSegments.lastOrNull ??
              Uri.tryParse(asString(j['verify_url']))?.pathSegments.lastOrNull ??
              '';
          return PlacedOrder(
            orderNumber: orderNumber,
            paymentMethod: paymentMethod,
            needsPayment: type != 'cod',
            message: asStringOrNull(j['message']),
          );
        },
      );

  Future<Result<PaymentStart>> startPayment(String orderNumber) async => _map(
        await _api.post('orders/${Uri.encodeComponent(orderNumber)}/payment'),
        (j) {
          if (asBool(j['paid'])) return const AlreadyPaid();
          if (asString(j['mode']) == 'sdk') {
            return SdkPayment(gateway: asString(j['gateway']), data: asMap(j['sdk']));
          }
          return HostedPayment(
            url: asString(j['url']),
            returnPaths: asStringList(j['return_paths']),
            successPath: asString(j['success_path']),
          );
        },
      );

  /// Asks the server to confirm the payment with the gateway.
  Future<Result<bool>> verifyPayment(String orderNumber, Map<String, dynamic> params) async {
    final result = await _api.post('orders/${Uri.encodeComponent(orderNumber)}/payment/verify', params);
    return switch (result) {
      Ok(:final value) => Result.ok(asBool(value['paid'])),
      Error(:final error) when error is ApiException && error.isValidation && error.data.containsKey('paid') =>
        const Result.ok(false),
      Error(:final error) => Result.error(error),
    };
  }

  Result<T> _map<T>(Result<Map<String, dynamic>> r, T Function(Map<String, dynamic>) convert) => switch (r) {
        Ok(:final value) => Result.ok(convert(value)),
        Error(:final error) => Result.error(error),
      };
}
