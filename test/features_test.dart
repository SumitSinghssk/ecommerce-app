import 'package:ecommerce_app/data/repositories/account_repository.dart';
import 'package:ecommerce_app/data/repositories/auth_repository.dart';
import 'package:ecommerce_app/data/repositories/cart_repository.dart';
import 'package:ecommerce_app/data/repositories/checkout_repository.dart';
import 'package:ecommerce_app/data/repositories/saved_products_repository.dart';
import 'package:ecommerce_app/data/repositories/shop_repository.dart';
import 'package:ecommerce_app/data/repositories/store_repository.dart';
import 'package:ecommerce_app/data/services/api_client.dart';
import 'package:ecommerce_app/data/services/demo_api_client.dart';
import 'package:ecommerce_app/data/services/local_store.dart';
import 'package:ecommerce_app/data/services/token_store.dart';
import 'package:ecommerce_app/domain/models/account.dart';
import 'package:ecommerce_app/domain/models/cart_item.dart';
import 'package:ecommerce_app/domain/models/catalog.dart';
import 'package:ecommerce_app/ui/core/theme.dart';
import 'package:ecommerce_app/utils/result.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:ecommerce_app/routing/routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive_test.dart' show demoApp;

T ok<T>(Result<T> r) => switch (r) {
      Ok(:final value) => value,
      Error(:final error) => throw error,
    };

/// A signed-in demo backend.
Future<(DemoApiClient, ApiCredentials)> signedIn() async {
  final credentials = ApiCredentials(deviceId: 'features-test-device');
  final api = DemoApiClient(latency: Duration.zero, credentials: credentials);
  await AuthRepository(api: api, credentials: credentials, tokens: MemoryTokenStore()).login('a@b.com', 'secret123');
  return (api, credentials);
}

