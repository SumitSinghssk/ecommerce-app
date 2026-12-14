import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/catalog.dart';
import '../../../../domain/models/home_section.dart';
import '../../../../domain/models/product.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../routing/link_resolver.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/countdown.dart';
import '../../../core/widgets/price.dart';
import '../../../core/widgets/product_card.dart';
import '../../../core/widgets/states.dart';

/// Renders one admin-configured home section.
class HomeSectionView extends StatelessWidget {
  const HomeSectionView({super.key, required this.section, this.recentProducts = const []});

  final HomeSection section;
  final List<ProductSummary> recentProducts;

  @override
  Widget build(BuildContext context) => switch (section) {
        HeroSection s => HeroCarousel(section: s),
        CategoriesSection s => _CategoriesStrip(section: s),
        ProductCollectionSection s => _ProductCollection(section: s),
        PriceBandsSection s => _PriceBands(section: s),
        DealsSection s => _Deals(section: s),
        PromoBannerSection s => _PromoBanner(section: s),
        ReviewsSection s => _Reviews(section: s),
        TrustStripSection s => _TrustStrip(section: s),
        BlogPostsSection s => _BlogPosts(section: s),
        BrandLogosSection s => _BrandLogos(section: s),
        FlashSaleSection s => _FlashSale(section: s),
        RecentlyViewedSection s => _Titled(
            title: s.title ?? 'Recently viewed',
            subtitle: s.subtitle,
            child: ProductCarousel(products: recentProducts.take(s.limit).toList()),
          ),
      };
}

void _openLink(BuildContext context, String? link) =>
    LinkResolver.open(context, link, siteUrl: context.read<StoreConfig>().siteUrl);

class _Titled extends StatelessWidget {
  const _Titled({required this.title, required this.child, this.subtitle, this.onViewAll});

  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, subtitle: subtitle, onAction: onViewAll),
          const SizedBox(height: 12),
          child,
        ],
      );
}

// ---- Hero -----------------------------------------------------------------

class HeroCarousel extends StatefulWidget {
  const HeroCarousel({super.key, required this.section});
  final HeroSection section;

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (!widget.section.autoplay || widget.section.slides.length < 2) return;
    _timer = Timer.periodic(widget.section.delay, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_page + 1) % widget.section.slides.length;
      _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    final slides = widget.section.slides;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) _timer?.cancel();

    // Phones use the admin's mobile banner (portrait); tablets the desktop one.
    final aspect = switch (size) {
      WindowSize.compact => 4 / 4.2,
      WindowSize.medium => 16 / 8,
      WindowSize.expanded => 16 / 6,
    };

    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        children: [
          Listener(
            onPointerDown: (_) => _timer?.cancel(),
            onPointerUp: (_) => _restartTimer(),
            child: PageView.builder(
              controller: _controller,
              itemCount: slides.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => _HeroSlide(slide: slides[i], compact: size.isCompact),
            ),
          ),
          if (slides.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: _Dots(count: slides.length, index: _page),
            ),
        ],
      ),
    );
  }
}

class _HeroSlide extends StatelessWidget {
  const _HeroSlide({required this.slide, required this.compact});

  final BannerSlide slide;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasText = slide.title != null || slide.subtitle != null || slide.buttonText != null;
    return Semantics(
      button: slide.link != null,
      label: slide.alt ?? slide.title,
      child: GestureDetector(
        onTap: slide.link == null ? null : () => _openLink(context, slide.link),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AppImage(compact ? slide.mobileImage : slide.desktopImage),
            if (hasText)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xAA000000), Color(0x00000000)],
                    stops: [0, .65],
                  ),
                ),
              ),
            if (hasText)
              Positioned(
                left: compact ? 20 : 48,
                right: compact ? 20 : null,
                bottom: compact ? 40 : 56,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (slide.title != null)
                        Text(
                          slide.title!,
                          style: (compact ? text.headlineMedium : text.displaySmall)?.copyWith(color: Colors.white),
                        ),
                      if (slide.subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(slide.subtitle!, style: text.titleMedium?.copyWith(color: Colors.white)),
                        ),
                      if (slide.buttonText != null && slide.link != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                            onPressed: () => _openLink(context, slide.link),
                            child: Text(slide.buttonText!),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 20 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: i == index ? 1 : .55),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
        ],
      );
}

// ---- Categories -------------------------------------------------------------

class _CategoriesStrip extends StatelessWidget {
  const _CategoriesStrip({required this.section});
  final CategoriesSection section;

