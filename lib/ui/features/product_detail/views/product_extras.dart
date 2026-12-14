import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/repositories/cart_repository.dart';
import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../data/repositories/shop_repository.dart';
import '../../../../domain/models/cart_item.dart';
import '../../../../domain/models/extras.dart';
import '../../../../domain/models/product_detail.dart';
import '../../../../routing/routes.dart';
import '../../../../utils/result.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/countdown.dart';
import '../../../core/widgets/photo_picker.dart';
import '../../../core/widgets/price.dart';

void _snack(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

// ---- Flash sale banner ----------------------------------------------------

class FlashOfferBanner extends StatelessWidget {
  const FlashOfferBanner({super.key, required this.offer});
  final FlashOffer offer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(offer.name, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: scheme.onErrorContainer)),
          if (offer.endsIn != null) Countdown(remaining: offer.endsIn!, compact: true),
          if (offer.left != null && offer.left! <= 10)
            Text('Only ${offer.left} left at this price', style: TextStyle(color: scheme.onErrorContainer)),
        ],
      ),
    );
  }
}

// ---- Size guide and video ---------------------------------------------------

class SizeGuideButton extends StatelessWidget {
  const SizeGuideButton({super.key, required this.chart});
  final SizeChart chart;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          constraints: const BoxConstraints(maxWidth: 720),
          builder: (context) => _SizeChartSheet(chart: chart),
        ),
        icon: const Icon(Icons.straighten, size: 18),
        label: const Text('Size guide'),
      );
}

class _SizeChartSheet extends StatelessWidget {
  const _SizeChartSheet({required this.chart});
  final SizeChart chart;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chart.name, style: text.titleLarge),
          if (chart.unit != null) Text('Measurements in ${chart.unit}', style: text.bodySmall),
          const SizedBox(height: 12),
          if (chart.columns.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingTextStyle: text.titleSmall,
                columns: [for (final c in chart.columns) DataColumn(label: Text(c))],
                rows: [
                  for (final r in chart.rows)
                    DataRow(cells: [
                      for (var i = 0; i < chart.columns.length; i++) DataCell(Text(i < r.length ? r[i] : '')),
                    ]),
                ],
              ),
            ),
          if (chart.image != null) Padding(padding: const EdgeInsets.only(top: 12), child: AppImage(chart.image, fit: BoxFit.contain)),
          for (final tip in chart.tips)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lightbulb_outline, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(tip)),
              ]),
            ),
        ],
      ),
    );
  }
}

class VideoButton extends StatelessWidget {
  const VideoButton({super.key, required this.video});
  final ProductVideo video;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Watch video',
        icon: const Icon(Icons.play_circle_outline),
        onPressed: () => launchUrl(Uri.parse(video.url.replaceAll('autoplay=1', 'autoplay=0')), mode: LaunchMode.externalApplication),
      );
}

// ---- Compare --------------------------------------------------------------

class CompareButton extends StatelessWidget {
  const CompareButton({super.key, required this.productId});
  final int productId;

  @override
  Widget build(BuildContext context) {
    final compare = context.watch<CompareRepository>();
    final added = compare.contains(productId);
    return IconButton(
      tooltip: added ? 'Remove from compare' : 'Add to compare',
      icon: Badge(
        isLabelVisible: compare.count > 0,
        label: Text('${compare.count}'),
        child: Icon(added ? Icons.compare_arrows : Icons.compare_arrows_outlined, color: added ? Theme.of(context).colorScheme.primary : null),
      ),
      onPressed: () async {
        if (added) {
          compare.remove(productId);
          _snack(context, 'Removed from compare');
          return;
        }
        final allowed = await context.read<ShopRepository>().canCompare(productId);
        if (!context.mounted) return;
        if (allowed case Ok(value: false)) {
          _snack(context, 'This product can’t be compared.');
          return;
        }
        if (!compare.tryAdd(productId)) {
          _snack(context, 'You can compare up to 4 products. Remove one first.');
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Added to compare (${compare.count})'),
            action: compare.count >= 2 ? SnackBarAction(label: 'Compare', onPressed: () => GoRouter.of(context).push(Routes.compare)) : null,
          ));
      },
    );
  }
}

// ---- Back in stock ----------------------------------------------------------

class NotifyMeButton extends StatelessWidget {
  const NotifyMeButton({super.key, required this.productId, this.combinationId});
  final int productId;
  final int? combinationId;

  Future<void> _open(BuildContext context) async {
    final shop = context.read<ShopRepository>();
    final known = context.read<AuthRepository>().customer?.email;
    var email = known;
    if (email == null || email.isEmpty) {
      email = await showDialog<String>(context: context, builder: (_) => const _EmailDialog());
      if (email == null) return;
    }
    final result = await shop.notifyWhenInStock(productId: productId, combinationId: combinationId, email: email);
    if (!context.mounted) return;
    _snack(context, switch (result) {
      Ok(:final value) => value,
      Error(:final error) => error.toString(),
    });
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () => _open(context),
        icon: const Icon(Icons.notifications_active_outlined),
        label: const Text('Notify me when available'),
      );
}

