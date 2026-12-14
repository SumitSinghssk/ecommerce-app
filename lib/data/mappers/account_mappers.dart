import '../../domain/models/account.dart';
import '../../domain/models/checkout.dart';
import '../../domain/models/order.dart';
import '../../domain/models/support.dart';
import 'json.dart';

/// JSON to models for sign-in, account and checkout endpoints.
abstract final class AccountMappers {
  static Customer customer(Json c) => Customer(
        id: asInt(c['id']),
        name: asString(c['name'], 'Customer'),
        email: asStringOrNull(c['email']),
        phone: asStringOrNull(c['phone']),
        emailVerified: asBool(c['email_verified']),
        phoneVerified: asBool(c['phone_verified']),
        hasPassword: asBool(c['has_password']),
        whatsappOffers: asBool(c['whatsapp_offers']),
      );

  static LoginMethods methods(Json j) => LoginMethods(
        methods: asStringList(j['methods']).isEmpty ? const ['email'] : asStringList(j['methods']),
        primary: asString(j['primary'], 'email'),
        otpLength: asInt(j['otp_length'], 6),
        otpResendSeconds: asInt(j['otp_resend_seconds'], 30),
        askName: j['ask_name'] == null || asBool(j['ask_name']),
        askEmail: asString(j['ask_email'], 'optional'),
        googleClientId: asStringOrNull(j['google_client_id']),
      );

  static Address address(Json a) => Address(
        id: asIntOrNull(a['id']),
        label: asStringOrNull(a['label']),
        firstName: asString(a['first_name']),
        lastName: asString(a['last_name']),
        phone: asString(a['phone']),
        address: asString(a['address']),
        city: asString(a['city']),
        state: asString(a['state']),
        postalCode: asString(a['postal_code']),
        country: asString(a['country'], 'IN'),
        isDefault: asBool(a['is_default']),
      );

  static List<Address> addresses(Object? list) => asMapList(list).map(address).toList();

  static ServerCartItem cartItem(Json i) => ServerCartItem(
        productId: asInt(i['product_id']),
        variantId: asIntOrNull(i['variant_id']),
        title: asString(i['title']),
        variantName: asStringOrNull(i['variant_name']),
        image: asStringOrNull(i['image']),
        quantity: asInt(i['quantity'], 1),
        unitPrice: asDouble(i['unit_price']),
        listPrice: asDoubleOrNull(i['list_price']),
      );

  static CouponOffer offer(Json o) => CouponOffer(
        code: asString(o['code']),
        title: asString(o['title'], asString(o['code'])),
        terms: asStringOrNull(o['terms']),
        saving: asDoubleOrNull(o['saving']),
        needed: asDoubleOrNull(o['needed']),
      );

  static AppliedCoupon? appliedCoupon(Object? json) {
    final c = asMap(json);
    final code = asStringOrNull(c['code']);
    return code == null ? null : AppliedCoupon(code: code, discount: asDouble(c['discount_amount']));
  }

  static CheckoutOptions options(Json j) {
    final prefill = asMap(j['prefill']);
    final offers = asMap(j['offers']);
    final countries = <String, String>{
      for (final c in asMapList(j['countries']))
        if (asStringOrNull(c['value']) != null) asString(c['value']): asString(c['label'], asString(c['value'])),
    };
    return CheckoutOptions(
      items: asMapList(j['items']).map(cartItem).toList(),
      subtotal: asDouble(j['subtotal']),
      problems: asMapList(j['problems'])
          .map((p) => CartProblem(
                productId: asInt(p['product_id']),
                variantId: asIntOrNull(p['variant_id']),
                message: asString(p['message'], 'This item is no longer available.'),
              ))
          .toList(),
      paymentMethods: asMapList(j['payment_methods'])
          .map((m) => PaymentOption(
                key: asString(m['key']),
                title: asString(m['title'], asString(m['key'])),
                description: asString(m['short_description']),
                indiaOnly: asBool(m['india_only']),
              ))
          .where((m) => m.key.isNotEmpty)
          .toList(),
      countries: countries.isEmpty ? const {'IN': 'India'} : countries,
      defaultCountry: asString(j['default_country'], 'IN'),
      states: asStringList(j['states']),
      savedAddresses: addresses(j['saved_addresses']),
      prefillEmail: asStringOrNull(prefill['email']),
      prefillPhone: asStringOrNull(prefill['phone']),
      prefillFirstName: asStringOrNull(prefill['first_name']),
      prefillLastName: asStringOrNull(prefill['last_name']),
      offers: asMapList(offers['usable']).map(offer).toList(),
      almostOffers: asMapList(offers['almost']).map(offer).toList(),
      appliedCoupon: appliedCoupon(j['applied_coupon']),
      couponNotice: asStringOrNull(j['coupon_notice'] is Map ? asMap(j['coupon_notice'])['message'] : j['coupon_notice']),
    );
  }

