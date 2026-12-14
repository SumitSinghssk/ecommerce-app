import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/cart_repository.dart';
import '../../../../domain/models/product_detail.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/price.dart';
import '../../../core/widgets/product_card.dart';
import '../../../core/widgets/states.dart';
import '../../home/views/home_sections.dart' show ProductCarousel;
import '../view_models/product_detail_view_model.dart';
import 'product_extras.dart';
import 'product_gallery.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.viewModel});

  final ProductDetailViewModel viewModel;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  /// The view model from the first build; later router rebuilds pass new
  /// instances that must not replace the loaded one.
  late final _vm = widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    // Don't leave "Added to cart" floating over the next screen's buttons.
    _messenger?.hideCurrentSnackBar();
    _vm.dispose();
    super.dispose();
  }

  void _addToCart({bool buyNow = false}) {
    final outcome = _vm.addToCart();
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final router = GoRouter.of(context);
    switch (outcome) {
      case AddToCartOutcome.added:
        if (buyNow) {
          router.go(Routes.cart);
        } else {
          messenger.showSnackBar(SnackBar(
            content: const Text('Added to cart'),
            action: SnackBarAction(label: 'View cart', onPressed: () => router.go(Routes.cart)),
          ));
        }
      case AddToCartOutcome.chooseOptions:
        messenger.showSnackBar(const SnackBar(content: Text('Please choose your options first.')));
      case AddToCartOutcome.unavailable:
        messenger.showSnackBar(const SnackBar(content: Text('This item is out of stock.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    final size = WindowSize.of(context);
    final cartCount = context.select<CartRepository, int>((c) => c.count);

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final p = vm.product;
        return Scaffold(
          appBar: AppBar(
            title: Text(p == null || size.isCompact ? '' : p.title, overflow: TextOverflow.ellipsis),
            actions: [
              if (p?.video != null) VideoButton(video: p!.video!),
              if (p != null) CompareButton(productId: p.id),
              if (p != null) WishlistButton(productId: p.id),
              IconButton(
                tooltip: 'Cart',
                onPressed: () => context.go(Routes.cart),
                icon: Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'), child: const Icon(Icons.shopping_bag_outlined)),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: switch (p) {
            null when vm.isLoading => const LoadingView(),
            null when vm.notFound => MessageView(
                icon: Icons.inventory_2_outlined,
                title: 'Product not available',
                message: 'It may have been removed or is no longer sold.',
                actionLabel: 'Continue shopping',
                onAction: () => context.go(Routes.home),
              ),
            null => ErrorView(message: vm.error ?? 'Could not load this product.', onRetry: () => vm.load(refresh: true)),
            final p => size.isCompact
                ? _PhoneLayout(vm: vm, product: p)
                : _TabletLayout(vm: vm, product: p, onAdd: _addToCart),
          },
          bottomNavigationBar: p != null && size.isCompact ? _BuyBar(vm: vm, onAdd: _addToCart) : null,
        );
      },
    );
  }
}

// ---- Layouts ----------------------------------------------------------------

class _PhoneLayout extends StatelessWidget {
  const _PhoneLayout({required this.vm, required this.product});

  final ProductDetailViewModel vm;
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ProductGallery(images: vm.images, title: product.title),
        Padding(
          padding: const EdgeInsets.all(16),
          child: _PurchasePanel(vm: vm, product: product, showButtons: false),
        ),
        _Details(product: product, vm: vm),
      ],
    );
  }
}

class _TabletLayout extends StatelessWidget {
  const _TabletLayout({required this.vm, required this.product, required this.onAdd});

  final ProductDetailViewModel vm;
  final ProductDetail product;
  final void Function({bool buyNow}) onAdd;

  @override
  Widget build(BuildContext context) {
    final gutter = WindowSize.of(context).gutter;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
      child: MaxWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 11,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ProductGallery(images: vm.images, title: product.title, showThumbnails: true),
                  ),
                ),
                SizedBox(width: gutter),
                Expanded(flex: 9, child: _PurchasePanel(vm: vm, product: product, showButtons: true, onAdd: onAdd)),
              ],
            ),
            const SizedBox(height: 16),
            _Details(product: product, vm: vm, padded: false),
          ],
        ),
      ),
    );
  }
}

// ---- Purchase panel: title, price, variants, quantity, buttons ------------

class _PurchasePanel extends StatelessWidget {
  const _PurchasePanel({required this.vm, required this.product, required this.showButtons, this.onAdd});