const _address = Address(
  firstName: 'Asha',
  lastName: 'Rao',
  phone: '9876543210',
  address: '12 MG Road',
  city: 'Bengaluru',
  state: 'Karnataka',
  postalCode: '560001',
);

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('Listing filters', () {
    test('sends size/colour and specification filters the way the website reads them', () {
      final q = const ListingQuery().copyWith(
        rating: () => '4',
        variants: ListingQuery.toggle(const {}, 'size', 'M', true),
        specs: ListingQuery.toggle(const {}, 'Material', 'Cotton', true),
      );
      final params = q.toQueryParameters();
      expect(params['min_rating'], '4');
      expect(params['variants[size][]'], ['M']);
      expect(params['spec[Material][]'], ['Cotton']);
      expect(q.activeFilterCount, 3);

      final back = ListingQuery.fromUri(Uri(path: '/search', queryParameters: params));
      expect(back, q);
      expect(ListingQuery.toggle(q.variants, 'size', 'M', false), isEmpty);
    });

    test('variant facets come through from the API', () async {
      final store = StoreRepository(api: DemoApiClient(latency: Duration.zero));
      final page = ok(await store.listing(categorySlug: 'clothing', query: const ListingQuery()));
      expect(page.facets.variants.single.label, 'Size');
      expect(page.facets.variants.single.values.map((v) => v.value), containsAll(['S', 'M']));
    });
  });

  group('Cart and wishlist sync with the account', () {
    late LocalStore local;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      local = await LocalStore.open();
    });

    test('guest cart is merged into the account on sign-in and kept after sign-out', () async {
      final (api, _) = await signedIn();
      final cart = CartRepository(store: local, api: api)
        ..add(const CartItem(productId: 1, slug: 's', title: 'Classic Cotton Tee', unitPrice: 1, quantity: 2));
      expect(cart.items.single.serverId, isNull);

      await cart.connectAccount();
      expect(cart.items.single.serverId, isNotNull);
      expect(cart.items.single.quantity, 2);

      // Changes now go to the account cart.
      cart.setQuantity(cart.items.single.key, 3);
      await Future<void>.delayed(Duration.zero);
      final server = ok(await api.get('cart'));
      expect((server['items'] as List).single['quantity'], 3);

      // Reconnecting (app restart) doesn't add the same items again.
      await cart.connectAccount();
      expect(cart.count, 3);

      cart.disconnectAccount();
      expect(cart.items.single.serverId, isNull);
      expect(cart.count, 3);
    });

    test('wishlist is merged into the account and follows add/remove', () async {
      final (api, _) = await signedIn();
      final wishlist = WishlistRepository(store: local, api: api)..add(5);
      await wishlist.connectAccount();
      wishlist.add(7);
      wishlist.remove(5);
      await Future<void>.delayed(Duration.zero);
      expect(ok(await api.get('wishlist'))['product_ids'], [7]);
    });
  });

  group('Shop extras', () {
    final shop = ShopRepository(api: DemoApiClient(latency: Duration.zero));

    test('PIN code delivery check', () async {
      expect(ok(await shop.deliveryCheck(pincode: '560038', productId: 1)).serviceable, isTrue);
      expect(ok(await shop.deliveryCheck(pincode: '900001', productId: 1)).serviceable, isFalse);
      expect(await shop.deliveryCheck(pincode: '12', productId: 1), isA<Error<Object>>());
    });

    test('flash sale, compare, reviews and stock alerts', () async {
      final sale = ok(await shop.flashSale());
      expect(sale.live, isTrue);
      expect(sale.endsIn, const Duration(hours: 2));
      expect(sale.products, isNotEmpty);

      final table = ok(await shop.compare([1, 2]));
      expect(table.products, hasLength(2));
      expect(table.rows.first.label, 'Price');

      final reviews = ok(await shop.reviews(1));
      expect(reviews.reviews, hasLength(10));
      expect(reviews.hasMore, isTrue);

      expect(ok(await shop.notifyWhenInStock(productId: 9, email: 'a@b.com')), contains('email'));
      expect(ok(await shop.notifyWhenInStock(productId: 9, email: 'a@b.com')), contains('already'));
    });

    test('switching currency changes the rate in the store config', () async {
      final api = DemoApiClient(latency: Duration.zero);
      final store = StoreRepository(api: api);
      expect(ok(await store.loadConfig()).currencyRate, 1);
      await ShopRepository(api: api).setCurrency('USD');
      await store.refreshAll();
      expect(store.config.currencyCode, 'USD');
      expect(store.config.currencyRate, closeTo(0.012, 1e-9));
      expect(store.version.value, 1);
    });
  });

  group('Account extras', () {
    test('profile, password, referral and tickets', () async {
      final (api, _) = await signedIn();
      final account = AccountRepository(api: api);

      expect(ok(await account.updateProfile(name: 'Asha R', whatsappOffers: true)), 'Profile updated.');
      final weak = await account.changePassword(current: 'x', password: 'short');
      expect(((weak as Error).error as ApiException).fieldErrors['password'], isNotNull);

      final referral = ok(await account.referral());
      expect(referral.canShare, isTrue);
      expect(referral.link, contains('/r/'));

      final ticket = ok(await account.createTicket(subject: 'Late order', message: 'Where is my order?'));
      await account.replyToTicket(ticket.number, 'Any update?');
      final chat = ok(await account.ticketMessages(ticket.number, siteUrl: 'https://example.com'));
      expect(chat.map((m) => m.message), containsAll(['Where is my order?', 'Any update?']));
      await account.closeTicket(ticket.number);
      expect(ok(await account.ticket(ticket.number)).isOpen, isFalse);
    });

    test('cancel an order, and return items once delivered', () async {
      final (api, _) = await signedIn();
      final account = AccountRepository(api: api);
      final checkout = CheckoutRepository(api: api);

      Future<String> place() async {
        await checkout.start([const CartItem(productId: 2, slug: 's', title: 'T', unitPrice: 1, quantity: 1)]);
        return ok(await checkout.placeOrder(address: _address, email: 'a@b.com', paymentMethod: 'cod')).orderNumber;
      }

      final first = await place();
      expect(ok(await account.order(first)).canCancel, isTrue);
      await account.cancelOrder(first);
      expect(ok(await account.order(first)).summary.status, 'cancelled');
      expect(await account.cancelOrder(first), isA<Error<String>>());

      final second = await place();
      expect(ok(await account.order(second)).returns!.canRequest, isFalse);
      await api.post('orders/$second/deliver');
      final detail = ok(await account.order(second));
      expect(detail.returns!.canRequest, isTrue);
      final item = detail.returns!.items.single;
      await account.requestReturn(orderId: detail.orderId, reason: 'Size or fit issue', quantities: {item.orderItemId: 1});
      expect(ok(await account.returns()).single.orderNumber, second);
    });
  });

  // ---- Screens on phone and tablet -------------------------------------------

  for (final MapEntry(key: name, value: size) in {'phone': const Size(390, 844), 'tablet': const Size(1194, 834)}.entries) {
    testWidgets('product page extras, suggestions and compare on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(demoApp(await LocalStore.open()));
      await tester.pumpAndSettle();

      // Search suggestions while typing.
      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'tee');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('See all results for “tee”'), findsOneWidget);
      await tester.tap(find.text('Classic Cotton Tee').first);
      await tester.pumpAndSettle();

      // Product extras.
      expect(find.text('Size guide', skipOffstage: false), findsOneWidget);
      await tester.ensureVisible(find.text('Size guide'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Size guide'));
      await tester.pumpAndSettle();
      expect(find.text('Chest'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      final pin = find.widgetWithText(TextField, 'Enter PIN code');
      await tester.ensureVisible(pin);
      await tester.enterText(pin, '560038');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Delivery in 3–5 days'), findsOneWidget);

      expect(find.text('Frequently bought together', skipOffstage: false), findsOneWidget);
      expect(find.text('Bundle and save', skipOffstage: false), findsOneWidget);
      expect(find.text('Customer reviews', skipOffstage: false), findsOneWidget);
      expect(find.text('Write a review', skipOffstage: false), findsOneWidget);

      // Compare: add this product with the button, a second one directly,
      // then open the compare screen.
      await tester.tap(find.byTooltip('Add to compare'));
      await tester.pumpAndSettle();
      final scaffold = tester.element(find.byType(Scaffold).first);
      final compare = Provider.of<CompareRepository>(scaffold, listen: false);
      expect(compare.ids, [1]);
      compare.tryAdd(2);
      GoRouter.of(scaffold).push(Routes.compare);
      await tester.pumpAndSettle();
      expect(find.text('Price'), findsOneWidget);
      expect(find.text('Brand'), findsOneWidget);
    });

    testWidgets('tickets, profile and referral on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(demoApp(await LocalStore.open()));
      await tester.pumpAndSettle();

      // Sign in from the Account tab.
      await tester.tap(find.text('Account').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Hi, Demo'), findsOneWidget);

      // New support ticket, then the chat.
      await tester.tap(find.text('Help & support tickets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New ticket'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Subject'), 'Late delivery');
      await tester.enterText(find.widgetWithText(TextField, 'How can we help?'), 'My order is late.');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('My order is late.'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Write a reply'), 'Any update?');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Thanks, our team will get back to you shortly.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Refer & earn.
      await tester.ensureVisible(find.text('Refer & earn'));
      await tester.tap(find.text('Refer & earn'));
      await tester.pumpAndSettle();
      expect(find.text('Share on WhatsApp'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Profile.
      await tester.ensureVisible(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Full name'), 'Asha Rao');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Profile updated'), findsOneWidget);
    });
  }
}