class _EmailDialog extends StatefulWidget {
  const _EmailDialog();

  @override
  State<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends State<_EmailDialog> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Get a back-in-stock alert'),
        content: TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: 'Email', errorText: _error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(_c.text.trim())) {
                setState(() => _error = 'Enter a valid email');
                return;
              }
              Navigator.pop(context, _c.text.trim());
            },
            child: const Text('Notify me'),
          ),
        ],
      );
}

// ---- PIN code delivery check ----------------------------------------------

class PincodeCheck extends StatefulWidget {
  const PincodeCheck({super.key, required this.productId, this.combinationId});
  final int productId;
  final int? combinationId;

  @override
  State<PincodeCheck> createState() => _PincodeCheckState();
}

class _PincodeCheckState extends State<PincodeCheck> {
  final _c = TextEditingController();
  DeliveryEstimate? _result;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final pin = _c.text.trim();
    if (!RegExp(r'^[1-9]\d{5}$').hasMatch(pin)) {
      setState(() => _error = 'Enter a valid 6-digit PIN code');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await context.read<ShopRepository>().deliveryCheck(pincode: pin, productId: widget.productId, combinationId: widget.combinationId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value):
          _result = value;
        case Error(:final error):
          _error = error is ApiException ? (error.fieldErrors['pincode'] ?? error.message) : error.toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = _result;
    const green = Color(0xFF11823B);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Check delivery', style: text.titleSmall),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _c,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(hintText: 'Enter PIN code', prefixIcon: const Icon(Icons.location_on_outlined), errorText: _error, isDense: true),
              onSubmitted: (_) => _check(),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: _busy ? null : _check, child: const Text('Check')),
        ]),
        if (r != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: !r.serviceable
                ? Text(r.message ?? 'Delivery is not available here.', style: TextStyle(color: Theme.of(context).colorScheme.error))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (r.delivery != null) Text('${r.delivery}${r.place != null ? ' · ${r.place}' : ''}', style: text.bodyMedium?.copyWith(color: green)),
                    if (r.message != null && r.delivery == null) Text(r.message!),
                    if (r.shipping != null) Text(r.shipping!, style: text.bodySmall),
                    Text(r.cod ? 'Cash on delivery available' : 'Cash on delivery not available', style: text.bodySmall),
                    if (r.freeAbove != null) Text(r.freeAbove!, style: text.bodySmall),
                  ]),
          ),
      ],
    );
  }
}

// ---- Frequently bought together ------------------------------------------------

class BoughtTogether extends StatefulWidget {
  const BoughtTogether({super.key, required this.product, required this.mainPrice, required this.mainVariantId, required this.mainImage});
  final ProductDetail product;
  final double mainPrice;
  final int? mainVariantId;
  final String? mainImage;

  @override
  State<BoughtTogether> createState() => _BoughtTogetherState();
}

class _BoughtTogetherState extends State<BoughtTogether> {
  late final Set<int> _picked = {for (final t in widget.product.boughtTogether) if (t.available) t.productId};

  @override
  Widget build(BuildContext context) {
    final items = widget.product.boughtTogether;
    final total = widget.mainPrice + items.where((t) => _picked.contains(t.productId)).fold<double>(0, (s, t) => s + t.price);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Frequently bought together', style: text.titleMedium),
        const SizedBox(height: 8),
        for (final t in items)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _picked.contains(t.productId),
            onChanged: t.available ? (v) => setState(() => v == true ? _picked.add(t.productId) : _picked.remove(t.productId)) : null,
            secondary: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox.square(dimension: 48, child: AppImage(t.image))),
            title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(t.available ? [t.priceFormatted, ?t.label].join(' · ') : 'Out of stock'),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('Total with this item: ${formatMoney(context, total)}', style: text.titleSmall)),
          FilledButton.tonal(
            onPressed: _picked.isEmpty
                ? null
                : () {
                    final cart = context.read<CartRepository>();
                    for (final t in items.where((t) => _picked.contains(t.productId))) {
                      cart.add(CartItem(
                        productId: t.productId,
                        variantId: t.variantId,
                        slug: t.slug,
                        title: t.title,
                        variantName: t.label,
                        imageUrl: t.image,
                        unitPrice: t.price,
                        quantity: 1,
                      ));
                    }
                    _snack(context, 'Added ${_picked.length} item${_picked.length == 1 ? '' : 's'} to cart');
                  },
            child: Text('Add ${_picked.length} to cart'),
          ),
        ]),
      ],
    );
  }
}

// ---- Bundles ----------------------------------------------------------------

class BundleCard extends StatelessWidget {
  const BundleCard({super.key, required this.bundle});
  final Bundle bundle;

