import 'package:ecommerce_app/data/repositories/account_repository.dart';
import 'package:ecommerce_app/data/repositories/auth_repository.dart';
import 'package:ecommerce_app/data/repositories/checkout_repository.dart';
import 'package:ecommerce_app/data/repositories/shop_repository.dart';
import 'package:ecommerce_app/data/services/api_client.dart';
import 'package:ecommerce_app/data/services/demo_api_client.dart';
import 'package:ecommerce_app/data/services/local_store.dart';
import 'package:ecommerce_app/data/services/token_store.dart';
import 'package:ecommerce_app/domain/models/account.dart';
import 'package:ecommerce_app/domain/models/cart_item.dart';
import 'package:ecommerce_app/routing/routes.dart';
import 'package:ecommerce_app/ui/core/push/push_service.dart';
import 'package:ecommerce_app/ui/core/theme.dart';
import 'package:ecommerce_app/ui/core/widgets/product_card.dart';
import 'package:ecommerce_app/utils/result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive_test.dart' show demoApp;

T ok<T>(Result<T> r) => switch (r) {
      Ok(:final value) => value,
      Error(:final error) => throw error,
    };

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

  test('guest checkout: order without an account, then track it by phone', () async {
    final api = DemoApiClient(latency: Duration.zero, credentials: ApiCredentials(deviceId: 'guest-device-0001'));
    final checkout = CheckoutRepository(api: api);
    final options = ok(await checkout.start([const CartItem(productId: 3, slug: 's', title: 'T', unitPrice: 1, quantity: 1)]));
    expect(options.savedAddresses, isEmpty);
    final placed = ok(await checkout.placeOrder(address: _address, email: 'guest@example.com', paymentMethod: 'cod'));

    // The guest can open their own order (same device session).
    expect(ok(await AccountRepository(api: api).order(placed.orderNumber)).summary.orderNumber, placed.orderNumber);

    final shop = ShopRepository(api: api);
    final tracked = ok(await shop.trackOrder(orderNumber: placed.orderNumber, phone: '+91 98765 43210'));
    expect(tracked.statusLabel, 'Pending');
    expect(tracked.lines, isNotEmpty);
    final wrong = await shop.trackOrder(orderNumber: placed.orderNumber, phone: '9000000000');
    expect(((wrong as Error).error as ApiException).isNotFound, isTrue);
  });

  test('bulk order enquiry, and push links to the right screens', () async {
    final shop = ShopRepository(api: DemoApiClient(latency: Duration.zero));
    expect(ok(await shop.bulkOrder(name: 'A', email: 'a@b.com', phone: '9876543210', requirements: '200 tees')), contains('submitted'));
    expect(await shop.bulkOrder(name: 'A', email: 'a@b.com', phone: '9876543210', requirements: ''), isA<Error<String>>());

    expect(PushService.routeFor({'order': 'A1001'}), Routes.order('A1001'));
    expect(PushService.routeFor({'ticket': 'TCK-1'}), Routes.ticket('TCK-1'));
    expect(
      PushService.routeFor({'url': 'https://shop.example.com/push/open?k=price_drop&to=https%3A%2F%2Fshop.example.com%2Fproduct%2Fred-tee'},
          siteUrl: 'https://shop.example.com'),
      Routes.product('red-tee'),
    );
    expect(PushService.routeFor({'url': ''}), isNull);
  });

  test('change email and phone with codes, privacy, delete and keep account', () async {
    final credentials = ApiCredentials(deviceId: 'privacy-device-01');
    final api = DemoApiClient(latency: Duration.zero, credentials: credentials);
    final auth = AuthRepository(api: api, credentials: credentials, tokens: MemoryTokenStore());
    await auth.login('a@b.com', 'secret123');
    final account = AccountRepository(api: api);

    await account.changeEmail('new@example.com');
    expect(await account.verifyEmail('000000'), isA<Error<String>>());
    ok(await account.verifyEmail('123456'));
    await auth.restore();
    expect(auth.customer!.email, 'new@example.com');

    final (_, needsCode) = ok(await account.changePhone('9123456789'));
    expect(needsCode, isTrue);
    ok(await account.verifyPhone('123456'));
    await auth.restore();
    expect(auth.customer!.phone, '9123456789');

    final privacy = ok(await account.privacy());
    expect(privacy.canExport && privacy.canDelete, isTrue);
    expect(ok(await account.exportLink()), contains('signature='));
    expect(await account.deleteAccount(password: 'x'), isA<Error<String>>());
    expect(ok(await account.deleteAccount(password: 'secret123')), contains('will be deleted'));
    expect(ok(await account.privacy()).scheduledFor, isNotNull);
    await account.cancelDeletion();
    expect(ok(await account.privacy()).scheduledFor, isNull);
  });

  test('exchange a delivered item for another size', () async {
    final credentials = ApiCredentials(deviceId: 'exchange-device-1');
    final api = DemoApiClient(latency: Duration.zero, credentials: credentials);
    await AuthRepository(api: api, credentials: credentials, tokens: MemoryTokenStore()).login('a@b.com', 'secret123');
    final checkout = CheckoutRepository(api: api);
    final account = AccountRepository(api: api);
    await checkout.start([const CartItem(productId: 1, slug: 's', title: 'T', unitPrice: 1, quantity: 1)]);
    final number = ok(await checkout.placeOrder(address: _address, email: 'a@b.com', paymentMethod: 'cod')).orderNumber;
    await api.post('orders/$number/deliver');

    final detail = ok(await account.order(number));
    final returns = detail.returns!;
    expect(returns.canExchange, isTrue);
    expect(returns.exchangeReasons, contains('Too small'));
    final item = returns.items.single.orderItemId;
    final size = returns.exchangeOptions[item]!.sizes.firstWhere((s) => s.selectable);

    final message = ok(await account.requestReturn(
      orderId: detail.orderId,
      reason: 'Too small',
      quantities: {item: 1},
      exchangeSizes: {item: size.combinationId},
    ));
    expect(message, contains('new size'));
    final list = ok(await account.returns());
    expect(list.single.isExchange, isTrue);
    expect(list.single.steps.first.done, isTrue);
  });

  test('reviews and ticket replies upload photos as images[]', () async {
    final recorder = _RecordingApi();
    await ShopRepository(api: recorder).submitReview(productId: 1, rating: 5, comment: 'Lovely quality shirt', photos: ['/tmp/a.jpg', '/tmp/b.jpg']);
    expect(recorder.lastFiles.map((f) => f.$1), ['images[]', 'images[]']);
    expect(recorder.lastFields['rating'], '5');

    await AccountRepository(api: recorder).replyToTicket('TCK-1', 'See photo', photos: ['/tmp/c.jpg']);
    expect(recorder.lastPath, 'tickets/TCK-1/reply');
    expect(recorder.lastFiles.single.$1, 'images[]');

    await AccountRepository(api: recorder).createTicket(subject: 'S', message: 'M', photo: '/tmp/d.jpg');
    expect(recorder.lastFiles.single.$1, 'image');
  });

  for (final MapEntry(key: name, value: size) in {'phone': const Size(390, 844), 'tablet': const Size(1194, 834)}.entries) {
    testWidgets('guest checkout, track order and bulk order screens on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(demoApp(await LocalStore.open()));
      await tester.pumpAndSettle();

      // Add something and check out as a guest.
      await tester.tap(find.text('Categories').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Electronics').first);
      await tester.pumpAndSettle();
      if (size.width >= 600) {
        await tester.tap(find.text('View all'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(ProductCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to cart'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cart').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();
      expect(find.text('Add delivery address'), findsOneWidget);

      await tester.tap(find.text('Add delivery address'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'First name'), 'Asha');
      await tester.enterText(find.widgetWithText(TextFormField, 'Last name'), 'Rao');
      await tester.enterText(find.widgetWithText(TextFormField, 'Mobile number'), '9876543210');
      await tester.enterText(find.widgetWithText(TextFormField, 'House no., building, street, area'), '12 MG Road, Indiranagar');
      await tester.enterText(find.widgetWithText(TextFormField, 'PIN code'), '560038');
      await tester.enterText(find.widgetWithText(TextFormField, 'City'), 'Bengaluru');
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Karnataka').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save address'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Email for order updates'), 'guest@example.com');
      await tester.pumpAndSettle();

      final pay = find.textContaining('Pay ₹');
      await tester.ensureVisible(pay.first);
      await tester.tap(pay.first);
      await tester.pumpAndSettle();
      expect(find.text('Thank you for your order!'), findsOneWidget);
      await tester.tap(find.text('Continue shopping'));
      await tester.pumpAndSettle();

      // Track it without signing in.
      await tester.tap(find.text('Account').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Track an order'));
      await tester.tap(find.text('Track an order'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Order number'), 'DEMO1000');
      await tester.enterText(find.widgetWithText(TextField, 'Phone number on the order'), '9876543210');
      await tester.tap(find.widgetWithText(FilledButton, 'Track order'));
      await tester.pumpAndSettle();
      expect(find.text('#DEMO1000'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Bulk order form.
      await tester.ensureVisible(find.text('Bulk orders'));
      await tester.tap(find.text('Bulk orders'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Asha');
      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '9876543210');
      await tester.enterText(find.widgetWithText(TextFormField, 'What do you need? (products, quantities, date)'), '200 t-shirts for an event');
      await tester.tap(find.text('Request a quote'));
      await tester.pumpAndSettle();
      expect(find.text('Request sent'), findsOneWidget);
    });
  }
}

/// Records upload calls without a network.
class _RecordingApi extends ApiClient {
  String lastPath = '';
  Map<String, String> lastFields = const {};
  List<(String, String)> lastFiles = const [];

  @override
  Future<Result<Map<String, dynamic>>> send(String method, String path, {Map<String, dynamic>? query, Map<String, dynamic>? body}) async =>
      const Result.ok({'data': <String, dynamic>{}});

  @override
  Future<Result<Map<String, dynamic>>> upload(String path, {Map<String, String> fields = const {}, List<(String, String)> files = const []}) async {
    lastPath = path;
    lastFields = fields;
    lastFiles = files;
    return const Result.ok({'message': 'ok', 'data': <String, dynamic>{}});
  }
}
