import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/repositories/account_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/checkout_repository.dart';
import '../data/repositories/saved_products_repository.dart';
import '../data/repositories/shop_repository.dart';
import '../data/repositories/store_repository.dart';
import '../data/services/api_client.dart';
import '../data/services/demo_api_client.dart';
import '../data/services/local_store.dart';
import '../ui/features/checkout/payment_launcher.dart';

/// Backend API root, given at build time:
///   flutter run --dart-define=API_BASE_URL=https://your-store.com/api/v1
/// When empty, the app runs on the built-in demo store.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

bool get isDemo => apiBaseUrl.isEmpty;

ApiClient createApiClient(ApiCredentials credentials) => isDemo
    ? DemoApiClient(credentials: credentials)
    : HttpApiClient(baseUrl: apiBaseUrl, credentials: credentials);

/// App-wide services and repositories. Screen ViewModels are created per
/// route in `routing/router.dart` and read these from the tree.
List<SingleChildWidget> providers({
  required ApiClient api,
  required StoreRepository store,
  required AuthRepository auth,
  required LocalStore local,
  required PaymentLauncher payments,
  required CartRepository cart,
  required WishlistRepository wishlist,
}) =>
    [
      Provider.value(value: store),
      ChangeNotifierProvider.value(value: auth),
      Provider(create: (_) => AccountRepository(api: api)),
      Provider(create: (_) => CheckoutRepository(api: api)),
      Provider(create: (_) => ShopRepository(api: api)),
      Provider<PaymentLauncher>.value(value: payments),
      ChangeNotifierProvider.value(value: cart),
      ChangeNotifierProvider.value(value: wishlist),
      ChangeNotifierProvider(create: (_) => RecentlyViewedRepository(store: local)),
      ChangeNotifierProvider(create: (_) => CompareRepository(store: local)),
    ];
