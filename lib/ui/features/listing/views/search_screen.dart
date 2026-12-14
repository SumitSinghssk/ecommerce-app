import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/catalog.dart';
import '../../../../domain/models/product.dart';
import '../../../../routing/routes.dart';
import '../../../../utils/result.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../view_models/listing_view_model.dart';
import 'listing_view.dart';

/// Search tab. Results update as the shopper types (debounced); before a
/// search, it suggests categories to browse.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.store});

  final StoreRepository store;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  ListingViewModel? _results;
  List<CategoryNode> _categories = const [];

  /// Quick suggestions while typing; null when there is no query yet.
  List<ProductSummary>? _suggestions;
  bool _suggesting = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    widget.store.categories().then((r) {
      if (!mounted) return;
      if (r case Ok(:final value)) setState(() => _categories = value);
    });
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    // Typing again leaves the full results and goes back to suggestions.
    if (_results != null) {
      _results!.dispose();
      _results = null;
    }
    final q = text.trim();
    if (q.length < 2) {
      setState(() {
        _suggestions = null;
        _suggesting = false;
      });
      return;
    }
    setState(() => _suggesting = true);
    _debounce = Timer(const Duration(milliseconds: 250), () => _suggest(q));
  }

  Future<void> _suggest(String q) async {
    final request = ++_request;
    final result = await widget.store.suggest(q);
    if (!mounted || request != _request || _results != null) return;
    setState(() {
      _suggesting = false;
      _suggestions = switch (result) {
        Ok(:final value) => value,
        Error() => const [],
      };
    });
  }

  /// Full results with filters and sort.
  void _search([String? text]) {
    _debounce?.cancel();
    final q = (text ?? _controller.text).trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    if (_results != null) {
      _results!.apply(_results!.query.copyWith(search: q));
    } else {
      setState(() => _results = ListingViewModel(store: widget.store, query: ListingQuery(search: q))..load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    _results?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final suggestions = _suggestions;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: WindowSize.of(context).gutter,
        title: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Search products, brands…',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _controller.clear();
                        _onChanged('');
                        _focus.requestFocus();
                      },
                    ),
            ),
          ),
        ),
        bottom: _suggesting ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      ),
      body: results != null
          ? MaxWidth(
              maxWidth: 1600,
              child: ListingView(viewModel: results, emptyMessage: 'Check the spelling or try a more general word.'),
            )
          : suggestions != null
              ? _SuggestionList(
                  query: _controller.text.trim(),
                  products: suggestions,
                  onSeeAll: _search,
                )
              : _Suggestions(categories: _categories),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({required this.query, required this.products, required this.onSeeAll});

  final String query;
  final List<ProductSummary> products;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MaxWidth(
      maxWidth: 760,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ListTile(
            leading: const Icon(Icons.search),
            title: Text('See all results for “$query”'),
            trailing: const Icon(Icons.north_west, size: 18),
            onTap: onSeeAll,
          ),
          const Divider(),
          if (products.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('No matching products. Try another word.'))
          else
            for (final p in products)
              ListTile(
                onTap: () => context.push(Routes.product(p.slug)),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.square(dimension: 48, child: AppImage(p.image?.url)),
                ),
                title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text([?p.brand, ?p.category].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(p.priceFormatted, style: text.titleSmall),
              ),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.categories});
  final List<CategoryNode> categories;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final gutter = WindowSize.of(context).gutter;
    return ListView(
      padding: EdgeInsets.all(gutter),
      children: [
        Text('Browse categories', style: text.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in categories)
              ActionChip(
                avatar: c.image == null
                    ? null
                    : CircleAvatar(child: ClipOval(child: SizedBox.expand(child: AppImage(c.image)))),
                label: Text(c.name),
                onPressed: () => context.push(Routes.category(c.slug)),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Popular searches', style: text.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, sort) in [('New arrivals', 'latest'), ('Top rated', 'top_rated'), ('Lowest price', 'price_low_high')])
              ActionChip(
                label: Text(label),
                onPressed: () => context.push(Routes.productsWith(ListingQuery(sort: sort))),
              ),
          ],
        ),
      ],
    );
  }
}
