import '../../domain/models/catalog.dart';
import '../../domain/models/extras.dart';
import '../../domain/models/home_section.dart';
import '../../domain/models/product.dart';
import '../../domain/models/product_detail.dart';
import '../../domain/models/store_config.dart';
import 'json.dart';

/// Converts `/api/v1` JSON into domain models. All backend field names are
/// confined to this file.
abstract final class Mappers {
  static StoreConfig config(Json json) {
    final site = asMap(json['site']);
    final currency = asMap(json['currency']);
    final store = asMap(json['store']);
    final theme = asMap(json['theme']);
    final colors = <String, String>{
      ...BrandTheme.fallback.colors,
      for (final e in asMap(theme['colors']).entries)
        if (asStringOrNull(e.value) != null) e.key: e.value.toString(),
    };

    return StoreConfig(
      siteName: asString(site['name'], 'Store'),
      siteUrl: asString(site['url']),
      logoUrl: asStringOrNull(site['logo']),
      phones: asStringList(site['phones']),
      emails: asStringList(site['emails']),
      currencyCode: asString(currency['code'], 'INR'),
      currencySymbol: asString(currency['symbol'], '₹'),
      currencyDecimals: asInt(currency['decimals'], 2),
      currencyRate: asDouble(currency['rate'], 1) <= 0 ? 1 : asDouble(currency['rate'], 1),
      currencySwitchable: asBool(currency['switchable']),
      facts: StoreFacts(
        freeShippingFrom: asDoubleOrNull(store['free_shipping_from']),
        deliveryDays: asStringOrNull(store['delivery_days']),
        returnsEnabled: asBool(store['returns_enabled']),
        returnDays: asInt(store['return_days']),
        cod: asBool(store['cod']),
      ),
      theme: BrandTheme(
        colors: colors,
        headingFont: asStringOrNull(theme['heading_font']),
        bodyFont: asStringOrNull(theme['body_font']),
        headingWeight: asInt(theme['heading_weight'], 600),
      ),
    );
  }

  static ProductImage? image(Object? json) {
    if (json is String) return json.isEmpty ? null : ProductImage(url: json);
    final m = asMap(json);
    final url = asStringOrNull(m['url'] ?? m['path']);
    if (url == null) return null;
    return ProductImage(
      url: url,
      alt: asString(m['alt'] ?? m['alt_text']),
      width: asIntOrNull(m['width']),
      height: asIntOrNull(m['height']),
    );
  }

  static ProductSummary productCard(Json j) => ProductSummary(
        id: asInt(j['id']),
        slug: asString(j['slug']),
        title: asString(j['title']),
        brand: asStringOrNull(j['brand']),
        category: asStringOrNull(j['category']),
        image: image(j['image']),
        hoverImage: image(j['hover_image']),
        price: asDouble(j['price']),
        priceFormatted: asString(j['price_formatted']),
        regularPrice: asDoubleOrNull(j['regular_price']),
        regularPriceFormatted: asStringOrNull(j['regular_price_formatted']),
        discountPercentage: asIntOrNull(j['discount_percentage']),
        outOfStock: asBool(j['out_of_stock']),
        lowStock: asBool(j['low_stock']),
        hasVariants: asBool(j['has_variants']),
        variantCombinationId: asIntOrNull(j['variant_combination_id']),
        rating: asDouble(j['rating']),
        reviewsCount: asInt(j['reviews_count']),
        isNew: asBool(j['is_new']),
        isBestseller: asBool(j['is_bestseller']),
        isFlash: asBool(j['flash']),
      );

  static List<ProductSummary> productCards(Object? list) =>
      asMapList(list).map(productCard).toList();

  // ---- Home --------------------------------------------------------------

  static List<HomeSection> homeSections(Json json) =>
      asMapList(json['sections']).map(homeSection).whereType<HomeSection>().toList();

