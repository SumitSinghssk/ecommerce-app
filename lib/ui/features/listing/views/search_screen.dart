import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/catalog.dart';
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
  List<CategoryNode> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    widget.store.categories().then((r) {
      if (!mounted) return;
      if (r case Ok(:final value)) setState(() => _suggestions = value);
    });
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(text));
    setState(() {}); // Update the clear button.
  }

  void _search(String text) {
    final q = text.trim();
    if (q.length < 2) {
      if (_results != null) {
        _results!.dispose();
        setState(() => _results = null);
      }
      return;
    }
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
    return Scaffold(
      appBar: AppBar(
        titleSpacing: WindowSize.of(context).gutter,
        title: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            autofocus: false,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: (t) {
              _debounce?.cancel();
              _search(t);
            },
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
      ),
      body: results == null
          ? _Suggestions(categories: _suggestions)
          : MaxWidth(
              maxWidth: 1600,
              child: ListingView(
                viewModel: results,
                emptyMessage: 'Check the spelling or try a more general word.',
              ),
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
