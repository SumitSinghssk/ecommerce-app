import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models/catalog.dart';
import 'routes.dart';

/// Admin-entered links (banners, "view all", price bands) point at website
/// URLs. This maps the ones the app has screens for to in-app routes and
/// opens everything else (blog, FAQ, other sites) in the browser.
abstract final class LinkResolver {
  /// Returns the in-app route for [link], or null if the app has no screen for it.
  static String? routeFor(String? link, {String? siteUrl}) {
    if (link == null || link.trim().isEmpty) return null;
    final uri = Uri.tryParse(link.trim());
    if (uri == null) return null;

    if (uri.hasScheme) {
      final site = siteUrl == null || siteUrl.isEmpty ? null : Uri.tryParse(siteUrl);
      final sameSite = site != null && site.host == uri.host;
      if (!sameSite) return null;
    }

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return switch (segments) {
      [] => Routes.home,
      ['categories'] => Routes.categories,
      ['categories', final slug] => Routes.category(slug),
      ['product', final slug] => Routes.product(slug),
      ['search'] => Routes.productsWith(ListingQuery.fromUri(uri)),
      ['flash-sale'] => Routes.flashSale,
      ['compare'] => Routes.compare,
      ['cart'] => Routes.cart,
      ['wishlist'] => Routes.wishlist,
      ['dashboard'] => Routes.account,
      _ => null,
    };
  }

  static Future<void> open(BuildContext context, String? link, {String? siteUrl}) async {
    final route = routeFor(link, siteUrl: siteUrl);
    if (route != null) {
      const tabs = {Routes.home, Routes.categories, Routes.search, Routes.cart, Routes.account};
      tabs.contains(route) ? context.go(route) : context.push(route);
      return;
    }
    if (link == null || link.trim().isEmpty) return;
    var uri = Uri.tryParse(link.trim());
    if (uri == null) return;
    if (!uri.hasScheme && siteUrl != null && siteUrl.isNotEmpty) {
      uri = Uri.parse(siteUrl).resolveUri(uri);
    }
    if (uri.hasScheme) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