  static HomeSection? homeSection(Json s) {
    final id = asString(s['id']);
    final title = asStringOrNull(s['title']);
    final subtitle = asStringOrNull(s['subtitle']);

    switch (asString(s['type'])) {
      case 'hero':
        final slides = asMapList(s['slides'])
            .map((b) {
              final desktop = asStringOrNull(b['desktop_image']);
              final mobile = asStringOrNull(b['mobile_image']) ?? desktop;
              if (desktop == null && mobile == null) return null;
              return BannerSlide(
                id: asInt(b['id']),
                desktopImage: desktop ?? mobile!,
                mobileImage: mobile ?? desktop!,
                title: asStringOrNull(b['title']),
                subtitle: asStringOrNull(b['subtitle']),
                buttonText: asStringOrNull(b['button_text']),
                link: asStringOrNull(b['link']),
                alt: asStringOrNull(b['alt']),
              );
            })
            .whereType<BannerSlide>()
            .toList();
        if (slides.isEmpty) return null;
        final delay = asInt(s['delay'], 5500);
        return HeroSection(
          id: id,
          slides: slides,
          autoplay: s['autoplay'] == null || asBool(s['autoplay']),
          delay: Duration(milliseconds: delay < 1500 ? 5500 : delay),
        );

      case 'categories':
        final cats = asMapList(s['categories'])
            .map((c) => CategoryTile(
                  name: asString(c['name']),
                  slug: asString(c['slug']),
                  image: asStringOrNull(c['image']) ?? asStringOrNull(c['icon']),
                  count: asInt(c['count']),
                ))
            .toList();
        return cats.isEmpty ? null : CategoriesSection(id: id, title: title, subtitle: subtitle, categories: cats);

      case 'product-collection':
        final products = productCards(s['products']);
        if (products.isEmpty) return null;
        final panels = <String, List<int>>{};
        asMap(s['panels']).forEach((key, value) {
          if (value is List) panels[key] = value.map(asInt).toList();
        });
        return ProductCollectionSection(
          id: id,
          title: title,
          subtitle: subtitle,
          products: products,
          viewAllLink: asStringOrNull(s['view_all']),
          tabs: asMapList(s['tabs'])
              .map((t) => CollectionTab(asString(t['key']), asString(t['label'])))
              .toList(),
          panels: panels,
        );

      case 'price-bands':
        final bands = asMapList(s['bands'])
            .map((b) => PriceBand(
                  label: asString(b['label']),
                  link: asString(b['url']),
                  eyebrow: asStringOrNull(b['eyebrow']),
                  image: image(b['image'])?.url,
                ))
            .toList();
        return bands.isEmpty ? null : PriceBandsSection(id: id, title: title, subtitle: subtitle, bands: bands);

      case 'deals':
        return DealsSection(
          id: id,
          title: title,
          subtitle: subtitle,
          tiles: asMapList(s['tiles'])
              .map((t) => DealTile(
                    name: asString(t['name']),
                    slug: asString(t['slug']),
                    maxDiscount: asInt(t['max_discount']),
                    items: asInt(t['items']),
                    image: asStringOrNull(t['image']),
                  ))
              .toList(),
          products: productCards(s['products']),
        );

      case 'promo-banner':
        final desktop = asStringOrNull(s['desktop_image']);
        final mobile = asStringOrNull(s['mobile_image']) ?? desktop;
        if (desktop == null && mobile == null) return null;
        return PromoBannerSection(
          id: id,
          title: title,
          subtitle: subtitle,
          desktopImage: desktop ?? mobile!,
          mobileImage: mobile ?? desktop!,
          buttonText: asStringOrNull(s['button_text']),
          link: asStringOrNull(s['link']),
          position: asString(s['position'], 'left'),
          darkText: asString(s['theme']) == 'light',
        );

      case 'reviews':
        final reviews = asMapList(s['reviews'])
            .map((r) => CustomerReview(
                  name: asString(r['name'], 'Customer'),
                  rating: asInt(r['rating']),
                  comment: asString(r['comment']),
                  verified: asBool(r['verified']),
                  productTitle: asStringOrNull(asMap(r['product'])['title']),
                  productSlug: asStringOrNull(asMap(r['product'])['slug']),
                ))
            .toList();
        return reviews.isEmpty
            ? null
            : ReviewsSection(
                id: id,
                title: title,
                subtitle: subtitle,
                reviews: reviews,
                average: asDouble(s['average']),
                total: asInt(s['total']),
              );

      case 'trust-strip':
        final perks = asMapList(s['perks'])
            .map((p) => TrustPerk(
                  icon: asString(p['icon']),
                  title: asString(p['title']),
                  text: asString(p['text']),
                ))
            .toList();
        return perks.isEmpty ? null : TrustStripSection(id: id, perks: perks);

      case 'blog-posts':
        final posts = asMapList(s['posts'])
            .map((p) => BlogPost(
                  title: asString(p['title']),
                  url: asString(p['url']),
                  excerpt: asStringOrNull(p['excerpt']),
                  image: asStringOrNull(p['image']),
                  date: asStringOrNull(p['date']),
                ))
            .toList();
        return posts.isEmpty ? null : BlogPostsSection(id: id, title: title, subtitle: subtitle, posts: posts);

      case 'brand-logos':
        final brands = asMapList(s['brands'])
            .map((b) => BrandLogo(
                  name: asString(b['name']),
                  slug: asString(b['slug']),
                  logo: asStringOrNull(b['logo']),
                ))
            .toList();
        return brands.isEmpty ? null : BrandLogosSection(id: id, title: title, subtitle: subtitle, brands: brands);

      case 'flash-sale':
        final products = productCards(s['products']);
        if (products.isEmpty) return null;
        final ends = asIntOrNull(s['ends_in']);
        return FlashSaleSection(
          id: id,
          title: title ?? 'Flash sale',
          subtitle: subtitle,
          products: products,
          endsIn: ends == null ? null : Duration(seconds: ends),
        );

      case 'recently-viewed':
        return RecentlyViewedSection(id: id, title: title, subtitle: subtitle, limit: asInt(s['limit'], 8));

      default:
        // Unknown or web-only section types are skipped, so a newer backend
        // never breaks an older app build.
        return null;
    }
  }

