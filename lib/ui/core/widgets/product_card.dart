import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/saved_products_repository.dart';
import '../../../domain/models/product.dart';
import '../../../routing/routes.dart';
import '../layout/breakpoints.dart';
import 'app_image.dart';
import 'price.dart';

/// Product tile used in every grid and carousel, mirroring the website's
/// product card: square image, badges, wishlist heart, brand, title,
/// rating and price with discount.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});

  final ProductSummary product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Card(
      child: InkWell(
        onTap: () => context.push(Routes.product(product.slug)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The image takes whatever height the text block leaves, so the
            // card never overflows at any width or text size.
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(product.image?.url, semanticLabel: product.image?.alt ?? product.title),
                  if (product.outOfStock)
                    ColoredBox(color: scheme.surfaceContainerLowest.withValues(alpha: .55)),
                  Positioned(top: 8, left: 8, child: _Badge.forProduct(product)),
                  Positioned(top: 4, right: 4, child: WishlistButton(productId: product.id, compact: true)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.brand != null)
                    Text(
                      product.brand!.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: .6),
                    ),
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500, height: 1.25),
                  ),
                  if (product.reviewsCount > 0) ...[
                    const SizedBox(height: 4),
                    RatingLine(rating: product.rating, count: product.reviewsCount),
                  ],
                  const SizedBox(height: 6),
                  PriceLine(
                    price: product.priceFormatted,
                    regular: product.regularPriceFormatted,
                    discount: product.discountPercentage,
                    singleLine: true,
                  ),
                  if (product.outOfStock || product.lowStock)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        product.outOfStock ? 'Out of stock' : 'Only a few left',
                        style: text.labelSmall?.copyWith(color: product.outOfStock ? scheme.onSurfaceVariant : scheme.error),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {this.highlight = false});

  final String label;
  final bool highlight;

  static Widget forProduct(ProductSummary p) {
    if (p.outOfStock) return const _Badge('Sold out');
    if (p.onSale) return _Badge('-${p.discountPercentage}%', highlight: true);
    if (p.isBestseller) return const _Badge('Bestseller');
    if (p.isNew) return const _Badge('New');
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlight ? scheme.error : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: highlight ? scheme.onError : scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class WishlistButton extends StatelessWidget {
  const WishlistButton({super.key, required this.productId, this.compact = false});

  final int productId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final saved = context.select<WishlistRepository, bool>((w) => w.contains(productId));
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: saved ? 'Remove from wishlist' : 'Add to wishlist',
      visualDensity: compact ? VisualDensity.compact : null,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerLowest.withValues(alpha: compact ? .9 : 1),
      ),
      onPressed: () {
        final added = context.read<WishlistRepository>().toggle(productId);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(added ? 'Saved to wishlist' : 'Removed from wishlist'),
            duration: const Duration(seconds: 2),
          ));
      },
      icon: Icon(
        saved ? Icons.favorite : Icons.favorite_border,
        size: compact ? 20 : 24,
        color: saved ? scheme.error : scheme.onSurface,
      ),
    );
  }
}

/// Responsive product grid as a sliver. Column count follows the width.
class SliverProductGrid extends StatelessWidget {
  const SliverProductGrid({super.key, required this.products});

  final List<ProductSummary> products;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = productColumns(constraints.crossAxisExtent);
        final spacing = constraints.crossAxisExtent < 600 ? 10.0 : 16.0;
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            mainAxisExtent: productCardHeight(context, (constraints.crossAxisExtent - spacing * (columns - 1)) / columns),
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => ProductCard(product: products[i]),
            childCount: products.length,
          ),
        );
      },
    );
  }
}

/// Height of a [ProductCard] for a given width: a near-square image plus
/// room for the text block at the user's text size.
double productCardHeight(BuildContext context, double width) {
  final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);
  return width * .95 + 150 * scale;
}