  final ProductDetailViewModel vm;
  final ProductDetail product;
  final bool showButtons;
  final void Function({bool buyNow})? onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final facts = context.watch<StoreConfig>().facts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (product.flash != null) FlashOfferBanner(offer: product.flash!),
        if (product.breadcrumb.isNotEmpty || product.brand != null)
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (product.brand != null)
                Text(product.brand!.toUpperCase(), style: text.labelMedium?.copyWith(letterSpacing: .8, color: scheme.onSurfaceVariant)),
              for (final crumb in product.breadcrumb)
                if (crumb.slug != null)
                  InkWell(
                    onTap: () => context.push(Routes.category(crumb.slug!)),
                    child: Text('· ${crumb.name}', style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
            ],
          ),
        const SizedBox(height: 4),
        Text(product.title, style: text.headlineSmall),
        if (product.reviewStats.total > 0) ...[
          const SizedBox(height: 6),
          Row(children: [
            RatingLine(rating: product.reviewStats.average, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${product.reviewStats.average.toStringAsFixed(1)} · ${product.reviewStats.total} reviews',
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall,
              ),
            ),
          ]),
        ],
        const SizedBox(height: 12),
        PriceLine(
          price: vm.priceFormatted,
          regular: vm.regularPriceFormatted,
          discount: vm.discountPercent,
          large: true,
        ),
        Text('Inclusive of all taxes', style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
        if (product.soldThisWeek > 5 || product.isBestseller)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Icon(Icons.local_fire_department_outlined, size: 18, color: scheme.error),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  product.soldThisWeek > 5 ? '${product.soldThisWeek} sold this week' : 'Bestseller',
                  style: text.labelLarge?.copyWith(color: scheme.error),
                ),
              ),
            ]),
          ),
        for (final variant in product.variants) ...[
          const SizedBox(height: 20),
          _VariantPicker(vm: vm, variant: variant),
        ],
        if (product.sizeChart != null) Align(alignment: Alignment.centerLeft, child: SizeGuideButton(chart: product.sizeChart!)),
        const SizedBox(height: 16),
        _StockLine(vm: vm),
        if (!vm.inStock && vm.selectionComplete)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: NotifyMeButton(productId: product.id, combinationId: vm.combination?.id),
          ),
        if (showButtons) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              _QuantityStepper(vm: vm),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: vm.inStock ? () => onAdd!() : null,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: FittedBox(child: Text(vm.inStock ? 'Add to cart' : 'Out of stock')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: vm.inStock ? () => onAdd!(buyNow: true) : null,
              child: const Text('Buy now'),
            ),
          ),
        ],
        const SizedBox(height: 20),
        _Perks(facts: facts, returnsLabel: product.returnsLabel),
        const SizedBox(height: 20),
        PincodeCheck(productId: product.id, combinationId: vm.combination?.id),
      ],
    );
  }
}

class _VariantPicker extends StatelessWidget {
  const _VariantPicker({required this.vm, required this.variant});

