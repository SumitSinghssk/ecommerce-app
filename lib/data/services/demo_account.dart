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
  final _wishlist = <int>[];
  final _tickets = <Map<String, dynamic>>[];
  final _returns = <Map<String, dynamic>>[];
  String? _pendingEmail;
  String? _deletionScheduled;

  bool handles(String path) =>
      const ['auth/', 'me', 'orders', 'addresses', 'checkout/', 'cart', 'wishlist', 'referral', 'returns', 'tickets', 'reviews', 'track-order', 'bulk-orders', 'push/']
          .any(path.startsWith);

  Result<Map<String, dynamic>> handle(
    String method,
    String path,
    Map<String, dynamic> body,
    ApiCredentials credentials,
    DemoPrice priceOf,
  ) {
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    final signedIn = credentials.token != null && _customer != null;
    // Like the website: checkout, single orders, tracking, bulk orders and
    // push work without an account.
    final open = seg.first == 'auth' ||
        seg.first == 'checkout' ||
        (seg.first == 'orders' && seg.length > 1) ||
        const ['track-order', 'bulk-orders', 'push'].contains(seg.first);
    if ((!open || path == 'auth/logout') && !signedIn) return _fail('Please sign in again.', 401);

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
      case ('PUT', ['me']):
        if ('${body['name'] ?? ''}'.trim().isEmpty) return _invalid('name', 'The name field is required.');
        _customer = {..._customer!, 'name': body['name'], if (body['whatsapp_offers'] != null) 'whatsapp_offers': body['whatsapp_offers']};
        return _ok({'message': 'Profile updated.', 'customer': _customer});
      case ('PUT', ['me', 'password']):
        if ('${body['password']}'.length < 8) return _invalid('password', 'The password must be at least 8 characters.');
        if (body['current_password'] == 'wrong') return _invalid('current_password', 'Your current password is not correct.');
        return _ok({'message': 'Password updated.'});
      case ('POST', ['me', 'email']):
        if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch('${body['email']}')) return _invalid('email', 'Enter a valid email address.');
        _pendingEmail = '${body['email']}';
        return _ok({'message': 'We sent a 6-digit code to $_pendingEmail.', 'status': 'code_sent'});
      case ('POST', ['me', 'email', 'verify']):
        if (body['otp'] != otp || _pendingEmail == null) return _invalid('otp', 'That code is wrong or has expired.');
        _customer = {..._customer!, 'email': _pendingEmail, 'email_verified': true};
        return _ok({'message': 'Email verified.', 'customer': _customer});
      case ('POST', ['me', 'phone']):
        if ('${body['phone']}'.replaceAll(RegExp(r'\D'), '').length < 10) return _invalid('phone', 'Enter a valid mobile number.');
        _pendingPhone = '${body['phone']}';
        return _ok({'message': 'Enter the code we sent to your new number.', 'status': 'code_sent', 'length': 6});
      case ('POST', ['me', 'phone', 'verify']):
        if (body['otp'] != otp) return _invalid('otp', 'That code is not right. Check it and try again.');
        _customer = {..._customer!, 'phone': _pendingPhone, 'phone_verified': true};
        return _ok({'message': 'Phone number verified.', 'customer': _customer});
      case ('GET', ['me', 'privacy']):
        return _ok({
          'can_delete': true,
          'can_export': true,
          'grace_days': 7,
          'deletion_scheduled_for': _deletionScheduled,
          'blockers': [
            for (final o in _orders)
              if (o['status'] == 'pending') 'Order ${o['order_number']} is still in progress.',
          ],
          'confirm_with': 'password',
        });
      case ('POST', ['me', 'delete']):
        if ('${body['password'] ?? ''}'.length < 6) return _invalid('password', 'Your password is not correct.');
        _deletionScheduled = '2026-12-21';
        return _ok({'message': 'Your account will be deleted on 21 Dec 2026.'});
      case ('POST', ['me', 'delete', 'cancel']):
        _deletionScheduled = null;
        return _ok({'message': 'Your account will not be deleted.'});
      case ('POST', ['me', 'export']):
        return _ok({'url': 'https://example.com/api/v1/export/1?signature=demo'});
      case ('POST', ['track-order']):
        final o = _orders.where((o) => o['order_number'] == body['order_id']).firstOrNull;
        // Like the website: +91 98765 43210 matches 9876543210.
        String digits(String v) {
          final d = v.replaceAll(RegExp(r'\D'), '');
          return d.length > 10 ? d.substring(d.length - 10) : d;
        }
        if (o == null || digits('${o['phone']}') != digits('${body['phone']}')) {
          return _fail('Order not found. Please check your Order ID and phone number.', 404);
        }
        return _ok({
          'success': true,
          'data': {
            ...o,
            'status_label': '${o['status']}'[0].toUpperCase() + '${o['status']}'.substring(1),
            'destination': '${o['city']}, ${o['state']}',
            'items': [
              for (final i in o['items'] as List)
                {'name': i['product_name'], 'quantity': i['quantity'], 'unit_price': i['unit_price'], 'total_price': i['total_price'], 'image': i['product']['image']},
            ],
          },
        });
      case ('POST', ['bulk-orders']):
        for (final f in ['name', 'email', 'phone', 'requirements']) {
          if ('${body[f] ?? ''}'.trim().isEmpty) return _invalid(f, 'This field is required.');
        }
        return _ok({'message': 'Your bulk order request has been submitted successfully!'});
      case ('GET', ['push', 'config']):
        return _ok({'enabled': false, 'topics': ['orders', 'stock', 'price_drop', 'offers']});

      case ('GET', ['referral']):
        return _ok({
          'enabled': true,
          'headline': 'Give ₹100, get ₹100',
          'friend_reward': 'Your friend gets ₹100 off their first order',
          'your_reward': 'You get ₹100 off when they order',
          'can_share': true,
          'orders_needed': 1,
          'code': 'ASHA100',
          'link': 'https://example.com/r/ASHA100',
          'share_message': 'Shop at Demo Store and get ₹100 off: https://example.com/r/ASHA100',
          'summary': {'joined': 2, 'ordered': 1, 'rewarded': 1, 'coupons': [{'code': 'THANKS100', 'title': '₹100 off', 'used': false, 'expired': false}]},
        });

      // ---- Account cart and wishlist ----
      case ('GET', ['cart']):
        return _ok(_cartJson());
      case ('POST', ['cart', 'merge']):
        for (final item in (body['items'] as List? ?? const [])) {
          _addToCart((item as Map).cast<String, dynamic>(), priceOf);
        }
        return _ok(_cartJson());
      case ('POST', ['cart']):
        _addToCart(body, priceOf);
        return _ok(_cartJson());
      case ('PUT', ['cart', final id]):
        final row = _cart.where((c) => '${c['id']}' == id).firstOrNull;
        if (row == null) return _fail('Not found.', 404);
        row['quantity'] = body['qty'];
        return _ok(_cartJson());
      case ('DELETE', ['cart', final id]):
        _cart.removeWhere((c) => '${c['id']}' == id);
        return _ok(_cartJson());
      case ('GET', ['wishlist']):
        return _ok({'product_ids': _wishlist});
      case ('POST', ['wishlist', 'merge']):
        for (final id in (body['product_ids'] as List? ?? const []).cast<int>()) {
          if (!_wishlist.contains(id)) _wishlist.add(id);
        }
        return _ok({'product_ids': _wishlist});
      case ('POST', ['wishlist', final id]):
        if (!_wishlist.contains(int.parse(id))) _wishlist.insert(0, int.parse(id));
        return _ok({'product_ids': _wishlist});
      case ('DELETE', ['wishlist', final id]):
        _wishlist.remove(int.parse(id));
        return _ok({'product_ids': _wishlist});

      // ---- Reviews, returns, tickets ----
      case ('POST', ['reviews']):
        if ('${body['comment'] ?? ''}'.trim().length < 10) return _invalid('comment', 'The comment field must be at least 10 characters.');
        return _ok({'success': true, 'message': 'Thanks! Your review will appear once it has been approved.'});
      case ('GET', ['returns']):
        return _ok({'success': true, 'data': _returns});
      case ('POST', ['returns']):
        final order = _orders.where((o) => o['id'] == body['order_id']).firstOrNull;
        if (order == null) return _fail('Order not found.', 404);
        final rma = 'RMA${1000 + _returns.length}';
        final exchange = body['type'] == 'exchange';
        _returns.insert(0, {
          'rma_number': rma,
          'type': exchange ? 'exchange' : 'return',
          if (exchange)
            'exchange': {
              'steps': [
                {'label': 'Requested', 'done': true},
                {'label': 'Approved', 'done': false},
                {'label': 'New size shipped', 'done': false},
              ],
            },
          'order_number': order['order_number'],
          'status': 'requested',
          'status_label': 'Requested',
          'reason': body['reason'],
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'items': [
            for (final i in (body['items'] as List))
              {'product_name': (order['items'] as List).firstWhere((x) => x['id'] == i['order_item_id'])['product_name'], 'quantity': i['quantity']},
          ],
        });
        return Result.ok({
          'success': true,
          'message': exchange ? 'Exchange request submitted. Your new size is on hold for you.' : 'Return requested. We will email you the next steps.',
          'data': {'rma_number': rma},
        });
      case ('GET', ['tickets']):
        return _ok({'success': true, 'data': {'data': _tickets}});
      case ('POST', ['tickets']):
        if ('${body['subject'] ?? ''}'.trim().isEmpty) return _invalid('subject', 'The subject field is required.');
        final t = {
          'ticket_number': 'TCK-${1000 + _tickets.length}',
          'subject': body['subject'],
          'message': body['message'],
          'priority': body['priority'],
          'status': 'open',
          'status_label': 'Open',
          'replies_count': 0,
          'updated_at_formatted': 'Just now',
          'chats': <Map<String, dynamic>>[
            {'message': body['message'], 'is_customer': true, 'sender_name': 'You', 'created_at': 'Just now', 'images': <Object>[]},
          ],
        };
        _tickets.insert(0, t);
        return Result.ok({'message': 'Ticket created.', 'data': t});
      case ('GET', ['tickets', final number]):
        final t = _tickets.where((t) => t['ticket_number'] == number).firstOrNull;
        return t == null ? _fail('Not found.', 404) : _ok({'success': true, 'data': t});
      case ('GET', ['tickets', final number, 'chats']):
        final t = _tickets.where((t) => t['ticket_number'] == number).firstOrNull;
        return t == null ? _fail('Not found.', 404) : _ok({'success': true, 'data': t['chats'], 'ticket_status': t['status']});
      case ('POST', ['tickets', final number, 'reply']):
        final t = _tickets.where((t) => t['ticket_number'] == number).firstOrNull;
        if (t == null) return _fail('Not found.', 404);
        (t['chats'] as List).add({'message': body['message'], 'is_customer': true, 'sender_name': 'You', 'created_at': 'Just now', 'images': <Object>[]});
        (t['chats'] as List).add({'message': 'Thanks, our team will get back to you shortly.', 'is_customer': false, 'sender_name': 'Support', 'created_at': 'Just now', 'images': <Object>[]});
        t['replies_count'] = (t['replies_count'] as int) + 2;
        return _ok({'success': true, 'message': 'Reply sent successfully'});
      case ('POST', ['tickets', final number, 'close']):
        final t = _tickets.where((t) => t['ticket_number'] == number).firstOrNull;
        if (t == null) return _fail('Not found.', 404);
        t['status'] = 'closed';
        t['status_label'] = 'Closed';
        return _ok({'message': 'Ticket closed.', 'data': t});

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
            'id': 'c${_nextId++}',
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
        final orderId = 500 + _orders.length;
        _orders.insert(0, {
          'id': orderId,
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
            for (final (n, i) in _cart.indexed)
              {
                'id': orderId * 10 + n,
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
        if (o == null) return _fail('Not found.', 404);
        final delivered = o['status'] == 'delivered';
        return _ok({
          'order': o,
          'can_cancel': o['status'] == 'pending' && o['payment_status'] != 'pending',
          'returns': {
            'reasons': ['Damaged or defective item', 'Wrong item received', 'Size or fit issue', 'No longer needed', 'Other'],
            'returnable': {for (final i in o['items'] as List) '${i['id']}': delivered ? i['quantity'] : 0},
            'eligibility': {for (final i in o['items'] as List) '${i['id']}': {'message': delivered ? null : 'Returns open once the order is delivered.'}},
            'any_returnable': delivered,
            'can_request': signedIn,
            'exchange_reasons': ['Too small', 'Too big', 'Fit is not right', 'Other'],
            'exchange_options': {
              if (delivered)
                for (final i in o['items'] as List)
                  '${i['id']}': {
                    'axis': 'Size',
                    'current': 'M',
                    'sizes': [
                      {'combination_id': 9001, 'label': 'L', 'selectable': true, 'note': null},
                      {'combination_id': 9002, 'label': 'XL', 'selectable': false, 'note': 'Sold out'},
                    ],
                    'any_selectable': true,
                  },
            },
          },
        });
      case ('POST', ['orders', final number, 'cancel']):
        final o = _orders.where((o) => o['order_number'] == number).firstOrNull;
        if (o == null) return _fail('Not found.', 404);
        if (o['status'] != 'pending') return _fail('This order can no longer be cancelled.', 422);
        o['status'] = 'cancelled';
        o['cancelled_at'] = DateTime.now().toUtc().toIso8601String();
        return _ok({'success': true, 'message': 'Order cancelled successfully.'});
      case ('POST', ['orders', final number, 'deliver']):
        // Demo-only helper used by tests to make an order returnable.
        final o = _orders.where((o) => o['order_number'] == number).firstOrNull;
        o?['status'] = 'delivered';
        o?['delivered_at'] = DateTime.now().toUtc().toIso8601String();
        return _ok({'ok': true});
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

  void _addToCart(Map<String, dynamic> m, DemoPrice priceOf) {
    final p = priceOf(m['product_id'] as int);
    if (p == null) return;
    final existing = _cart.where((c) => c['product_id'] == m['product_id'] && c['variant_id'] == m['variant_id']).firstOrNull;
    final qty = (m['qty'] as int?) ?? 1;
    if (existing != null) {
      existing['quantity'] = ((existing['quantity'] as int) + qty).clamp(1, 10);
      return;
    }
    _cart.add({
      'id': 'c${_nextId++}',
      'product_id': m['product_id'],
      'variant_id': m['variant_id'],
      'title': p.title,
      'slug': p.slug,
      'image': p.image,
      'quantity': qty,
      'unit_price': p.price,
      'list_price': p.regular ?? p.price,
    });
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
