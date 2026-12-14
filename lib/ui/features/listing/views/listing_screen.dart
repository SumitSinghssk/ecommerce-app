import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../view_models/listing_view_model.dart';
import 'listing_view.dart';

/// Full-screen listing: a category page, or a filtered product list opened
/// from a banner / "view all" link.
class ListingScreen extends StatefulWidget {
  const ListingScreen({super.key, required this.viewModel, this.fallbackTitle = 'Products'});

  final ListingViewModel viewModel;
  final String fallbackTitle;

  @override
  State<ListingScreen> createState() => _ListingScreenState();
}

class _ListingScreenState extends State<ListingScreen> {
  /// The view model from the first build; later router rebuilds pass new
  /// instances that must not replace the loaded one.
  late final _vm = widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: vm,
          builder: (_, _) => Text(vm.title ?? widget.fallbackTitle),
        ),
        actions: [
          IconButton(tooltip: 'Search', onPressed: () => context.go(Routes.search), icon: const Icon(Icons.search)),
          IconButton(tooltip: 'Cart', onPressed: () => context.go(Routes.cart), icon: const Icon(Icons.shopping_bag_outlined)),
        ],
      ),
      body: MaxWidth(
        maxWidth: 1600,
        child: ListingView(
          viewModel: vm,
          showCategoryFilter: vm.categorySlug == null,
          header: ListenableBuilder(
            listenable: vm,
            builder: (context, _) {
              final description = vm.description;
              if (description == null || description.isEmpty) return const SizedBox.shrink();
              final theme = Theme.of(context);
              return Padding(
                padding: EdgeInsets.fromLTRB(WindowSize.of(context).gutter, 12, WindowSize.of(context).gutter, 0),
                child: Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