  final ProductDetailViewModel vm;
  final Variant variant;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final chosen = variant.options.where((o) => o.id == vm.selection[variant.id]).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: '${variant.name}: ', style: text.titleSmall),
          TextSpan(text: chosen?.name ?? 'Select', style: text.bodyMedium),
        ])),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in variant.options)
              Builder(builder: (context) {
                final selected = option.id == chosen?.id;
                final available = vm.isOptionAvailable(variant, option);
                return ChoiceChip(
                  label: Text(
                    option.name,
                    style: TextStyle(
                      color: selected ? scheme.onPrimary : (available ? null : scheme.onSurfaceVariant),
                      decoration: available ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  tooltip: available ? null : 'Out of stock',
                  onSelected: (_) => vm.select(variant, option),
                );
              }),
          ],
        ),
      ],
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.vm});
  final ProductDetailViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final (icon, label, color) = !vm.selectionComplete
        ? (Icons.info_outline, 'Choose your options', scheme.onSurfaceVariant)
        : !vm.inStock
            ? (Icons.remove_shopping_cart_outlined, 'Out of stock', scheme.error)
            : vm.stock <= 5
                ? (Icons.timelapse, 'Only ${vm.stock} left — order soon', scheme.error)
                : (Icons.check_circle_outline, 'In stock', const Color(0xFF11823B));
    return Row(children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: text.labelLarge?.copyWith(color: color))),
    ]);
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.vm});
  final ProductDetailViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            onPressed: vm.quantity > 1 ? vm.decrement : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 28,
            child: Text('${vm.quantity}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(
            tooltip: 'Increase quantity',
            onPressed: vm.quantity < vm.maxQuantity ? vm.increment : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _Perks extends StatelessWidget {
  const _Perks({required this.facts, this.returnsLabel});

  final StoreFacts facts;
  final String? returnsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final perks = [
      if (facts.deliveryDays != null) (Icons.local_shipping_outlined, 'Delivery in ${facts.deliveryDays} days'),
      if (facts.freeShippingFrom != null)
        (Icons.card_giftcard_outlined, 'Free delivery over ${formatMoney(context, facts.freeShippingFrom!)}'),
      if (returnsLabel != null) (Icons.assignment_return_outlined, returnsLabel!),
      if (facts.cod) (Icons.payments_outlined, 'Cash on delivery available'),
    ];
    if (perks.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (final (icon, label) in perks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Icon(icon, size: 20, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Sticky bar on phones, like the website's mobile add-to-cart bar.
class _BuyBar extends StatelessWidget {
  const _BuyBar({required this.vm, required this.onAdd});

  final ProductDetailViewModel vm;
  final void Function({bool buyNow}) onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              _QuantityStepper(vm: vm),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: vm.inStock ? () => onAdd() : null,
                  child: FittedBox(child: Text(vm.inStock ? 'Add to cart' : 'Out of stock')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Description, specifications, reviews, related ------------------------

class _Details extends StatelessWidget {
  const _Details({required this.product, required this.vm, this.padded = true});

  final ProductDetail product;
  final ProductDetailViewModel vm;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pad = padded ? EdgeInsets.symmetric(horizontal: WindowSize.of(context).gutter) : EdgeInsets.zero;
    final wide = WindowSize.of(context).isTabletOrLarger;

    final description = product.descriptionHtml.trim().isEmpty
        ? null
        : _Block(title: 'Description', child: HtmlWidget(product.descriptionHtml, textStyle: text.bodyMedium));
    final specs = product.specs.isEmpty
        ? null
        : _Block(
            title: 'Specifications',
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(3)},
              children: [
                for (final s in product.specs)
                  TableRow(children: [
                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(s.name, style: text.labelLarge)),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(s.value, style: text.bodyMedium)),
                  ]),
              ],
            ),
          );
    final reviews = product.reviewStats.total == 0 ? null : _Block(title: 'Ratings', child: _RatingBars(stats: product.reviewStats));

    return Padding(
      padding: pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide && (specs != null || reviews != null))
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: description ?? const SizedBox.shrink()),
                const SizedBox(width: 32),
                Expanded(flex: 2, child: Column(children: [?specs, ?reviews])),
              ],
            )
          else ...[?description, ?specs, ?reviews],
          if (product.boughtTogether.isNotEmpty) ...[
            const SizedBox(height: 28),
            BoughtTogether(
              product: product,
              mainPrice: vm.price,
              mainVariantId: vm.combination?.id,
              mainImage: vm.images.firstOrNull?.url,
            ),
          ],
          if (product.bundles.isNotEmpty) ...[
            const SizedBox(height: 28),
            SectionHeader(title: 'Bundle and save'),
            const SizedBox(height: 12),
            for (final b in product.bundles) Padding(padding: const EdgeInsets.only(bottom: 10), child: BundleCard(bundle: b)),
          ],
          if (product.reviewConfig.enabled) ...[
            const SizedBox(height: 28),
            ReviewsPreview(product: product),
          ],
          if (product.related.isNotEmpty) ...[
            const SizedBox(height: 28),
            SectionHeader(title: 'You may also like'),
            const SizedBox(height: 12),
            ProductCarousel(products: product.related),
          ],
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const Divider(height: 20),
            child,
          ],
        ),
      );
}

class _RatingBars extends StatelessWidget {
  const _RatingBars({required this.stats});
  final ReviewStats stats;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(children: [
          Text(stats.average.toStringAsFixed(1), style: text.displaySmall),
          RatingLine(rating: stats.average),
          Text('${stats.total} reviews', style: text.labelSmall),
        ]),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            children: [
              for (var star = 5; star >= 1; star--)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    SizedBox(width: 18, child: Text('$star', style: text.labelMedium)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: stats.total == 0 ? 0 : (stats.distribution[star] ?? 0) / stats.total,
                          backgroundColor: scheme.surfaceContainerHigh,
                          color: const Color(0xFFF5A623),
                        ),
                      ),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
