import 'dart:math' as math;

import '../../utils/result.dart';
import 'api_client.dart';
import 'demo_account.dart';
import 'demo_shop.dart';

/// Offline stand-in for the Laravel `/api/v1` endpoints. It returns JSON in
/// exactly the same shape, so the whole app (parsing included) can be run
/// and tested before the backend is set up. Used when no API_BASE_URL is
/// given at build time.
class DemoApiClient extends ApiClient {
  DemoApiClient({this.latency = const Duration(milliseconds: 250), ApiCredentials? credentials})
      : credentials = credentials ?? ApiCredentials(deviceId: 'demo-device-0000');

  final Duration latency;
  final ApiCredentials credentials;
  final _account = DemoAccount();
  final _shop = DemoShop();

  @override
  Future<Result<Map<String, dynamic>>> send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    final extra = _shop.handle(method, seg, query ?? const {}, body ?? const {},
        someCards: (n) => _products.where((p) => p.regular != null).take(n).map(_card).toList(),
        cardsFor: (ids) => [for (final id in ids) ..._products.where((p) => p.id == id).map(_card)]);
    if (extra != null) return extra;
    if (method != 'GET' || _account.handles(path)) {
      return _account.handle(method, path, body ?? const {}, credentials, _priceOf);
    }
    return _get(path, query ?? const {});
  }

  /// Demo uploads: files are ignored, fields handled like a normal POST.
  @override
  Future<Result<Map<String, dynamic>>> upload(
    String path, {
    Map<String, String> fields = const {},
    List<(String field, String filePath)> files = const [],
  }) =>
      send('POST', path, body: {
        for (final e in fields.entries) e.key: int.tryParse(e.value) ?? e.value,
        'photo_count': files.length,
      });

  /// Demo prices for the checkout cart.
  ({String title, String slug, double price, double? regular, String image})? _priceOf(int productId) {
    final p = _products.where((p) => p.id == productId).firstOrNull;
    return p == null ? null : (title: p.title, slug: p.slug, price: p.price, regular: p.regular, image: _img(p.slug));
  }

  Future<Result<Map<String, dynamic>>> _get(String path, Map<String, dynamic> q) async {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();

    switch (segments) {
      case ['config']:
        return Result.ok({..._config, 'currency': _shop.configCurrency()});
      case ['home']:
        return Result.ok(_home());
      case ['categories']:
        return Result.ok(_categoriesJson());
      case ['categories', final slug]:
        final cat = _categories.where((c) => c.slug == slug).firstOrNull;
        if (cat == null) return const Result.error(ApiException('Not found.', statusCode: 404));
        return Result.ok({
          'category': {'id': cat.id, 'name': cat.name, 'slug': cat.slug, 'description': cat.description, 'image': cat.image},
          'breadcrumbs': <Object>[],
          ..._listing(q, _products.where((p) => p.categorySlug == slug).toList()),
        });
      case ['search', 'suggest']:
        final text = (q['q'] as String? ?? '').toLowerCase().trim();
        final hits = text.length < 2
            ? const <_P>[]
            : _products.where((p) => p.title.toLowerCase().contains(text) || p.brand.toLowerCase().contains(text)).take(10).toList();
        return Result.ok({'products': hits.map(_card).toList(), 'total': hits.length});
      case ['search']:
        final text = (q['q'] as String? ?? '').toLowerCase().trim();
        var items = _products
            .where((p) => text.isEmpty || p.title.toLowerCase().contains(text) || p.brand.toLowerCase().contains(text))
            .toList();
        final cat = q['category'] as String?;
        if (cat != null) items = items.where((p) => p.categorySlug == cat).toList();
        return Result.ok({'query': text, ..._listing(q, items)});
      case ['products', 'cards']:
        final ids = (q['ids'] as String? ?? '').split(',').map(int.tryParse).whereType<int>().toList();
        return Result.ok({
          'products': [
            for (final id in ids) ..._products.where((p) => p.id == id).map(_card),
          ],
        });
      case ['products', final slug]:
        final p = _products.where((p) => p.slug == slug).firstOrNull;
        if (p == null) return const Result.error(ApiException('Not found.', statusCode: 404));
        return Result.ok(_detail(p));
      default:
        return const Result.error(ApiException('Not found.', statusCode: 404));
    }
  }

  // ---- Data ----------------------------------------------------------------

  static String _img(String seed, [int w = 800, int h = 800]) => 'https://picsum.photos/seed/$seed/$w/$h';

  static String _money(double v) {
    final whole = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      final fromEnd = whole.length - i;
      buf.write(whole[i]);
      if (fromEnd > 1 && (fromEnd == 4 || (fromEnd > 4 && (fromEnd - 4) % 2 == 0))) buf.write(',');
    }
    return '₹$buf';
  }

  static final _config = {
    'site': {
      'name': 'Demo Store',
      'logo': null,
      'url': 'https://example.com',
      'emails': ['support@example.com'],
      'phones': ['+91 90000 00000'],
      'social_links': <Object>[],
    },
    'currency': {'code': 'INR', 'symbol': '₹', 'decimals': 2},
    'store': {
      'free_shipping_from': 999,
      'delivery_days': '3–5',
      'returns_enabled': true,
      'return_days': 7,
      'cod': true,
      'online_payments': ['razorpay'],
    },
    'theme': {
      'colors': {'primary': '#000000', 'on-primary': '#ffffff', 'surface': '#faf9f6'},
      'heading_font': 'Inter',
      'body_font': 'Inter',
      'heading_weight': 600,
    },
  };

  static const _categories = [
    _Cat(1, 'Clothing', 'clothing', 'Everyday essentials and statement pieces.'),
    _Cat(2, 'Footwear', 'footwear', 'Sneakers, sandals and formal shoes.'),
    _Cat(3, 'Electronics', 'electronics', 'Audio, wearables and accessories.'),
    _Cat(4, 'Home & Living', 'home-living', 'Kitchen, decor and storage.'),
    _Cat(5, 'Beauty', 'beauty', 'Skincare, haircare and fragrance.'),
    _Cat(6, 'Accessories', 'accessories', 'Bags, wallets and watches.'),
  ];

  static final List<_P> _products = () {
    const names = {
      'clothing': ['Classic Cotton Tee', 'Linen Shirt', 'Slim Fit Chinos', 'Denim Jacket', 'Oversized Hoodie', 'Kurta Set'],
      'footwear': ['Everyday Sneakers', 'Running Shoes', 'Leather Loafers', 'Slide Sandals'],
      'electronics': ['Wireless Earbuds', 'Smart Watch', 'Bluetooth Speaker', 'Power Bank 20000mAh', 'Neckband Headphones'],
      'home-living': ['Ceramic Mug Set', 'Cotton Bedsheet', 'Steel Water Bottle', 'Scented Candle', 'Storage Basket'],
      'beauty': ['Vitamin C Serum', 'Sunscreen SPF 50', 'Hair Oil', 'Lip Balm Trio'],
      'accessories': ['Leather Wallet', 'Canvas Backpack', 'Aviator Sunglasses', 'Analog Watch', 'Tote Bag'],
    };
    const brands = ['Northwind', 'Urbane', 'Kosha', 'Lumen', 'Terra'];
    final rnd = math.Random(7);
    final list = <_P>[];
    var id = 1;
    for (final entry in names.entries) {
      for (final name in entry.value) {
        final price = (rnd.nextInt(40) + 4) * 100 - 1.0;
        final discounted = rnd.nextInt(3) != 0;
        final regular = discounted ? (price * (1.2 + rnd.nextDouble() * 0.6)).roundToDouble() : null;
        list.add(_P(
          id: id,
          title: name,
          slug: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'),
          brand: brands[id % brands.length],
          categorySlug: entry.key,
          price: price,
          regular: regular,
          rating: id % 4 == 0 ? 0 : 3.6 + rnd.nextDouble() * 1.4,
          reviews: id % 4 == 0 ? 0 : rnd.nextInt(240) + 3,
          stock: id % 9 == 0 ? 0 : rnd.nextInt(30) + 1,
          hasSizes: entry.key == 'clothing' || entry.key == 'footwear',
          isNew: id % 5 == 0,
        ));
        id++;
      }
    }
    return list;
  }();

  static Map<String, dynamic> _card(_P p) {
    final discount = p.regular != null ? ((p.regular! - p.price) / p.regular! * 100).round() : null;
    return {
      'id': p.id,
      'slug': p.slug,
      'title': p.title,
      'brand': p.brand,
      'category': _categories.firstWhere((c) => c.slug == p.categorySlug).name,
      'image': {'url': _img(p.slug), 'alt': p.title, 'width': 800, 'height': 800},
      'hover_image': {'url': _img('${p.slug}-2'), 'alt': p.title, 'width': 800, 'height': 800},
      'price': p.price,
      'regular_price': p.regular,
      'price_formatted': _money(p.price),
      'regular_price_formatted': p.regular != null ? _money(p.regular!) : null,
      'discount_percentage': discount,
      'out_of_stock': p.stock <= 0,
      'low_stock': p.stock > 0 && p.stock <= 3,
      'has_variants': p.hasSizes,
      'rating': double.parse(p.rating.toStringAsFixed(1)),
      'reviews_count': p.reviews,
      'is_new': p.isNew,
      'is_bestseller': p.reviews > 150,
      'flash': false,
    };
  }

  Map<String, dynamic> _categoriesJson() => {
        'total_products': _products.length,
        'categories': [
          for (final c in _categories)
            {
              'id': c.id,
              'name': c.name,
              'slug': c.slug,
              'description': c.description,
              'image': c.image,
              'count': _products.where((p) => p.categorySlug == c.slug).length,
              'children': <Object>[],
            },
        ],
      };

  Map<String, dynamic> _listing(Map<String, dynamic> q, List<_P> source) {
    var items = source;
    final min = int.tryParse('${q['min_price'] ?? ''}');
    final max = int.tryParse('${q['max_price'] ?? ''}');
    final brands = (q['brand[]'] as List?)?.cast<String>().toSet() ?? const <String>{};
    final rating = double.tryParse('${q['min_rating'] ?? ''}');
    final sizes = (q['variants[size][]'] as List?)?.cast<String>() ?? const <String>[];
    if (min != null) items = items.where((p) => p.price >= min).toList();
    if (max != null) items = items.where((p) => p.price <= max).toList();
    if (q['in_stock'] == '1') items = items.where((p) => p.stock > 0).toList();
    if (brands.isNotEmpty) items = items.where((p) => brands.contains(p.brand.toLowerCase())).toList();
    if (rating != null) items = items.where((p) => p.rating >= rating).toList();
    if (sizes.isNotEmpty) items = items.where((p) => p.hasSizes).toList();

    final sort = q['sort'] as String? ?? 'latest';
    // Like the website: in-stock products first, then the chosen sort.
    items = [...items]..sort((a, b) {
        final stock = (b.stock > 0 ? 1 : 0) - (a.stock > 0 ? 1 : 0);
        if (stock != 0) return stock;
        return switch (sort) {
          'price_low_high' => a.price.compareTo(b.price),
          'price_high_low' => b.price.compareTo(a.price),
          'top_rated' => b.rating.compareTo(a.rating),
          'name_asc' => a.title.compareTo(b.title),
          'name_desc' => b.title.compareTo(a.title),
          'oldest' => a.id.compareTo(b.id),
          _ => b.id.compareTo(a.id),
        };
      });

    const perPage = 12;
    final page = int.tryParse('${q['page'] ?? 1}') ?? 1;
    final last = math.max(1, (items.length / perPage).ceil());
    final slice = items.skip((page - 1) * perPage).take(perPage);
    final prices = source.map((p) => p.price);

    return {
      'sort': sort,
      'sort_options': const [
        {'key': 'latest', 'label': 'Newest first'},
        {'key': 'price_low_high', 'label': 'Price: Low to High'},
        {'key': 'price_high_low', 'label': 'Price: High to Low'},
        {'key': 'top_rated', 'label': 'Top rated'},
        {'key': 'name_asc', 'label': 'Name: A → Z'},
      ],
      'filters': {
        'total': source.length,
        'price_range': {
          'min': prices.isEmpty ? 0 : prices.reduce(math.min).floor(),
          'max': prices.isEmpty ? 0 : prices.reduce(math.max).ceil(),
        },
        'ratings': [
          for (final step in [4.5, 4.0, 3.0])
            if (source.any((p) => p.rating >= step)) {'value': step, 'count': source.where((p) => p.rating >= step).length},
        ],
        'brands': [
          for (final b in {...source.map((p) => p.brand)}.toList()..sort())
            {'slug': b.toLowerCase(), 'name': b, 'count': source.where((p) => p.brand == b).length},
        ],
        'tags': <Object>[],
        'variants': [
          if (source.any((p) => p.hasSizes))
            {
              'key': 'size',
              'name': 'Size',
              'is_colour': false,
              'options': ['S', 'M', 'L', 'XL'],
              'counts': {for (final o in ['S', 'M', 'L', 'XL']) o: source.where((p) => p.hasSizes).length},
            },
        ],
        'specifications': [
          {
            'name': 'Country of origin',
            'values': [
              {'value': 'India', 'count': source.length},
            ],
          },
        ],
        'stock': {'in_stock': source.where((p) => p.stock > 0).length},
        'categories': {
          'items': [
            for (final c in _categories)
              if (source.any((p) => p.categorySlug == c.slug))
                {'name': c.name, 'slug': c.slug, 'count': source.where((p) => p.categorySlug == c.slug).length},
          ],
        },
      },
      'products': slice.map(_card).toList(),
      'pagination': {'current_page': page, 'last_page': last, 'per_page': perPage, 'total': items.length},
    };
  }

  Map<String, dynamic> _home() {
    List<Map<String, dynamic>> cards(Iterable<_P> ps) => ps.map(_card).toList();
    final trending = [for (var i = _products.length - 1; i >= 0; i -= 3) _products[i]].take(10);
    final topRated = [..._products]..sort((a, b) => b.rating.compareTo(a.rating));
    return {
      'site_name': 'Demo Store',
      'sections': [
        {
          'id': '1',
          'type': 'hero',
          'autoplay': true,
          'delay': 5500,
          'slides': [
            for (final (i, s) in [
              ('New Season Edit', 'Fresh styles for every day', 'Shop now', '/categories/clothing'),
              ('Sound, Upgraded', 'Up to 40% off audio', 'Explore', '/categories/electronics'),
              ('Home, Refreshed', 'Little things that make a home', 'Browse', '/categories/home-living'),
            ].indexed)
              {
                'id': i + 1,
                'title': s.$1,
                'subtitle': s.$2,
                'button_text': s.$3,
                'link': s.$4,
                'desktop_image': _img('hero$i', 1600, 600),
                'mobile_image': _img('hero$i', 800, 1000),
              },
          ],
        },
        {
          'id': '2',
          'type': 'categories',
          'title': 'Shop by category',
          'categories': [
            for (final c in _categories)
              {'name': c.name, 'slug': c.slug, 'image': c.image, 'count': _products.where((p) => p.categorySlug == c.slug).length},
          ],
        },
        {
          'id': '3',
          'type': 'product-collection',
          'title': 'Trending now',
          'subtitle': 'What everyone is shopping this week',
          'view_all': '/search?sort=latest',
          'products': cards(trending),
          'tabs': [
            {'key': 'clothing', 'label': 'Clothing'},
            {'key': 'electronics', 'label': 'Electronics'},
          ],
          'panels': {
            'all': trending.map((p) => p.id).toList(),
            'clothing': trending.where((p) => p.categorySlug == 'clothing').map((p) => p.id).toList(),
            'electronics': trending.where((p) => p.categorySlug == 'electronics').map((p) => p.id).toList(),
          },
        },
        {
          'id': '4',
          'type': 'trust-strip',
          'perks': [
            {'icon': 'local_shipping', 'title': 'Free delivery', 'text': 'On orders over ₹999'},
            {'icon': 'assignment_return', 'title': 'Easy returns', 'text': '7-day hassle-free returns'},
            {'icon': 'payments', 'title': 'Cash on delivery', 'text': 'Pay when your order arrives'},
            {'icon': 'verified_user', 'title': 'Secure payments', 'text': '100% protected checkout'},
          ],
        },
        {
          'id': '5',
          'type': 'price-bands',
          'title': 'Shop by budget',
          'bands': [
            {'eyebrow': 'Under', 'label': '₹999', 'url': '/search?max_price=999', 'image': {'url': _img('band1')}},
            {'eyebrow': 'Under', 'label': '₹1,999', 'url': '/search?max_price=1999', 'image': {'url': _img('band2')}},
            {'eyebrow': 'Under', 'label': '₹2,999', 'url': '/search?max_price=2999', 'image': {'url': _img('band3')}},
            {'eyebrow': 'Premium', 'label': '₹3,000+', 'url': '/search?min_price=3000', 'image': {'url': _img('band4')}},
          ],
        },
        {
          'id': '6',
          'type': 'promo-banner',
          'title': 'The Weekend Sale',
          'subtitle': 'Extra 10% off on orders above ₹1,499',
          'button_text': 'Shop the sale',
          'link': '/search?sort=price_low_high',
          'desktop_image': _img('promo', 1600, 500),
          'mobile_image': _img('promo', 800, 700),
          'position': 'left',
          'theme': 'dark',
        },
        {
          'id': '7',
          'type': 'product-collection',
          'title': 'Customer favourites',
          'subtitle': 'Top rated by shoppers like you',
          'view_all': '/search?sort=top_rated',
          'products': cards(topRated.take(10)),
          'tabs': <Object>[],
          'panels': <String, Object>{},
        },
        {
          'id': '8',
          'type': 'reviews',
          'title': 'Loved by our customers',
          'average': 4.6,
          'total': 1284,
          'reviews': [
            {'name': 'Ananya', 'rating': 5, 'comment': 'Great quality and super fast delivery. Will order again!', 'verified': true, 'product': {'title': 'Linen Shirt', 'slug': 'linen-shirt'}},
            {'name': 'Rahul', 'rating': 5, 'comment': 'The earbuds sound amazing for the price. Battery lasts all day.', 'verified': true, 'product': {'title': 'Wireless Earbuds', 'slug': 'wireless-earbuds'}},
            {'name': 'Meera', 'rating': 4, 'comment': 'Lovely mugs, exactly as pictured. Packaging was very secure.', 'verified': false, 'product': {'title': 'Ceramic Mug Set', 'slug': 'ceramic-mug-set'}},
          ],
        },
        {
          'id': '10',
          'type': 'flash-sale',
          'title': 'Flash sale',
          'subtitle': 'Extra 20% off for 48 hours',
          'ends_in': 7200,
          'products': cards(_products.where((p) => p.regular != null).take(8)),
        },
        {'id': '9', 'type': 'recently-viewed', 'title': 'Recently viewed', 'limit': 8},
      ],
    };
  }

  Map<String, dynamic> _detail(_P p) {
    final card = _card(p);
    final sizes = p.categorySlug == 'footwear' ? ['6', '7', '8', '9', '10'] : ['S', 'M', 'L', 'XL'];
    final combos = <Map<String, dynamic>>[];
    if (p.hasSizes) {
      for (final (i, _) in sizes.indexed) {
        final qty = (p.id + i) % 4 == 0 ? 0 : 5;
        combos.add({
          'id': p.id * 100 + i,
          'combination': [
            {'variant_id': p.id * 10, 'option_id': p.id * 10 + i},
          ],
          'sku': '${p.slug.toUpperCase()}-${sizes[i]}',
          'selling_price': p.price,
          'regular_price': p.regular ?? p.price,
          'selling_price_formatted': card['price_formatted'],
          'regular_price_formatted': card['regular_price_formatted'] ?? card['price_formatted'],
          'quantity': p.stock <= 0 ? 0 : qty,
          'is_available': true,
        });
      }
    }
    final firstInStock = combos.where((c) => (c['quantity'] as int) > 0).firstOrNull;
    return {
      'product': {
        'id': p.id,
        'title': p.title,
        'slug': p.slug,
        'description': '<p>The <strong>${p.title}</strong> by ${p.brand} is made to last, with carefully chosen materials and a finish you will notice every day.</p>'
            '<ul><li>Premium quality build</li><li>Designed for everyday use</li><li>Easy care</li></ul>',
        'category': card['category'],
        'video': p.id % 3 == 0 ? {'type': 'embed', 'src': 'https://www.youtube-nocookie.com/embed/demo'} : null,
        'flash_sale': p.regular != null ? {'name': 'Weekend Flash Sale', 'banner': 'Ends soon', 'ends_in': 7200} : null,
        'base_selling_price': p.price,
        'base_regular_price': p.regular ?? p.price,
        'base_selling_price_formatted': card['price_formatted'],
        'base_regular_price_formatted': card['regular_price_formatted'] ?? card['price_formatted'],
        'base_quantity': p.stock,
        'base_returns': {'allowed': true, 'label': '7-day return'},
        'base_images': [
          for (final s in ['', '-2', '-3', '-4']) {'path': _img('${p.slug}$s'), 'width': 800, 'height': 800, 'alt_text': p.title},
        ],
        'active': {
          'selling_price': p.price,
          'regular_price': p.regular ?? p.price,
          'selling_price_formatted': card['price_formatted'],
          'regular_price_formatted': card['regular_price_formatted'] ?? card['price_formatted'],
          'quantity': p.stock,
          'is_available': p.stock > 0,
        },
        'variants': p.hasSizes
            ? [
                {
                  'id': p.id * 10,
                  'name': 'Size',
                  'type': 'size',
                  'options': [
                    for (final (i, s) in sizes.indexed) {'id': p.id * 10 + i, 'name': s, 'images': <Object>[]},
                  ],
                },
              ]
            : <Object>[],
        'combinations': combos,
        'default_selection': firstInStock == null
            ? <String, int>{}
            : {'${p.id * 10}': (firstInStock['combination'] as List).first['option_id']},
        'has_variants': p.hasSizes,
      },
      'catalog': {
        'brand': {'name': p.brand, 'slug': p.brand.toLowerCase()},
        'specifications': [
          {'name': 'Brand', 'value': p.brand},
          {'name': 'Category', 'value': card['category']},
          {'name': 'Country of origin', 'value': 'India'},
        ],
        'breadcrumb': [
          {'name': card['category'], 'slug': p.categorySlug},
        ],
        'is_bestseller': card['is_bestseller'],
        'sold_this_week': p.reviews ~/ 6,
        'size_chart': p.hasSizes
            ? {
                'name': 'Size guide',
                'unit': 'inches',
                'columns': ['Size', 'Chest', 'Length'],
                'rows': [
                  ['S', '36', '27'],
                  ['M', '38', '28'],
                  ['L', '40', '29'],
                  ['XL', '42', '30'],
                ],
                'tips': ['Measure around the fullest part of your chest.'],
              }
            : null,
      },
      'review_stats': {
        'average_rating': double.parse(p.rating.toStringAsFixed(1)),
        'total_reviews': p.reviews,
        'rating_distribution': {'5': (p.reviews * .6).round(), '4': (p.reviews * .25).round(), '3': (p.reviews * .1).round(), '2': 0, '1': (p.reviews * .05).round()},
      },
      'related': _products.where((o) => o.categorySlug == p.categorySlug && o.id != p.id).take(8).map(_card).toList(),
      'bought_together': [
        for (final o in _products.where((o) => o.categorySlug != p.categorySlug && o.stock > 0).take(2))
          {'id': o.id, 'title': o.title, 'slug': o.slug, 'image': _img(o.slug), 'variant_id': null, 'price': o.price, 'price_formatted': _money(o.price), 'available': true},
      ],
      'bundles': [
        {
          'id': p.id,
          'title': 'Complete the look',
          'price': p.price + 499 - 100,
          'discount': 100,
          'in_stock': true,
          'needs_choice': false,
          'items': [
            {'product_id': p.id, 'variant_id': null, 'title': p.title, 'slug': p.slug, 'image': _img(p.slug), 'quantity': 1, 'price': p.price, 'available': true, 'needs_choice': p.hasSizes},
            {'product_id': 27, 'variant_id': null, 'title': 'Aviator Sunglasses', 'slug': 'aviator-sunglasses', 'image': _img('aviator-sunglasses'), 'quantity': 1, 'price': 499.0, 'available': true, 'needs_choice': false},
          ],
        },
      ],
      'review_config': {'enabled': true, 'require_purchase': true, 'can_review': p.id.isOdd, 'logged_in': true},
      'url': 'https://example.com/product/${p.slug}',
    };
  }
}

class _Cat {
  const _Cat(this.id, this.name, this.slug, this.description);
  final int id;
  final String name;
  final String slug;
  final String description;
  String get image => DemoApiClient._img('cat-$slug', 400, 400);
}

class _P {
  const _P({
    required this.id,
    required this.title,
    required this.slug,
    required this.brand,
    required this.categorySlug,
    required this.price,
    required this.regular,
    required this.rating,
    required this.reviews,
    required this.stock,
    required this.hasSizes,
    required this.isNew,
  });

  final int id;
  final String title;
  final String slug;
  final String brand;
  final String categorySlug;
  final double price;
  final double? regular;
  final double rating;
  final int reviews;
  final int stock;
  final bool hasSizes;
  final bool isNew;
}