  @override
  Widget build(BuildContext context) {
    final compact = WindowSize.of(context).isCompact;
    final diameter = compact ? 72.0 : 96.0;
    Widget tile(CategoryTile c) => _CategoryCircle(category: c, diameter: diameter);

    return _Titled(
      title: section.title ?? 'Shop by category',
      subtitle: section.subtitle,
      onViewAll: () => context.go(Routes.categories),
      child: compact
          ? SizedBox(
              height: diameter + 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: section.categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => tile(section.categories[i]),
              ),
            )
          : Wrap(
              spacing: 20,
              runSpacing: 16,
              children: section.categories.map(tile).toList(),
            ),
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  const _CategoryCircle({required this.category, required this.diameter});

  final CategoryTile category;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: diameter + 8,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(Routes.category(category.slug)),
        child: Column(
          children: [
            Container(
              width: diameter,
              height: diameter,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainer,
                border: Border.all(color: scheme.outlineVariant.withValues(alpha: .5)),
              ),
              child: AppImage(category.image),
            ),
            const SizedBox(height: 8),
            Text(
              category.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Product collection --------------------------------------------------

class _ProductCollection extends StatefulWidget {
  const _ProductCollection({required this.section});
  final ProductCollectionSection section;

  @override
  State<_ProductCollection> createState() => _ProductCollectionState();
}

class _ProductCollectionState extends State<_ProductCollection> {
  String? _tab;

  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final tabs = s.tabs;
    return _Titled(
      title: s.title ?? 'Featured',
      subtitle: s.subtitle,
      onViewAll: s.viewAllLink == null ? null : () => _openLink(context, s.viewAllLink),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tabs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in [const CollectionTab('all', 'All'), ...tabs])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t.label),
                          selected: (_tab ?? 'all') == t.key,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: (_tab ?? 'all') == t.key ? Theme.of(context).colorScheme.onPrimary : null,
                          ),
                          onSelected: (_) => setState(() => _tab = t.key),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ProductCarousel(products: s.productsFor(_tab == 'all' ? null : _tab)),
        ],
      ),
    );
  }
}

/// Horizontal product row. On phones the next card peeks in to hint at
/// scrolling; on tablets more cards fit per row.
class ProductCarousel extends StatelessWidget {
  const ProductCarousel({super.key, required this.products});

  final List<ProductSummary> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nothing here yet.')));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final spacing = width < 600 ? 10.0 : 16.0;
        final visible = productColumns(width) + (width < 600 ? .35 : .25);
        final cardWidth = (width - spacing * (visible.floor())) / visible;
        return SizedBox(
          height: productCardHeight(context, cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: products.length,
            separatorBuilder: (_, _) => SizedBox(width: spacing),
            itemBuilder: (_, i) => SizedBox(width: cardWidth, child: ProductCard(product: products[i])),
          ),
        );
      },
    );
  }
}

// ---- Flash sale ------------------------------------------------------------

class _FlashSale extends StatelessWidget {
  const _FlashSale({required this.section});
  final FlashSaleSection section;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(section.title ?? 'Flash sale', style: text.titleLarge),
                  if (section.endsIn != null) Countdown(remaining: section.endsIn!, compact: true),
                ],
              ),
            ),
            TextButton(onPressed: () => context.push(Routes.flashSale), child: const Text('View all')),
          ],
        ),
        if (section.subtitle != null)
          Text(section.subtitle!, style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        ProductCarousel(products: section.products),
      ],
    );
  }
}

// ---- Price bands -----------------------------------------------------------

class _PriceBands extends StatelessWidget {
  const _PriceBands({required this.section});
  final PriceBandsSection section;

