import '../../utils/result.dart';
import 'api_client.dart';

typedef DemoPrice = ({String title, String slug, double price, double? regular, String image})? Function(int productId);

/// Demo versions of the sign-in, account and checkout endpoints, with the
/// same JSON as the Laravel API. Any email/password works; every OTP is
/// 123456; coupon WELCOME10 gives 10% off; online payments always succeed.
class DemoAccount {
  static const otp = '123456';

  final _addresses = <Map<String, dynamic>>[];
  final _orders = <Map<String, dynamic>>[];
  var _cart = <Map<String, dynamic>>[];
  Map<String, dynamic>? _coupon;
  Map<String, dynamic>? _customer;
  String? _pendingPhone;
  var _nextId = 1;

  bool handles(String path) =>
      const ['auth/', 'me', 'orders', 'addresses', 'checkout/'].any(path.startsWith);

  Result<Map<String, dynamic>> handle(
    String method,
    String path,
    Map<String, dynamic> body,
    ApiCredentials credentials,
    DemoPrice priceOf,
  ) {
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    final signedIn = credentials.token != null && _customer != null;
    if (!seg.first.startsWith('auth') || path == 'auth/logout') {
      if (!signedIn) return _fail('Please sign in again.', 401);
    }

    switch ((method, seg)) {
      case ('GET', ['auth', 'methods']):
        return _ok({'methods': ['email', 'otp'], 'primary': 'email', 'otp_length': 6, 'otp_resend_seconds': 30, 'ask_name': true, 'ask_email': 'optional'});
      case ('POST', ['auth', 'login']):
        if ('${body['password']}'.length < 6) return _invalid('password', 'These credentials do not match our records.');
        return _authenticated(name: 'Demo Shopper', email: '${body['email']}');
      case ('POST', ['auth', 'register']):
        _customer = null;
        return _ok({'status': 'verify_email', 'email': body['email'], 'message': 'We sent an OTP to your email. Please verify.'});
      case ('POST', ['auth', 'email', 'verify']):
        if (body['otp'] != otp) return _invalid('otp', 'Invalid or expired OTP.');
        return _authenticated(name: 'New Shopper', email: '${body['email']}');
      case ('POST', ['auth', 'email', 'resend']):
        return _ok({'status': 'verify_email', 'email': body['email'], 'message': 'We sent a new code.'});
      case ('POST', ['auth', 'password', 'forgot']):
        return _ok({'status': 'ok', 'message': 'If an account exists, we have emailed a reset link.'});
      case ('POST', ['auth', 'phone', 'send'] || ['auth', 'phone', 'resend']):
        _pendingPhone = '${body['phone'] ?? _pendingPhone}';
        return _ok({'status': 'otp_sent', 'masked_phone': '******${_pendingPhone!.substring(_pendingPhone!.length - 4)}', 'retry_in': 30, 'length': 6});
      case ('POST', ['auth', 'phone', 'verify']):
        if (body['otp'] != otp) return _invalid('otp', 'That code is not right. Check it and try again.');
        return _ok({'status': 'profile_required', 'ask_name': true, 'ask_email': 'optional'});
      case ('POST', ['auth', 'phone', 'profile']):
        if ('${body['name'] ?? ''}'.trim().isEmpty) return _invalid('name', 'Please enter your name.');
        return _authenticated(name: '${body['name']}', email: body['email'] as String?, phone: _pendingPhone);
      case ('POST', ['auth', 'logout']):
        _customer = null;
        return _ok({'message': 'Signed out.'});
      case ('GET', ['me']):
        return _ok({'customer': _customer});

      case ('GET', ['addresses']):
        return _ok({'success': true, 'data': _addresses});
      case ('POST', ['addresses']):
        final a = {...body, 'id': _nextId++, 'is_default': _addresses.isEmpty || body['is_default'] == true};
        if (a['is_default'] == true) {
          for (final x in _addresses) {
            x['is_default'] = false;
          }
        }
        _addresses.add(a);
        return _ok({'success': true, 'data': a});
      case ('PUT', ['addresses', final id]):
        final i = _addresses.indexWhere((a) => '${a['id']}' == id);
        if (i == -1) return _fail('Not found.', 404);
        _addresses[i] = {..._addresses[i], ...body, 'id': _addresses[i]['id']};
        return _ok({'success': true, 'data': _addresses[i]});
      case ('DELETE', ['addresses', final id]):
        _addresses.removeWhere((a) => '${a['id']}' == id);
        if (_addresses.isNotEmpty && !_addresses.any((a) => a['is_default'] == true)) _addresses.first['is_default'] = true;
        return _ok({'success': true});
      case ('POST', ['addresses', final id, 'default']):
        for (final a in _addresses) {
          a['is_default'] = '${a['id']}' == id;
        }
        return _ok({'success': true});

      case ('POST', ['checkout', 'cart']):
        final problems = <Map<String, dynamic>>[];
        _cart = [];
        for (final item in (body['items'] as List? ?? const [])) {
          final m = (item as Map).cast<String, dynamic>();
          final p = priceOf(m['product_id'] as int);
          if (p == null) {
            problems.add({'product_id': m['product_id'], 'message': 'This item is no longer available.'});
            continue;
          }
          _cart.add({
            'product_id': m['product_id'],
            'variant_id': m['variant_id'],
            'title': p.title,
            'slug': p.slug,
            'image': p.image,
            'quantity': m['qty'],
            'unit_price': p.price,
            'list_price': p.regular ?? p.price,
          });
        }
        return _ok({..._cartJson(), 'problems': problems});
      case ('GET', ['checkout', 'options']):
        final name = '${_customer?['name'] ?? ''}'.split(' ');
        return _ok({
          ..._cartJson(),
          'offers': {
            'usable': [
              {'code': 'WELCOME10', 'title': '10% off', 'saving': (_subtotal * .1).roundToDouble()},
            ],
            'almost': <Object>[],
          },
          'applied_coupon': _coupon,
          'payment_methods': [
            {'key': 'razorpay', 'title': 'UPI, cards & netbanking', 'short_description': 'Pay securely with Razorpay'},
            {'key': 'cod', 'title': 'Cash on delivery', 'short_description': 'Pay when your order arrives', 'india_only': true},
          ],
          'countries': [
            {'value': 'IN', 'label': 'India'},
          ],
          'default_country': 'IN',
          'states': ['Delhi', 'Karnataka', 'Maharashtra', 'Tamil Nadu', 'Uttar Pradesh', 'West Bengal'],
          'saved_addresses': _addresses,
          'prefill': {
            'email': _customer?['email'],
            'phone': _customer?['phone'],
            'first_name': name.first,
            'last_name': name.length > 1 ? name.sublist(1).join(' ') : '',
          },
        });
      case ('POST', ['checkout', 'quote']):
        final shipping = _subtotal >= 999 ? 0 : 49;
        return _ok({
          'available': true,
          'charges': [
            if (shipping > 0) {'label': 'Shipping', 'amount': shipping},
            if (body['payment_method'] == 'cod') {'label': 'COD fee', 'amount': 30},
          ],
          'gift': {'fee': 25},
          'cod': {'allowed': true},
          'cod_otp': false,
          'cod_verified': false,
          'free_above': 999,
          'days': [3, 5],
        });
      case ('POST', ['checkout', 'coupon', 'apply']):
        if ('${body['code']}'.toUpperCase() != 'WELCOME10') return _fail('This coupon code is not valid.', 422);
        _coupon = {'code': 'WELCOME10', 'discount_amount': (_subtotal * .1).roundToDouble()};
        return _ok({'success': true, 'message': 'Coupon applied.', 'coupon': _coupon});
      case ('POST', ['checkout', 'coupon', 'remove']):
        _coupon = null;
        return _ok({'success': true});
      case ('POST', ['checkout', 'order']):
        for (final f in ['first_name', 'last_name', 'phone', 'address', 'city', 'state', 'postal_code', 'email']) {
          if ('${body[f] ?? ''}'.trim().isEmpty) return _invalid(f, 'This field is required.');
        }
        final number = 'DEMO${1000 + _orders.length}';
        final cod = body['payment_method'] == 'cod';
        final charges = [
          if (_subtotal < 999) {'label': 'Shipping', 'amount': 49.0},
          if (cod) {'label': 'COD fee', 'amount': 30.0},
          if (body['gift_wrap'] == true) {'label': 'Gift wrap', 'amount': 25.0},
        ];
        final discount = (_coupon?['discount_amount'] as num?)?.toDouble() ?? 0;
        _orders.insert(0, {
          'order_number': number,
          'status': 'pending',
          'payment_status': cod ? 'unpaid' : 'pending',
          'payment_method': body['payment_method'],
          'subtotal': _subtotal,
          'discount': discount,
          'coupon_code': _coupon?['code'],
          'charges': charges,
          'total': _subtotal - discount + charges.fold<double>(0, (s, c) => s + (c['amount'] as double)),
          ...{for (final f in ['first_name', 'last_name', 'phone', 'address', 'city', 'state', 'postal_code', 'email']) f: body[f]},
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'items': [
            for (final i in _cart)
              {
                'product_name': i['title'],
                'quantity': i['quantity'],
                'unit_price': i['unit_price'],
                'total_price': (i['unit_price'] as double) * (i['quantity'] as int),
                'product': {'slug': i['slug'], 'image': i['image']},
              },
          ],
        });
        _coupon = null;
        if (cod) _cart = [];
        return _ok(cod
            ? {'success': true, 'type': 'cod', 'redirect_url': 'https://example.com/order/success/$number'}
            : {'success': true, 'type': body['payment_method'], 'verify_url': 'https://example.com/order/payment/verify/$number'});

      case ('GET', ['orders']):
        return _ok({
          'orders': [
            for (final o in _orders)
              {
                ...o,
                'items_count': (o['items'] as List).fold<int>(0, (s, i) => s + (i['quantity'] as int)),
                'first_item': (o['items'] as List).firstOrNull?['product_name'],
                'image': (o['items'] as List).firstOrNull?['product']['image'],
              },
          ],
          'pagination': {'current_page': 1, 'last_page': 1, 'total': _orders.length},
        });
      case ('GET', ['orders', final number]):
        final o = _orders.where((o) => o['order_number'] == number).firstOrNull;
        return o == null ? _fail('Not found.', 404) : _ok({'order': o, 'can_cancel': true});
      case ('POST', ['orders', final number, 'payment']):
        final o = _orders.where((o) => o['order_number'] == number).firstOrNull;
        if (o == null) return _fail('Not found.', 404);
        return _ok({'mode': 'sdk', 'gateway': o['payment_method'], 'sdk': {'demo': true}});
      case ('POST', ['orders', final number, 'payment', 'verify']):
        final o = _orders.where((o) => o['order_number'] == number).firstOrNull;
        if (o == null) return _fail('Not found.', 404);
        o['payment_status'] = 'paid';
        _cart = [];
        return _ok({'paid': true, 'payment_status': 'paid', 'order_number': number});
    }
    return _fail('Not found.', 404);
  }

  double get _subtotal => _cart.fold(0, (s, i) => s + (i['unit_price'] as double) * (i['quantity'] as int));

  Map<String, dynamic> _cartJson() => {
        'items': _cart,
        'subtotal': _subtotal,
        'count': _cart.fold<int>(0, (s, i) => s + (i['quantity'] as int)),
      };

  Result<Map<String, dynamic>> _authenticated({required String name, String? email, String? phone}) {
    _customer = {'id': 1, 'name': name, 'email': email, 'phone': phone ?? '9876543210', 'email_verified': email != null};
    return _ok({'status': 'authenticated', 'token': 'demo-token', 'customer': _customer});
  }

  static Result<Map<String, dynamic>> _ok(Map<String, dynamic> json) => Result.ok(json);

  static Result<Map<String, dynamic>> _fail(String message, int status) =>
      Result.error(ApiException(message, statusCode: status, data: {'message': message}));

  static Result<Map<String, dynamic>> _invalid(String field, String message) => Result.error(
        ApiException(message, statusCode: 422, fieldErrors: {field: message}, data: {'message': message}),
      );
}
