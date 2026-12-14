import '../../utils/result.dart';

/// Demo versions of the public extras (currency, flash sale, compare,
/// PIN code check, stock alerts, reviews), same JSON as the Laravel API.
class DemoShop {
  String currency = 'INR';
  final _alerts = <int>{};

  static const _rates = {'INR': 1.0, 'USD': 0.012};

  double get rate => _rates[currency] ?? 1;

  Map<String, dynamic> configCurrency() => {
        'code': currency,
        'symbol': currency == 'USD' ? r'$' : '₹',
        'decimals': 2,
        'rate': rate,
        'base': 'INR',
        'switchable': true,
      };

  Result<Map<String, dynamic>>? handle(
    String method,
    List<String> seg,
    Map<String, dynamic> query,
    Map<String, dynamic> body, {
    required List<Map<String, dynamic>> Function(int count) someCards,
    required List<Map<String, dynamic>> Function(List<int> ids) cardsFor,
  }) {
    switch ((method, seg)) {
      case ('GET', ['currencies']):
        return Result.ok({
          'current': currency,
          'currencies': [
            {'code': 'INR', 'name': 'Indian Rupee', 'symbol': '₹', 'decimals': 2},
            {'code': 'USD', 'name': 'US Dollar', 'symbol': r'$', 'decimals': 2},
          ],
        });
      case ('POST', ['currency']):
        currency = '${body['currency']}'.toUpperCase();
        return Result.ok({'currency': configCurrency()});
      case ('GET', ['flash-sale']):
        return Result.ok({
          'live': true,
          'name': 'Weekend Flash Sale',
          'banner': 'Extra 20% off for 48 hours',
          'ends_in': 7200,
          'products': someCards(8),
          'pagination': {'current_page': 1, 'last_page': 1, 'total': 8},
        });
      case ('GET', ['compare']):
        final ids = '${query['ids'] ?? ''}'.split(',').map(int.tryParse).whereType<int>().take(4).toList();
        final cards = cardsFor(ids);
        return Result.ok({
          'max': 4,
          'products': cards,
          'rows': [
            {'label': 'Price', 'values': [for (final c in cards) c['price_formatted']], 'differs': true},
            {'label': 'Rating', 'values': [for (final c in cards) '${c['rating']} ★'], 'differs': true},
            {'label': 'Availability', 'values': [for (final c in cards) c['out_of_stock'] == true ? 'Out of stock' : 'In stock'], 'differs': false},
            {'label': 'Brand', 'values': [for (final c in cards) c['brand']], 'differs': true},
          ],
        });
      case ('GET', ['compare', _]):
        return Result.ok({'allowed': true, 'max': 4});
      case ('GET', ['delivery-check']):
        final pin = '${query['pincode']}';
        if (!RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) {
          return Result.error(const ApiException('Enter a valid 6-digit PIN code.', statusCode: 422, fieldErrors: {'pincode': 'Enter a valid 6-digit PIN code.'}));
        }
        if (pin.startsWith('9')) return Result.ok({'serviceable': false, 'message': "Sorry, we don't deliver to $pin yet."});
        return Result.ok({
          'serviceable': true,
          'pincode': pin,
          'place': 'Bengaluru, Karnataka',
          'delivery': 'Delivery in 3–5 days',
          'cod': true,
          'shipping': 'Free delivery',
        });
      case ('POST', ['stock-alerts']):
        final id = body['product_id'] as int? ?? 0;
        final already = !_alerts.add(id);
        return Result.ok({
          'success': true,
          'message': already ? "You're already on the list for this item." : "We'll email you when it's back in stock.",
        });
      case ('GET', ['products', final id, 'reviews']):
        final page = int.tryParse('${query['page'] ?? 1}') ?? 1;
        const names = ['Ananya S.', 'Rahul K.', 'Meera P.', 'Vikram R.', 'Sana M.'];
        return Result.ok({
          'success': true,
          'data': {
            'reviews': {
              'current_page': page,
              'last_page': 2,
              'total': 15,
              'data': [
                for (var i = 0; i < (page == 1 ? 10 : 5); i++)
                  {
                    'id': int.parse(id) * 100 + i + page * 10,
                    'rating': 5 - (i % 3),
                    'comment': 'Really happy with this purchase. Good quality and quick delivery. (${page * 10 + i})',
                    'author': names[i % names.length],
                    'verified': i.isEven,
                    'date': 'Dec ${i + 1}, 2026',
                    'images': <Object>[],
                  },
              ],
            },
          },
        });
    }
    return null;
  }
}
