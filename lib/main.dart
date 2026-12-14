import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'config/dependencies.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/cart_repository.dart';
import 'data/repositories/saved_products_repository.dart';
import 'data/repositories/shop_repository.dart';
import 'data/repositories/store_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/local_store.dart';
import 'data/services/token_store.dart';
import 'domain/models/store_config.dart';
import 'routing/router.dart';
import 'ui/core/push/push_service.dart';
import 'ui/core/theme.dart';
import 'ui/features/checkout/demo_payment_launcher.dart';
import 'ui/features/checkout/payment_launcher.dart';
import 'utils/result.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final local = await LocalStore.open();
  final credentials = ApiCredentials(deviceId: local.deviceId());
  runApp(EcommerceApp(
    api: createApiClient(credentials),
    credentials: credentials,
    local: local,
    tokens: isDemo ? MemoryTokenStore() : SecureTokenStore(),
    payments: isDemo ? DemoPaymentLauncher() : NativePaymentLauncher(),
  ));
}

/// Loads the store's settings and theme and restores the signed-in
/// customer, then shows the storefront. If the store can't be reached, it
/// starts with the default theme and each screen offers a retry.
class EcommerceApp extends StatefulWidget {
  const EcommerceApp({
    super.key,
    required this.api,
    required this.credentials,
    required this.local,
    required this.tokens,
    required this.payments,
  });

  final ApiClient api;
  final ApiCredentials credentials;
  final LocalStore local;
  final TokenStore tokens;
  final PaymentLauncher payments;

  @override
  State<EcommerceApp> createState() => _EcommerceAppState();
}

class _EcommerceAppState extends State<EcommerceApp> {
  late final StoreRepository _store = StoreRepository(api: widget.api);
  late final AuthRepository _auth = AuthRepository(api: widget.api, credentials: widget.credentials, tokens: widget.tokens);
  late final GoRouter _router = createRouter(_auth);
  late final CartRepository _cart = CartRepository(store: widget.local, api: widget.api);
  late final WishlistRepository _wishlist = WishlistRepository(store: widget.local, api: widget.api);
  late final PushService _push = PushService(shop: ShopRepository(api: widget.api), local: widget.local);
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  bool _signedIn = false;
  StoreConfig? _config;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    _cart.onError = (message) => _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    _auth.addListener(_onAuthChanged);
    _store.configListenable.addListener(_onConfigChanged);

    final restoring = _auth.restore();
    final config = await _store.loadConfig();
    await restoring;
    if (!mounted) return;
    setState(() => _config = config is Ok<StoreConfig> ? config.value : StoreConfig.fallback);
    _onAuthChanged();

    _push
      ..siteUrl = _config!.siteUrl
      ..openRoute = (route) => _router.push(route);
    unawaited(_push.start());
  }

  /// Signed in: the cart and wishlist become the website account's.
  void _onAuthChanged() {
    if (_auth.isSignedIn == _signedIn) return;
    _signedIn = _auth.isSignedIn;
    if (_signedIn) {
      _cart.connectAccount();
      _wishlist.connectAccount();
    } else {
      _cart.disconnectAccount();
      _wishlist.disconnectAccount();
    }
    // Link (or unlink) this phone's notifications to the customer.
    _push.register();
  }

  void _onConfigChanged() {
    final config = _store.configListenable.value;
    if (config != null && mounted && _config != null) setState(() => _config = config);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _store.configListenable.removeListener(_onConfigChanged);
    _router.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    if (config == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(BrandTheme.fallback),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MultiProvider(
      providers: [
        Provider.value(value: config),
        ...providers(
          api: widget.api,
          store: _store,
          auth: _auth,
          local: widget.local,
          payments: widget.payments,
          cart: _cart,
          wishlist: _wishlist,
        ),
        ChangeNotifierProvider.value(value: _push),
      ],
      child: MaterialApp.router(
        title: config.siteName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(config.theme),
        routerConfig: _router,
        scaffoldMessengerKey: _messenger,
      ),
    );
  }
}
