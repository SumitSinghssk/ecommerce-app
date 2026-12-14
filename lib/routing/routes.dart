import '../domain/models/catalog.dart';

abstract final class Routes {
  // Tabs.
  static const home = '/';
  static const categories = '/categories';
  static const search = '/search';
  static const cart = '/cart';
  static const account = '/account';

  // Full-screen pages opened on top of the tabs.
  static const wishlist = '/wishlist';
  static const categoryPattern = '/category/:slug';
  static const productPattern = '/product/:slug';
  static const products = '/products';
  static const flashSale = '/flash-sale';
  static const compare = '/compare';
  static const profile = '/profile';
  static const returns = '/returns';
  static const tickets = '/tickets';
  static const referral = '/refer';
  static const ticketPattern = '/tickets/:number';
  static String ticket(String number) => '/tickets/${Uri.encodeComponent(number)}';
  static String reviews(String slug) => '/product/${Uri.encodeComponent(slug)}/reviews';

  // Signed-in pages (redirect to sign-in first).
  static const login = '/login';
  static const checkout = '/checkout';
  static const orders = '/orders';
  static const addresses = '/addresses';
  static const orderPattern = '/orders/:number';
  static const orderSuccessPattern = '/order-success/:number';
  static const trackOrder = '/track-order';
  static const bulkOrder = '/bulk-order';

  /// Need a signed-in customer. Checkout and single orders don't: guests can
  /// buy and see their own orders, like on the website.
  static bool isProtected(String path) =>
      const [orders, addresses, profile, returns, tickets, referral].contains(path) || path.startsWith('$tickets/');

  static String order(String number) => '/orders/${Uri.encodeComponent(number)}';
  static String orderSuccess(String number) => '/order-success/${Uri.encodeComponent(number)}';
  static String loginThen(String next) => Uri(path: login, queryParameters: {'next': next}).toString();

  static String category(String slug) => '/category/${Uri.encodeComponent(slug)}';
  static String product(String slug) => '/product/${Uri.encodeComponent(slug)}';

  /// A product listing with filters, e.g. from a banner or "View all" link.
  static String productsWith(ListingQuery query) {
    final params = query.toQueryParameters()..remove('page');
    if (params['sort'] == 'latest') params.remove('sort');
    return Uri(path: products, queryParameters: params.isEmpty ? null : params).toString();
  }
}
