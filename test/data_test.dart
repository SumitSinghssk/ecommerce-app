import 'package:ecommerce_app/data/repositories/cart_repository.dart';
import 'package:ecommerce_app/data/repositories/saved_products_repository.dart';
import 'package:ecommerce_app/data/repositories/store_repository.dart';
import 'package:ecommerce_app/data/services/demo_api_client.dart';
import 'package:ecommerce_app/data/services/local_store.dart';
import 'package:ecommerce_app/domain/models/cart_item.dart';
import 'package:ecommerce_app/domain/models/catalog.dart';
import 'package:ecommerce_app/domain/models/home_section.dart';
import 'package:ecommerce_app/routing/link_resolver.dart';
import 'package:ecommerce_app/routing/routes.dart';
import 'package:ecommerce_app/utils/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

T ok<T>(Result<T> r) => switch (r) {
      Ok(:final value) => value,
      Error(:final error) => throw error,
    };

void main() {
  late StoreRepository store;

  setUp(() => store = StoreRepository(api: DemoApiClient(latency: Duration.zero)));

  group('StoreRepository + mappers', () {
    test('parses config, theme and store facts', () async {
      final config = ok(await store.loadConfig());
      expect(config.currencySymbol, '₹');
      expect(config.facts.freeShippingFrom, 999);
      expect(config.theme.colors['primary'], '#000000');
      // Slots the backend didn't send fall back to the website defaults.
      expect(config.theme.colors['error'], isNotNull);
    });

    test('parses every home section type in order', () async {
      final sections = ok(await store.home());
      expect(sections.first, isA<HeroSection>());
      expect(sections.whereType<ProductCollectionSection>(), hasLength(2));
      final trending = sections.whereType<ProductCollectionSection>().first;
      expect(trending.tabs.map((t) => t.key), ['clothing', 'electronics']);
      expect(trending.productsFor('clothing'), isNotEmpty);
      expect(trending.productsFor('clothing').every((p) => p.category == 'Clothing'), isTrue);
    });

    test('listing applies filters, sort and pagination', () async {
      final page = ok(await store.listing(query: const ListingQuery(sort: 'price_low_high', maxPrice: 2000)));
      expect(page.products, isNotEmpty);
      expect(page.products.every((p) => p.price <= 2000), isTrue);
      // In-stock first (as on the website), each group sorted by price.
      final prices = page.products.where((p) => !p.outOfStock).map((p) => p.price).toList();
      expect(prices, [...prices]..sort());
      expect(page.facets.brands, isNotEmpty);
    });

    test('product detail with variants resolves combinations', () async {
      final p = ok(await store.product('classic-cotton-tee'));
      expect(p.variants.single.name, 'Size');
      expect(p.combinations, isNotEmpty);
      final combo = p.combinationFor(p.defaultSelection);
      expect(combo, isNotNull);
      expect(combo!.inStock, isTrue);
    });

    test('unknown product is a 404', () async {
      final r = await store.product('nope');
      expect(r, isA<Error<Object>>());
      expect(((r as Error).error as ApiException).isNotFound, isTrue);
    });
  });

  group('ListingQuery', () {
    test('round-trips through website URLs', () {
      final q = ListingQuery.fromUri(Uri.parse('https://x.com/search?sort=top_rated&min_price=500&brand[]=a&brand[]=b&in_stock=1'));
      expect(q.sort, 'top_rated');
      expect(q.minPrice, 500);
      expect(q.brands, {'a', 'b'});
      expect(q.inStock, isTrue);
      expect(q.activeFilterCount, 4);
      expect(q.toQueryParameters()['brand[]'], containsAll(['a', 'b']));
    });
  });

  group('LinkResolver', () {
    const site = 'https://shop.example.com';
    test('maps website links to app routes', () {
      expect(LinkResolver.routeFor('/categories/shoes', siteUrl: site), Routes.category('shoes'));
      expect(LinkResolver.routeFor('$site/product/red-tee', siteUrl: site), Routes.product('red-tee'));
      expect(LinkResolver.routeFor('/search?sort=latest', siteUrl: site), startsWith(Routes.products));
    });
    test('leaves other sites and unknown pages to the browser', () {
      expect(LinkResolver.routeFor('https://instagram.com/x', siteUrl: site), isNull);
      expect(LinkResolver.routeFor('/blogs/hello', siteUrl: site), isNull);
    });
  });

  group('CartRepository', () {
    late LocalStore local;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      local = await LocalStore.open();
    });

    CartItem item({int id = 1, int? variant, int qty = 1}) =>
        CartItem(productId: id, variantId: variant, slug: 's$id', title: 'P$id', unitPrice: 100, regularPrice: 150, quantity: qty);

    test('merges the same variant, keeps different variants apart, caps quantity', () {
      final cart = CartRepository(store: local)
        ..add(item())
        ..add(item(qty: 2))
        ..add(item(variant: 7))
        ..add(item(id: 2, qty: 50));
      expect(cart.items, hasLength(3));
      expect(cart.quantityOf(1), 4);
      expect(cart.quantityOf(2), CartRepository.maxQuantity);
      expect(cart.subtotal, (4 + 10) * 100);
      expect(cart.savings, (4 + 10) * 50);
    });

    test('persists across restarts', () {
      CartRepository(store: local).add(item(qty: 3));
      final reopened = CartRepository(store: local);
      expect(reopened.count, 3);
      reopened.setQuantity(reopened.items.single.key, 0);
      expect(CartRepository(store: local).isEmpty, isTrue);
    });

    test('wishlist toggles and keeps newest first', () {
      final w = WishlistRepository(store: local);
      expect(w.toggle(1), isTrue);
      w.add(2);
      expect(w.ids, [2, 1]);
      expect(w.toggle(1), isFalse);
      expect(WishlistRepository(store: local).ids, [2]);
    });
  });
}