  static CheckoutQuote quote(Json j) {
    final cod = asMap(j['cod']);
    final gift = j['gift'] is Map ? asMap(j['gift']) : null;
    final days = j['days'];
    return CheckoutQuote(
      available: j['available'] == null || asBool(j['available']),
      unavailableMessage: asStringOrNull(j['unavailable_message']),
      charges: asMapList(j['charges']).map((c) => Charge(asString(c['label'], 'Charge'), asDouble(c['amount']))).toList(),
      codAllowed: asBool(cod['allowed']),
      codMessage: asStringOrNull(cod['message']),
      codOtpRequired: asBool(j['cod_otp']),
      codVerified: asBool(j['cod_verified']),
      giftFee: gift == null ? null : asDouble(gift['fee']),
      freeAbove: asDoubleOrNull(j['free_above']),
      daysMin: days is List && days.isNotEmpty ? asIntOrNull(days.first) : asIntOrNull(asMap(days)['min']),
      daysMax: days is List && days.length > 1 ? asIntOrNull(days[1]) : asIntOrNull(asMap(days)['max']),
    );
  }

  static OrderSummary orderSummary(Json o) => OrderSummary(
        orderNumber: asString(o['order_number']),
        status: asString(o['status'], 'pending'),
        paymentStatus: asString(o['payment_status'], 'unpaid'),
        paymentMethod: asStringOrNull(o['payment_method']),
        total: asDouble(o['total']),
        itemsCount: asInt(o['items_count']),
        firstItem: asStringOrNull(o['first_item']),
        image: asStringOrNull(o['image']),
        createdAt: DateTime.tryParse(asString(o['created_at']))?.toLocal(),
      );

  static const _timeline = {
    'created_at': 'Order placed',
    'processing_at': 'Processing',
    'shipped_at': 'Shipped',
    'delivered_at': 'Delivered',
    'cancelled_at': 'Cancelled',
    'returned_at': 'Returned',
    'refunded_at': 'Refunded',
    'failed_at': 'Payment failed',
  };

