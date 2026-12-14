import 'package:ecommerce_app/data/repositories/auth_repository.dart';
import 'package:ecommerce_app/data/repositories/checkout_repository.dart';
import 'package:ecommerce_app/data/services/api_client.dart';
import 'package:ecommerce_app/data/services/demo_api_client.dart';
import 'package:ecommerce_app/data/services/local_store.dart';
import 'package:ecommerce_app/data/services/token_store.dart';
import 'package:ecommerce_app/domain/models/account.dart';
import 'package:ecommerce_app/domain/models/cart_item.dart';
import 'package:ecommerce_app/domain/models/checkout.dart';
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

void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  group('AuthRepository (demo backend)', () {
    late ApiCredentials credentials;
    late AuthRepository auth;
    late TokenStore tokens;

    setUp(() {
      credentials = ApiCredentials(deviceId: 'unit-test-device-01');
      tokens = MemoryTokenStore();
      auth = AuthRepository(api: DemoApiClient(latency: Duration.zero, credentials: credentials), credentials: credentials, tokens: tokens);
    });

    test('email sign-in stores the token and the customer', () async {
      final step = ok(await auth.login('a@b.com', 'secret123'));
      expect(step, isA<SignedIn>());
      expect(auth.isSignedIn, isTrue);
      expect(await tokens.read(), 'demo-token');
      expect(credentials.token, 'demo-token');
    });

    test('wrong password returns the field error', () async {
      final r = await auth.login('a@b.com', '123');
      final e = (r as Error).error as ApiException;
      expect(e.fieldErrors['password'], isNotNull);
      expect(auth.isSignedIn, isFalse);
    });

    test('phone OTP: code, then profile for a new customer, then signed in', () async {
      expect(ok(await auth.sendPhoneOtp('9876543210')), isA<PhoneOtpStep>());
      expect(await auth.verifyPhoneOtp('9876543210', '000000'), isA<Error<AuthStep>>());
      expect(ok(await auth.verifyPhoneOtp('9876543210', '123456')), isA<ProfileStep>());
      expect(ok(await auth.completeProfile(name: 'Asha')), isA<SignedIn>());
      expect(auth.customer!.name, 'Asha');
    });

    test('register asks to verify the email first', () async {
      final step = ok(await auth.register(name: 'N', phone: '9876543210', email: 'n@x.com', password: 'password1'));
      expect(step, isA<VerifyEmailStep>());
      expect(ok(await auth.verifyEmail('n@x.com', '123456')), isA<SignedIn>());
    });

    test('sign out forgets the token', () async {
      await auth.login('a@b.com', 'secret123');
      await auth.logout();
      expect(auth.isSignedIn, isFalse);
      expect(await tokens.read(), isNull);
    });
  });

  group('CheckoutRepository (demo backend)', () {
    test('syncs the cart, quotes, applies a coupon and places a COD order', () async {
      final credentials = ApiCredentials(deviceId: 'unit-test-device-02');
      final api = DemoApiClient(latency: Duration.zero, credentials: credentials);
      await AuthRepository(api: api, credentials: credentials, tokens: MemoryTokenStore()).login('a@b.com', 'secret123');
      final checkout = CheckoutRepository(api: api);

      final options = ok(await checkout.start([
        const CartItem(productId: 1, slug: 's', title: 'T', unitPrice: 1, quantity: 2),
      ]));
      expect(options.items.single.quantity, 2);
      expect(options.paymentMethods.map((m) => m.key), contains('cod'));

      const address = Address(
        firstName: 'Asha',
        lastName: 'Rao',
        phone: '9876543210',
        address: '12 MG Road',
        city: 'Bengaluru',
        state: 'Karnataka',
        postalCode: '560001',
      );
      final quote = ok(await checkout.quote(address: address, paymentMethod: 'cod', giftWrap: false));
      expect(quote.available, isTrue);
      expect(quote.charges.map((c) => c.label), contains('COD fee'));

      expect(ok(await checkout.applyCoupon('welcome10')).code, 'WELCOME10');
      expect(await checkout.applyCoupon('NOPE'), isA<Error<AppliedCoupon>>());

      final placed = ok(await checkout.placeOrder(address: address, email: 'a@b.com', paymentMethod: 'cod'));
      expect(placed.needsPayment, isFalse);
      expect(placed.orderNumber, startsWith('DEMO'));
    });
  });

  // ---- End to end on phone and tablet ------------------------------------

  for (final MapEntry(key: name, value: size) in {
    'phone': const Size(390, 844),
    'tablet': const Size(1194, 834),
  }.entries) {
    testWidgets('sign in and check out on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final local = await LocalStore.open();
      await tester.pumpWidget(demoApp(local));
      await tester.pumpAndSettle();

      // Add a product (no sizes) to the cart.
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

      // Cart -> Checkout: not signed in, so sign-in opens first.
      await tester.tap(find.byTooltip('Cart').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      // Signed out: choose between signing in and guest checkout.
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to place your order.'), findsOneWidget);

      // Email is the store's primary sign-in method in the demo.
      await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      // Back on checkout: add an address.
      expect(find.text('Checkout'), findsOneWidget);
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
      expect(find.textContaining('12 MG Road'), findsOneWidget);
      expect(find.textContaining('Delivery in 3–5 days'), findsOneWidget);

      // Coupon from the offers list.
      await tester.ensureVisible(find.textContaining('WELCOME10'));
      await tester.tap(find.textContaining('WELCOME10'));
      await tester.pumpAndSettle();
      expect(find.textContaining('WELCOME10 applied'), findsOneWidget);

      // Online payment (demo SDK approves), then the success screen.
      final pay = find.textContaining('Pay ₹');
      await tester.ensureVisible(pay.first);
      await tester.tap(pay.first);
      await tester.pumpAndSettle();
      expect(find.text('Thank you for your order!'), findsOneWidget);

      // The cart is empty and the order is in the history.
      await tester.tap(find.text('View order'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Order #DEMO1000'), findsOneWidget);
      expect(find.text('Placed'), findsOneWidget);
    });
  }
}
