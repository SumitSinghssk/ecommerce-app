import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../data/repositories/shop_repository.dart';
import '../../../../domain/models/extras.dart';
import '../../../../routing/routes.dart';
import '../../../../utils/result.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/states.dart';
import 'product_extras.dart';

// ---- All reviews ------------------------------------------------------------

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.productId, required this.title, this.canReview = false});
  final int productId;
  final String title;
  final bool canReview;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  final _reviews = <Review>[];
  int? _stars;
  int _page = 0;
  bool _more = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next({bool reset = false}) async {
    if (_loading || (!_more && !reset)) return;
    setState(() {
      _loading = true;
      if (reset) {
        _reviews.clear();
        _page = 0;
        _more = true;
      }
    });
    final r = await context.read<ShopRepository>().reviews(widget.productId, page: _page + 1, stars: _stars);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (r) {
        case Ok(:final value):
          _page = value.currentPage;
          _more = value.hasMore;
          _reviews.addAll(value.reviews);
        case Error(:final error):
          _error = error.toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final gutter = WindowSize.of(context).gutter;
    return Scaffold(
      appBar: AppBar(title: Text('Reviews · ${widget.title}', overflow: TextOverflow.ellipsis)),
      floatingActionButton: widget.canReview
          ? FloatingActionButton.extended(
              onPressed: () => showWriteReview(context, widget.productId),
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Write a review'),
            )
          : null,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400) _next();
          return false;
        },
        child: MaxWidth(
          maxWidth: 800,
          child: ListView(
            padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 96),
            children: [
              Wrap(spacing: 8, children: [
                for (final s in [null, 5, 4, 3, 2, 1])
                  ChoiceChip(
                    label: Text(s == null ? 'All' : '$s★'),
                    selected: _stars == s,
                    showCheckmark: false,
                    labelStyle: TextStyle(color: _stars == s ? Theme.of(context).colorScheme.onPrimary : null),
                    onSelected: (_) {
                      _stars = s;
                      _next(reset: true);
                    },
                  ),
              ]),
              const SizedBox(height: 8),
              if (_reviews.isEmpty && !_loading)
                MessageView(icon: Icons.reviews_outlined, title: _error ?? 'No reviews here yet')
              else
                for (final r in _reviews) ...[ReviewTile(review: r), const Divider()],
              if (_loading) const LoadingView(),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Compare ---------------------------------------------------------------

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  Result<CompareTable>? _table;
  late final CompareRepository _compare = context.read<CompareRepository>();
  List<int> _shown = const [];

  @override
  void initState() {
    super.initState();
    _compare.addListener(_onChange);
    _load();
  }

  void _onChange() {
    if (_compare.ids.join(',') != _shown.join(',')) _load();
  }

  Future<void> _load() async {
    _shown = _compare.ids.reversed.toList();
    if (_shown.isEmpty) {
      setState(() => _table = const Ok(CompareTable(products: [], rows: [])));
      return;
    }
    final r = await context.read<ShopRepository>().compare(_shown);
    if (mounted) setState(() => _table = r);
  }

  @override
  void dispose() {
    _compare.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final colWidth = WindowSize.of(context).isCompact ? 150.0 : 220.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare'),
        actions: [
          if (_compare.count > 0)
            TextButton(onPressed: () => List.of(_compare.ids).forEach(_compare.remove), child: const Text('Clear all')),
        ],
      ),
      body: switch (_table) {
        null => const LoadingView(),
        Error(:final error) => ErrorView(message: error.toString(), onRetry: _load),
        Ok(:final value) when value.products.length < 2 => MessageView(
            icon: Icons.compare_arrows,
            title: value.products.isEmpty ? 'Nothing to compare yet' : 'Add one more product',
            message: 'Tap the compare icon on a product page to add it (up to ${value.max}).',
            actionLabel: 'Browse products',
            onAction: () => context.go(Routes.categories),
          ),
        Ok(:final value) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: FixedColumnWidth(colWidth),
                columnWidths: const {0: FixedColumnWidth(120)},
                border: TableBorder(horizontalInside: BorderSide(color: scheme.outlineVariant)),
                children: [
                  TableRow(children: [
                    const SizedBox.shrink(),
                    for (final p in value.products)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Stack(children: [
                            InkWell(
                              onTap: () => context.push(Routes.product(p.slug)),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: AspectRatio(aspectRatio: 1, child: AppImage(p.image?.url)),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: IconButton(
                                tooltip: 'Remove',
                                style: IconButton.styleFrom(backgroundColor: scheme.surfaceContainerLowest),
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => _compare.remove(p.id),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 6),
                          Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                        ]),
                      ),
                  ]),
                  for (final row in value.rows)
                    TableRow(
                      decoration: row.differs ? BoxDecoration(color: scheme.surfaceContainerLow) : null,
                      children: [
                        Padding(padding: const EdgeInsets.all(10), child: Text(row.label, style: text.labelLarge)),
                        for (var i = 0; i < value.products.length; i++)
                          Padding(padding: const EdgeInsets.all(10), child: Text(i < row.values.length ? row.values[i] : '—')),
                      ],
                    ),
                ],
              ),
            ),
          ),
      },
    );
  }
}