  static OrderDetail orderDetail(Json j) {
    final o = asMap(j['order']);
    final lines = asMapList(o['items'])
        .map((i) => OrderLine(
              name: asString(i['product_name']),
              variantName: asStringOrNull(i['variant_name']),
              quantity: asInt(i['quantity'], 1),
              unitPrice: asDouble(i['unit_price']),
              totalPrice: asDouble(i['total_price']),
              slug: asStringOrNull(asMap(i['product'])['slug']),
              image: asStringOrNull(asMap(i['product'])['image']),
            ))
        .toList();
    final timeline = [
      for (final e in _timeline.entries)
        if (DateTime.tryParse(asString(o[e.key])) case final at?) OrderEvent(e.value, at.toLocal()),
    ]..sort((a, b) => a.at.compareTo(b.at));

    final returns = asMap(j['returns']);
    final returnable = asMap(returns['returnable']);
    final eligibility = asMap(returns['eligibility']);
    return OrderDetail(
      orderId: asInt(o['id']),
      currency: asStringOrNull(o['currency']),
      exchangeRate: asDouble(o['exchange_rate'], 1) <= 0 ? 1 : asDouble(o['exchange_rate'], 1),
      canCancel: asBool(j['can_cancel']),
      returns: returns.isEmpty
          ? null
          : ReturnOptions(
              orderId: asInt(o['id']),
              canRequest: asBool(returns['can_request']) && asBool(returns['any_returnable']),
              reasons: asStringList(returns['reasons']),
              exchangeReasons: asStringList(returns['exchange_reasons']),
              exchangeOptions: {
                for (final e in asMap(returns['exchange_options']).entries)
                  asInt(e.key): ExchangeOption(
                    axis: asString(asMap(e.value)['axis'], 'Size'),
                    current: asString(asMap(e.value)['current']),
                    sizes: asMapList(asMap(e.value)['sizes'])
                        .map((z) => ExchangeSize(
                              combinationId: asInt(z['combination_id']),
                              label: asString(z['label']),
                              selectable: asBool(z['selectable']),
                              note: asStringOrNull(z['note']),
                            ))
                        .toList(),
                  ),
              },
              items: [
                for (final item in asMapList(o['items']))
                  ReturnableItem(
                    orderItemId: asInt(item['id']),
                    name: asString(item['product_name']),
                    variantName: asStringOrNull(item['variant_name']),
                    maxQuantity: asInt(returnable['${item['id']}'], 0),
                    eligible: asInt(returnable['${item['id']}'], 0) > 0,
                    message: asStringOrNull(asMap(eligibility['${item['id']}'])['message']),
                  ),
              ],
            ),
      summary: orderSummary({
        ...o,
        'items_count': lines.fold<int>(0, (s, l) => s + l.quantity),
        'first_item': lines.isEmpty ? null : lines.first.name,
        'image': lines.isEmpty ? null : lines.first.image,
      }),
      lines: lines,
      subtotal: asDouble(o['subtotal']),
      discount: asDouble(o['discount']),
      couponCode: asStringOrNull(o['coupon_code']),
      charges: asMapList(o['charges']).map((c) => Charge(asString(c['label'], 'Charge'), asDouble(c['amount']))).toList(),
      shipTo: '${asString(o['first_name'])} ${asString(o['last_name'])}'.trim(),
      shipAddress: [o['address'], o['city'], '${asString(o['state'])} ${asString(o['postal_code'])}'.trim()]
          .map(asStringOrNull)
          .whereType<String>()
          .join(', '),
      phone: asStringOrNull(o['phone']),
      trackingNumber: asStringOrNull(o['tracking_number']),
      trackingUrl: asStringOrNull(o['tracking_url']),
      courier: asStringOrNull(o['shipping_courier']),
      timeline: timeline,
      statusReason: asStringOrNull(o['cancelled_reason'] ?? o['failed_reason'] ?? o['returned_reason'] ?? o['refunded_reason']),
      invoiceUrl: asStringOrNull(o['invoice_url']),
    );
  }

  static TrackedOrder trackedOrder(Json j) {
    final o = asMap(j['data']);
    final timeline = [
      for (final e in _timeline.entries)
        if (DateTime.tryParse(asString(o[e.key == 'created_at' ? 'created_at' : e.key])) case final at?) OrderEvent(e.value, at.toLocal()),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return TrackedOrder(
      orderNumber: asString(o['order_number']),
      status: asString(o['status'], 'pending'),
      statusLabel: asString(o['status_label'], asString(o['status'])),
      total: asDouble(o['total']),
      currency: asStringOrNull(o['currency']),
      exchangeRate: asDouble(o['exchange_rate'], 1) <= 0 ? 1 : asDouble(o['exchange_rate'], 1),
      paymentStatus: asStringOrNull(o['payment_status']),
      destination: asStringOrNull(o['destination']),
      courier: asStringOrNull(o['shipping_courier']),
      trackingNumber: asStringOrNull(o['tracking_number']),
      trackingUrl: asStringOrNull(o['tracking_url']),
      timeline: timeline,
      events: [
        for (final e in asMapList(o['shipment_events']))
          (status: asString(e['status']), location: asStringOrNull(e['location']), time: asStringOrNull(e['time'])),
      ],
      lines: asMapList(o['items'])
          .map((i) => OrderLine(
                name: asString(i['name']),
                variantName: asStringOrNull(i['variant']),
                quantity: asInt(i['quantity'], 1),
                unitPrice: asDouble(i['unit_price']),
                totalPrice: asDouble(i['total_price']),
                image: asStringOrNull(i['image']),
              ))
          .toList(),
    );
  }

  static PrivacyInfo privacy(Json j) => PrivacyInfo(
        canDelete: asBool(j['can_delete']),
        canExport: asBool(j['can_export']),
        graceDays: asInt(j['grace_days'], 7),
        scheduledFor: asStringOrNull(j['deletion_scheduled_for']),
        blockers: asStringList(j['blockers']),
        confirmWithPassword: asString(j['confirm_with'], 'password') == 'password',
      );
}
