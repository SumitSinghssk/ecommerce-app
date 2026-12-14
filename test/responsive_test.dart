import 'package:ecommerce_app/data/services/api_client.dart';
import 'package:ecommerce_app/data/services/demo_api_client.dart';
import 'package:ecommerce_app/data/services/token_store.dart';
import 'package:ecommerce_app/ui/features/checkout/demo_payment_launcher.dart';
import 'package:ecommerce_app/data/services/local_store.dart';
import 'package:ecommerce_app/main.dart';
import 'package:ecommerce_app/ui/core/theme.dart';
import 'package:ecommerce_app/ui/core/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app on the demo backend, with instant payments.
EcommerceApp demoApp(LocalStore local) {
  final credentials = ApiCredentials(deviceId: 'test-device-000000');
  return EcommerceApp(
    api: DemoApiClient(latency: Duration.zero, credentials: credentials),
    credentials: credentials,
    local: local,
    tokens: MemoryTokenStore(),
    payments: DemoPaymentLauncher(autoApprove: true),
  );
}

/// Renders the storefront at phone and tablet sizes and walks through every
/// screen. Any layout overflow fails the test.
void main() {
  setUpAll(() => AppTheme.useGoogleFonts = false);

  const sizes = {
    'phone': Size(390, 844),
    'small phone': Size(320, 640),
    'tablet portrait': Size(820, 1180),
    'tablet landscape': Size(1366, 1024),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('storefront lays out on $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final local = await LocalStore.open();
      await tester.pumpWidget(demoApp(local));
      await tester.pumpAndSettle();

      final isPhone = size.width < 600;
      expect(find.byType(isPhone ? NavigationBar : NavigationRail), findsOneWidget);

      // Home: hero, sections and product cards.
      expect(find.text('Trending now', skipOffstage: false), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -1500));
      await tester.pumpAndSettle();

      // Categories tab.
      await tester.tap(find.text('Categories').last);
      await tester.pumpAndSettle();
      expect(find.text('Footwear'), findsWidgets);

      // Open a category listing.
      if (isPhone) {
        await tester.tap(find.text('Electronics').first);
      } else {
        await tester.tap(find.text('Electronics').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('View all'));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('products'), findsWidgets);

      // Filters: side panel on landscape tablets, bottom sheet otherwise.
      if (size.width >= 1024) {
        expect(find.text('Filters'), findsOneWidget);
      } else {
        await tester.tap(find.byTooltip('Filter').evaluate().isNotEmpty ? find.byTooltip('Filter') : find.text('Filter'));
        await tester.pumpAndSettle();
        expect(find.text('Show results'), findsOneWidget);
        await tester.tap(find.text('Show results'));
        await tester.pumpAndSettle();
      }

      // Product page: open the first in-stock product, add to cart.
      final card = find.byType(ProductCard).first;
      final title = tester.widget<ProductCard>(card).product.title;
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Add to cart'), findsOneWidget);
      await tester.tap(find.text('Add to cart'));
      await tester.pumpAndSettle();
      expect(find.text('Added to cart'), findsOneWidget);

      // Cart tab shows the item and the summary.
      await tester.tap(find.byTooltip('Cart').first);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('Order summary'), findsOneWidget);

      // Search tab.
      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'shoes');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Running Shoes'), findsOneWidget);

      // Account tab.
      await tester.tap(find.text('Account').last);
      await tester.pumpAndSettle();
      expect(find.text('Wishlist', skipOffstage: false), findsOneWidget);
    });
  }

  testWidgets('product with sizes needs an in-stock size and respects large text', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues({});
    final local = await LocalStore.open();
    await tester.pumpWidget(demoApp(local));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clothing').first);
    await tester.pumpAndSettle();
    // Every clothing product has sizes; open the first one shown.
    await tester.tap(find.byType(ProductCard).first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Size:'), findsOneWidget);
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(find.text('Added to cart'), findsOneWidget);
  });
}
