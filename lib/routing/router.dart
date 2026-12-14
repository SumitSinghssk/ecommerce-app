import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/store_repository.dart';
import '../domain/models/catalog.dart';
import '../ui/features/account/view_models/orders_view_model.dart';
import '../ui/features/account/views/account_screen.dart';
import '../ui/features/account/views/orders_screens.dart';
import '../ui/features/account/views/more_screens.dart';
import '../ui/features/account/views/support_screens.dart';
import '../ui/features/flash_sale/flash_sale_screen.dart';
import '../ui/features/product_detail/views/reviews_compare_screens.dart';
import '../domain/models/product_detail.dart';
import '../utils/result.dart';
import '../ui/features/auth/view_models/login_view_model.dart';
import '../ui/features/auth/views/login_screen.dart';
import '../ui/features/checkout/view_models/checkout_view_model.dart';
import '../ui/features/checkout/views/checkout_screen.dart';
import '../ui/features/cart/views/cart_screen.dart';
import '../ui/features/categories/view_models/categories_view_model.dart';
import '../ui/features/categories/views/categories_screen.dart';
import '../ui/features/home/view_models/home_view_model.dart';
import '../ui/features/home/views/home_screen.dart';
import '../ui/features/listing/view_models/listing_view_model.dart';
import '../ui/features/listing/views/listing_screen.dart';
import '../ui/features/listing/views/search_screen.dart';
import '../ui/features/product_detail/view_models/product_detail_view_model.dart';
import '../ui/features/product_detail/views/product_detail_screen.dart';
import '../ui/features/wishlist/view_models/wishlist_view_model.dart';
import '../ui/features/wishlist/views/wishlist_screen.dart';
import '../ui/shell/app_shell.dart';
import 'routes.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Tabs live in a [StatefulShellRoute] so each keeps its scroll position.
/// Detail pages open full screen above the tabs. ViewModels are created per
/// page with repositories from the Provider tree.
GoRouter createRouter(AuthRepository auth) => GoRouter(
      navigatorKey: _rootKey,
      initialLocation: Routes.home,
      refreshListenable: auth,
      // Checkout, orders and addresses need a signed-in customer.
      redirect: (context, state) {
        if (Routes.isProtected(state.uri.path) && !auth.isSignedIn) return Routes.loginThen(state.uri.toString());
        return null;
      },
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.home,
                builder: (context, _) => HomeScreen(
                  viewModel: HomeViewModel(store: context.read(), recentlyViewed: context.read()),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.categories,
                builder: (context, _) => CategoriesScreen(viewModel: CategoriesViewModel(store: context.read())),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.search,
                builder: (context, _) => SearchScreen(store: context.read<StoreRepository>()),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: Routes.cart, builder: (_, _) => const CartScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: Routes.account, builder: (_, _) => const AccountScreen()),
            ]),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.categoryPattern,
          builder: (context, state) => ListingScreen(
            key: ValueKey(state.uri.toString()),
            fallbackTitle: 'Category',
            viewModel: ListingViewModel(store: context.read(), categorySlug: state.pathParameters['slug']),
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.products,
          builder: (context, state) {
            final query = ListingQuery.fromUri(state.uri);
            return ListingScreen(
              key: ValueKey(state.uri.toString()),
              fallbackTitle: query.search != null ? 'Results for “${query.search}”' : _titleFor(query),
              viewModel: ListingViewModel(store: context.read(), query: query),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.productPattern,
          builder: (context, state) => ProductDetailScreen(
            key: ValueKey(state.pathParameters['slug']),
            viewModel: ProductDetailViewModel(
              slug: state.pathParameters['slug']!,
              store: context.read(),
              cart: context.read(),
              recentlyViewed: context.read(),
            ),
          ),
          routes: [
            GoRoute(
              path: 'reviews',
              builder: (context, state) {
                final extra = state.extra;
                if (extra is ProductDetail) {
                  return ReviewsScreen(productId: extra.id, title: extra.title, canReview: extra.reviewConfig.canReview);
                }
                // Opened from a link: look the product up first.
                return FutureBuilder(
                  future: context.read<StoreRepository>().product(state.pathParameters['slug']!),
                  builder: (context, snap) => switch (snap.data) {
                    Ok(:final value) => ReviewsScreen(productId: value.id, title: value.title, canReview: value.reviewConfig.canReview),
                    Error() => const Scaffold(body: Center(child: Text('Product not found'))),
                    null => const Scaffold(body: Center(child: CircularProgressIndicator())),
                  },
                );
              },
            ),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.flashSale,
          builder: (context, _) => FlashSaleScreen(viewModel: FlashSaleViewModel(shop: context.read())),
        ),
        GoRoute(parentNavigatorKey: _rootKey, path: Routes.compare, builder: (_, _) => const CompareScreen()),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.trackOrder,
          builder: (_, state) => TrackOrderScreen(orderNumber: state.uri.queryParameters['order']),
        ),
        GoRoute(parentNavigatorKey: _rootKey, path: Routes.bulkOrder, builder: (_, _) => const BulkOrderScreen()),
        GoRoute(parentNavigatorKey: _rootKey, path: Routes.profile, builder: (_, _) => const ProfileScreen()),
        GoRoute(parentNavigatorKey: _rootKey, path: Routes.returns, builder: (_, _) => const ReturnsScreen()),
        GoRoute(parentNavigatorKey: _rootKey, path: Routes.referral, builder: (_, _) => const ReferralScreen()),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.tickets,
          builder: (_, _) => const TicketsScreen(),
          routes: [
            GoRoute(path: ':number', builder: (_, state) => TicketScreen(number: state.pathParameters['number']!)),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.login,
          pageBuilder: (context, state) {
            final next = state.uri.queryParameters['next'];
            return MaterialPage(
              fullscreenDialog: true,
              child: LoginScreen(
                viewModel: LoginViewModel(auth: context.read()),
                reason: next == Routes.checkout ? 'Sign in to place your order.' : null,
                onSignedIn: () {
                  final router = GoRouter.of(context);
                  if (router.canPop()) {
                    router.pop(true);
                  } else {
                    router.go(Routes.home);
                  }
                  if (next != null) router.push(next);
                },
              ),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.checkout,
          builder: (context, _) => CheckoutScreen(
            viewModel: CheckoutViewModel(
              checkout: context.read(),
              account: context.read(),
              cart: context.read(),
              isGuest: !context.read<AuthRepository>().isSignedIn,
            ),
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.orderSuccessPattern,
          builder: (_, state) => OrderSuccessScreen(orderNumber: state.pathParameters['number']!),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.orders,
          builder: (context, _) => OrdersScreen(viewModel: OrdersViewModel(account: context.read())),
          routes: [
            GoRoute(
              path: ':number',
              builder: (context, state) => OrderDetailScreen(
                viewModel: OrderDetailViewModel(account: context.read(), orderNumber: state.pathParameters['number']!),
              ),
            ),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.addresses,
          builder: (context, _) => AddressesScreen(viewModel: AddressesViewModel(account: context.read())),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: Routes.wishlist,
          builder: (context, _) => WishlistScreen(
            viewModel: WishlistViewModel(store: context.read(), wishlist: context.read()),
          ),
        ),
      ],
    );

String _titleFor(ListingQuery q) => switch (q.sort) {
      'top_rated' => 'Top rated',
      'price_low_high' => 'Best prices',
      'latest' when q.minPrice == null && q.maxPrice == null && q.brands.isEmpty => 'New arrivals',
      _ => 'Products',
    };