  @override
  Widget build(BuildContext context) {
    final columns = WindowSize.of(context).isCompact ? 2 : 4;
    final text = Theme.of(context).textTheme;
    return _Titled(
      title: section.title ?? 'Shop by price',
      subtitle: section.subtitle,
      child: GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .82,
        children: [
          for (final band in section.bands)
            Card(
              child: InkWell(
                onTap: () => _openLink(context, band.link),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(band.image),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xCC000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (band.eyebrow != null && band.eyebrow!.isNotEmpty)
                            Text(band.eyebrow!, style: text.labelMedium?.copyWith(color: Colors.white70)),
                          Text(band.label, style: text.titleLarge?.copyWith(color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---- Deals -----------------------------------------------------------------

class _Deals extends StatelessWidget {
  const _Deals({required this.section});
  final DealsSection section;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return _Titled(
      title: section.title ?? 'Deals by category',
      subtitle: section.subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (section.tiles.isNotEmpty)
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: section.tiles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final t = section.tiles[i];
                  return SizedBox(
                    width: 220,
                    child: Card(
                      child: InkWell(
                        onTap: () => context.push(Routes.category(t.slug)),
                        child: Row(
                          children: [
                            SizedBox(width: 80, height: double.infinity, child: AppImage(t.image)),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                                    if (t.maxDiscount > 0)
                                      Text('Up to ${t.maxDiscount}% off',
                                          style: text.labelLarge?.copyWith(color: scheme.error)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (section.products.isNotEmpty) ...[
            const SizedBox(height: 16),
            ProductCarousel(products: section.products),
          ],
        ],
      ),
    );
  }
}

// ---- Promo banner ----------------------------------------------------------

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.section});
  final PromoBannerSection section;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    final text = Theme.of(context).textTheme;
    final fg = section.darkText ? Colors.black : Colors.white;
    final align = switch (section.position) {
      'center' => CrossAxisAlignment.center,
      'right' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: AspectRatio(
        aspectRatio: switch (size) {
          WindowSize.compact => 4 / 3.4,
          WindowSize.medium => 16 / 7,
          WindowSize.expanded => 16 / 5,
        },
        child: InkWell(
          onTap: section.link == null ? null : () => _openLink(context, section.link),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(size.isCompact ? section.mobileImage : section.desktopImage),
              if (!section.darkText) const ColoredBox(color: Color(0x55000000)),
              Padding(
                padding: EdgeInsets.all(size.isCompact ? 20 : 40),
                // Scales the text down rather than overflowing on short banners
                // or with large accessibility text.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: switch (section.position) {
                    'center' => Alignment.center,
                    'right' => Alignment.centerRight,
                    _ => Alignment.centerLeft,
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: align,
                  children: [
                    if (section.title != null)
                      Text(section.title!,
                          textAlign: section.position == 'center' ? TextAlign.center : TextAlign.start,
                          style: (size.isCompact ? text.headlineSmall : text.headlineLarge)?.copyWith(color: fg)),
                    if (section.subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(section.subtitle!, style: text.titleSmall?.copyWith(color: fg)),
                      ),
                    if (section.buttonText != null && section.link != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: fg,
                            foregroundColor: section.darkText ? Colors.white : Colors.black,
                          ),
                          onPressed: () => _openLink(context, section.link),
                          child: Text(section.buttonText!),
                        ),
                      ),
                  ],
                ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Reviews -----------------------------------------------------------------

class _Reviews extends StatelessWidget {
  const _Reviews({required this.section});
  final ReviewsSection section;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final cardWidth = WindowSize.of(context).isCompact ? 280.0 : 340.0;
    return _Titled(
      title: section.title ?? 'What our customers say',
      subtitle: section.total > 0
          ? '${section.average.toStringAsFixed(1)} out of 5 from ${section.total} reviews'
          : section.subtitle,
      child: SizedBox(
        height: 190,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: section.reviews.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final r = section.reviews[i];
            return SizedBox(
              width: cardWidth,
              child: Card(
                child: InkWell(
                  onTap: r.productSlug == null ? null : () => context.push(Routes.product(r.productSlug!)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RatingLine(rating: r.rating.toDouble()),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Text('“${r.comment}”', maxLines: 4, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                        ),
                        Row(
                          children: [
                            Flexible(child: Text(r.name, style: text.labelLarge, overflow: TextOverflow.ellipsis)),
                            if (r.verified) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.verified, size: 14, color: muted),
                              Text(' Verified', style: text.labelSmall?.copyWith(color: muted)),
                            ],
                          ],
                        ),
                        if (r.productTitle != null)
                          Text(r.productTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelSmall?.copyWith(color: muted)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---- Trust strip -----------------------------------------------------------

const _perkIcons = <String, IconData>{
  'local_shipping': Icons.local_shipping_outlined,
  'assignment_return': Icons.assignment_return_outlined,
  'payments': Icons.payments_outlined,
  'verified_user': Icons.verified_user_outlined,
};

class _TrustStrip extends StatelessWidget {
  const _TrustStrip({required this.section});
  final TrustStripSection section;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final columns = size.isCompact ? 2 : section.perks.length.clamp(1, 4);

    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: size.gutter, vertical: 20),
        child: LayoutBuilder(builder: (context, constraints) {
          final w = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final p in section.perks)
                SizedBox(
                  width: w,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(_perkIcons[p.icon] ?? Icons.check_circle_outline, color: scheme.onSurface),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.title, style: text.titleSmall),
                            Text(p.text, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

// ---- Blog posts ------------------------------------------------------------

class _BlogPosts extends StatelessWidget {
  const _BlogPosts({required this.section});
  final BlogPostsSection section;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = WindowSize.of(context).isCompact ? 260.0 : 320.0;
    return _Titled(
      title: section.title ?? 'From the blog',
      subtitle: section.subtitle,
      child: SizedBox(
        height: width * .56 + 110,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: section.posts.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final post = section.posts[i];
            return SizedBox(
              width: width,
              child: Card(
                child: InkWell(
                  onTap: () => _openLink(context, post.url),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(aspectRatio: 16 / 9, child: AppImage(post.image)),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(post.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                            if (post.date != null) Text(post.date!, style: text.labelSmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---- Brand logos -----------------------------------------------------------

class _BrandLogos extends StatelessWidget {
  const _BrandLogos({required this.section});
  final BrandLogosSection section;

  @override
  Widget build(BuildContext context) {
    return _Titled(
      title: section.title ?? 'Top brands',
      subtitle: section.subtitle,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final b in section.brands)
            SizedBox(
              width: 120,
              height: 64,
              child: Card(
                child: InkWell(
                  onTap: () => context.push(Routes.productsWith(ListingQuery(brands: {b.slug}))),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: b.logo == null
                        ? Center(child: Text(b.name, textAlign: TextAlign.center))
                        : AppImage(b.logo, fit: BoxFit.contain, semanticLabel: b.name),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