  void _add(BuildContext context) {
    final choice = bundle.items.where((i) => i.needsChoice && i.variantId == null).firstOrNull;
    if (choice != null) {
      _snack(context, 'Choose options for ${choice.title} first.');
      context.push(Routes.product(choice.slug));
      return;
    }
    final cart = context.read<CartRepository>();
    for (final i in bundle.items) {
      cart.add(CartItem(
        productId: i.productId,
        variantId: i.variantId,
        slug: i.slug,
        title: i.title,
        variantName: i.variant,
        imageUrl: i.image,
        unitPrice: i.price,
        quantity: i.quantity,
      ));
    }
    _snack(context, 'Bundle added. The discount applies in your cart at checkout.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(bundle.title, style: text.titleSmall)),
              if (bundle.discount > 0)
                Text('Save ${formatMoney(context, bundle.discount)}', style: text.labelLarge?.copyWith(color: scheme.error)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: bundle.items.length,
                separatorBuilder: (_, _) => const Center(child: Icon(Icons.add, size: 18)),
                itemBuilder: (_, i) => Tooltip(
                  message: bundle.items[i].title,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox.square(dimension: 64, child: AppImage(bundle.items[i].image)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text('Bundle price ${formatMoney(context, bundle.price)}', style: text.titleSmall)),
              FilledButton.tonal(onPressed: bundle.inStock ? () => _add(context) : null, child: Text(bundle.inStock ? 'Add bundle' : 'Out of stock')),
            ]),
          ],
        ),
      ),
    );
  }
}

// ---- Reviews ------------------------------------------------------------------

class ReviewsPreview extends StatefulWidget {
  const ReviewsPreview({super.key, required this.product});
  final ProductDetail product;

  @override
  State<ReviewsPreview> createState() => _ReviewsPreviewState();
}

class _ReviewsPreviewState extends State<ReviewsPreview> {
  List<Review> _reviews = const [];
  int _total = 0;

  @override
  void initState() {
    super.initState();
    if (widget.product.reviewStats.total > 0) _load();
  }

  Future<void> _load() async {
    final r = await context.read<ShopRepository>().reviews(widget.product.id);
    if (!mounted) return;
    if (r case Ok(:final value)) {
      setState(() {
        _reviews = value.reviews.take(3).toList();
        _total = value.total;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('Customer reviews', style: text.titleMedium)),
          if (p.reviewConfig.canReview)
            TextButton.icon(
              onPressed: () => showWriteReview(context, p.id),
              icon: const Icon(Icons.rate_review_outlined, size: 18),
              label: const Text('Write a review'),
            ),
        ]),
        if (p.reviewStats.total == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              p.reviewConfig.canReview ? 'No reviews yet. Be the first to review this product.' : 'No reviews yet.',
              style: text.bodyMedium,
            ),
          )
        else ...[
          for (final r in _reviews) ReviewTile(review: r),
          if (_total > _reviews.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => context.push(Routes.reviews(p.slug), extra: p), child: Text('See all $_total reviews')),
            ),
        ],
        if (!p.reviewConfig.canReview && p.reviewConfig.enabled && p.reviewConfig.requirePurchase && p.reviewStats.total == 0)
          Text('Only customers who bought this item can review it.', style: text.bodySmall),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            RatingLine(rating: review.rating.toDouble()),
            const SizedBox(width: 8),
            Flexible(child: Text(review.author, style: text.labelLarge, overflow: TextOverflow.ellipsis)),
            if (review.verified) ...[
              const SizedBox(width: 6),
              Icon(Icons.verified, size: 14, color: muted),
              Text(' Verified', style: text.labelSmall?.copyWith(color: muted)),
            ],
          ]),
          const SizedBox(height: 4),
          Text(review.comment, style: text.bodyMedium),
          if (review.images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, children: [
                for (final img in review.images.take(4))
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox.square(dimension: 56, child: AppImage(img))),
              ]),
            ),
          if (review.date != null) Text(review.date!, style: text.labelSmall?.copyWith(color: muted)),
        ],
      ),
    );
  }
}

Future<void> showWriteReview(BuildContext context, int productId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _WriteReview(productId: productId, shop: context.read<ShopRepository>()),
      ),
    );

class _WriteReview extends StatefulWidget {
  const _WriteReview({required this.productId, required this.shop});
  final int productId;
  final ShopRepository shop;

  @override
  State<_WriteReview> createState() => _WriteReviewState();
}

class _WriteReviewState extends State<_WriteReview> {
  final _comment = TextEditingController();
  int _rating = 0;
  List<String> _photos = const [];
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      setState(() => _error = 'Choose a star rating.');
      return;
    }
    if (_comment.text.trim().length < 10) {
      setState(() => _error = 'Write at least 10 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.shop.submitReview(productId: widget.productId, rating: _rating, comment: _comment.text, photos: _photos);
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        Navigator.pop(context);
        _snack(context, value);
      case Error(:final error):
        setState(() {
          _busy = false;
          _error = error is ApiException && error.fieldErrors.isNotEmpty ? error.fieldErrors.values.first : error.toString();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Write a review', style: text.titleLarge),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  iconSize: 36,
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: const Color(0xFFF5A623)),
                ),
            ],
          ),
          TextField(
            controller: _comment,
            maxLines: 4,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'What did you like or dislike?'),
          ),
          Text('Add photos (optional)', style: text.labelLarge),
          const SizedBox(height: 6),
          PhotoPicker(photos: _photos, onChanged: (p) => setState(() => _photos = p)),
          const SizedBox(height: 8),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Submit review'),
          ),
        ],
      ),
    );
  }
}