  // ---- Catalog -----------------------------------------------------------

  static CategoryNode category(Json c) => CategoryNode(
        id: asInt(c['id']),
        name: asString(c['name']),
        slug: asString(c['slug']),
        image: asStringOrNull(c['image']),
        icon: asStringOrNull(c['icon']),
        count: asInt(c['count']),
        description: asStringOrNull(c['description']),
        children: asMapList(c['children']).map(category).toList(),
      );

  static ListingPage listing(Json json) {
    final pagination = asMap(json['pagination']);
    final filters = asMap(json['filters']);
    final category = asMap(json['category']);
    final priceRange = asMap(filters['price_range']);

    List<FacetValue> facet(Object? list, {String valueKey = 'slug', String labelKey = 'name'}) =>
        asMapList(list)
            .map((f) => FacetValue(
                  value: asString(f[valueKey]),
                  label: asString(f[labelKey], asString(f[valueKey])),
                  count: asInt(f['count']),
                ))
            .where((f) => f.value.isNotEmpty)
            .toList();

    return ListingPage(
      products: productCards(json['products']),
      currentPage: asInt(pagination['current_page'], 1),
      lastPage: asInt(pagination['last_page'], 1),
      total: asInt(pagination['total']),
      sortOptions: asMapList(json['sort_options'])
          .map((o) => SortOption(asString(o['key']), asString(o['label'])))
          .toList(),
      facets: ListingFacets(
        total: asInt(filters['total']),
        priceMin: asInt(priceRange['min']),
        priceMax: asInt(priceRange['max']),
        inStockCount: asInt(asMap(filters['stock'])['in_stock']),
        brands: facet(filters['brands']),
        tags: facet(filters['tags']),
        ratings: asMapList(filters['ratings'])
            .map((r) => FacetValue(
                  value: asString(r['value']),
                  label: '${asString(r['value'])}★ & up',
                  count: asInt(r['count']),
                ))
            .toList(),
        categories: asMapList(asMap(filters['categories'])['items'])
            .map((c) => FacetValue(
                  value: asString(c['slug']),
                  label: asString(c['name']),
                  count: asInt(c['count']),
                ))
            .where((c) => c.value.isNotEmpty)
            .toList(),
        variants: asMapList(filters['variants'])
            .map((v) {
              final counts = asMap(v['counts']);
              return FacetGroup(
                key: asString(v['key'], asString(v['name']).toLowerCase()),
                label: asString(v['name'], asString(v['key'])),
                isColour: asBool(v['is_colour']),
                values: asStringList(v['options'])
                    .map((o) => FacetValue(value: o, label: o, count: asInt(counts[o])))
                    .toList(),
              );
            })
            .where((g) => g.values.length > 1)
            .toList(),
        specs: asMapList(filters['specifications'])
            .map((spec) => FacetGroup(
                  key: asString(spec['name']),
                  label: asString(spec['name']),
                  values: asMapList(spec['values'])
                      .map((v) => FacetValue(value: asString(v['value']), label: asString(v['value']), count: asInt(v['count'])))
                      .where((v) => v.value.isNotEmpty)
                      .toList(),
                ))
            .where((g) => g.key.isNotEmpty && g.values.isNotEmpty)
            .toList(),
      ),
      title: asStringOrNull(category['name']),
      description: asStringOrNull(category['description']),
      breadcrumbs: asMapList(json['breadcrumbs']).map((b) => asString(b['name'])).toList(),
    );
  }

  static ProductDetail productDetail(Json json) {
    final p = asMap(json['product']);
    final active = asMap(p['active']);
    final catalog = asMap(json['catalog']);
    final stats = asMap(json['review_stats']);
    final review = asMap(json['review_config']);
    final sizeChart = asMap(catalog['size_chart']);
    final video = asMap(p['video']);
    final flash = asMap(p['flash_sale']);

    final images = asMapList(p['base_images']).map(image).whereType<ProductImage>().toList();

    final variants = asMapList(p['variants'])
        .map((v) => Variant(
              id: asInt(v['id']),
              name: asString(v['name']),
              type: asString(v['type'], 'text'),
              options: asMapList(v['options'])
                  .map((o) => VariantOption(
                        id: asInt(o['id']),
                        name: asString(o['name']),
                        images: asMapList(o['images']).map(image).whereType<ProductImage>().toList(),
                      ))
                  .toList(),
            ))
        .where((v) => v.options.isNotEmpty)
        .toList();

    final combinations = asMapList(p['combinations']).map((c) {
      final raw = c['combination'];
      final optionIds = <int>{
        if (raw is List)
          for (final item in raw) item is Map ? asInt(item['option_id'] ?? item['id']) : asInt(item)
        else if (raw is String)
          for (final part in raw.split('-')) asInt(part),
      };
      final regular = asDoubleOrNull(c['regular_price']);
      final price = asDouble(c['selling_price']);
      return VariantCombination(
        id: asInt(c['id']),
        optionIds: optionIds,
        price: price,
        priceFormatted: asString(c['selling_price_formatted']),
        regularPrice: regular != null && regular > price ? regular : null,
        regularPriceFormatted: regular != null && regular > price ? asStringOrNull(c['regular_price_formatted']) : null,
        quantity: asInt(c['quantity']),
        isAvailable: asBool(c['is_available']),
        sku: asStringOrNull(c['sku']),
      );
    }).toList();

    final defaultSelection = <int, int>{};
    asMap(p['default_selection']).forEach((k, v) => defaultSelection[asInt(k)] = asInt(v));

    final dist = <int, int>{};
    asMap(stats['rating_distribution']).forEach((k, v) => dist[asInt(k)] = asInt(v));
    if (stats['rating_distribution'] is List) {
      final list = stats['rating_distribution'] as List;
      for (var i = 0; i < list.length; i++) {
        dist[i + 1] = asInt(list[i]);
      }
    }

    final price = asDouble(active['selling_price'] ?? p['base_selling_price']);
    final regular = asDoubleOrNull(active['regular_price'] ?? p['base_regular_price']);
    final hasDiscount = regular != null && regular > price;
    final returns = asMap(active['returns'] ?? p['base_returns']);

    return ProductDetail(
      id: asInt(p['id']),
      slug: asString(p['slug']),
      title: asString(p['title']),
      descriptionHtml: asString(p['description']),
      images: images,
      price: price,
      priceFormatted: asString(active['selling_price_formatted'] ?? p['base_selling_price_formatted']),
      regularPrice: hasDiscount ? regular : null,
      regularPriceFormatted: hasDiscount
          ? asStringOrNull(active['regular_price_formatted'] ?? p['base_regular_price_formatted'])
          : null,
      quantity: asInt(active['quantity'] ?? p['base_quantity']),
      category: asStringOrNull(p['category']),
      brand: asStringOrNull(asMap(catalog['brand'])['name']),
      variants: variants,
      combinations: combinations,
      defaultSelection: defaultSelection,
      specs: asMapList(catalog['specifications'])
          .map((s) => Spec(asString(s['name']), asString(s['value'])))
          .toList(),
      breadcrumb: asMapList(catalog['breadcrumb'])
          .map((c) => Crumb(asString(c['name']), asStringOrNull(c['slug'])))
          .toList(),
      reviewStats: ReviewStats(
        average: asDouble(stats['average_rating']),
        total: asInt(stats['total_reviews']),
        distribution: dist,
      ),
      related: productCards(json['related']),
      returnsLabel: asStringOrNull(returns['label']),
      soldThisWeek: asInt(catalog['sold_this_week']),
      isBestseller: asBool(catalog['is_bestseller']),
      url: asStringOrNull(json['url']),
      sizeChart: sizeChart.isEmpty
          ? null
          : SizeChart(
              name: asString(sizeChart['name'], 'Size guide'),
              unit: asStringOrNull(sizeChart['unit']),
              columns: asStringList(sizeChart['columns']),
              rows: [
                for (final row in (sizeChart['rows'] as List? ?? const []))
                  if (row is List) row.map((c) => asString(c)).toList() else if (row is Map) row.values.map((c) => asString(c)).toList(),
              ],
              tips: asStringList(sizeChart['tips']),
              image: asStringOrNull(sizeChart['image']),
            ),
      video: asStringOrNull(video['src']) == null
          ? null
          : ProductVideo(url: asString(video['src']), embedded: asString(video['type']) == 'embed'),
      flash: flash.isEmpty
          ? null
          : FlashOffer(
              name: asString(flash['name'], 'Flash sale'),
              banner: asStringOrNull(flash['banner']),
              endsIn: asIntOrNull(flash['ends_in']) == null ? null : Duration(seconds: asInt(flash['ends_in'])),
              left: asIntOrNull(flash['left']),
            ),
      boughtTogether: asMapList(json['bought_together'])
          .map((t) => TogetherItem(
                productId: asInt(t['id']),
                variantId: asIntOrNull(t['variant_id']),
                title: asString(t['title']),
                slug: asString(t['slug']),
                price: asDouble(t['price']),
                priceFormatted: asString(t['price_formatted']),
                label: asStringOrNull(t['label']),
                image: asStringOrNull(t['image']),
                available: asBool(t['available']),
              ))
          .toList(),
      bundles: asMapList(json['bundles'])
          .map((b) => Bundle(
                id: asInt(b['id']),
                title: asString(b['title'], 'Bundle'),
                price: asDouble(b['price']),
                discount: asDouble(b['discount']),
                inStock: b['in_stock'] == null || asBool(b['in_stock']),
                needsChoice: asBool(b['needs_choice']),
                items: asMapList(b['items'])
                    .map((i) => BundleItem(
                          productId: asInt(i['product_id']),
                          variantId: asIntOrNull(i['variant_id']),
                          title: asString(i['title']),
                          slug: asString(i['slug']),
                          variant: asStringOrNull(i['variant']),
                          image: asStringOrNull(i['image']),
                          quantity: asInt(i['quantity'], 1),
                          price: asDouble(i['price']),
                          available: i['available'] == null || asBool(i['available']),
                          needsChoice: asBool(i['needs_choice']),
                        ))
                    .toList(),
              ))
          .where((b) => b.items.isNotEmpty)
          .toList(),
      reviewConfig: ReviewConfig(
        enabled: review['enabled'] == null || asBool(review['enabled']),
        canReview: asBool(review['can_review']),
        requirePurchase: asBool(review['require_purchase']),
        loggedIn: asBool(review['logged_in']),
      ),
    );
  }
}
