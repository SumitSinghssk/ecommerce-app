import 'package:flutter/material.dart';

import '../../../../domain/models/catalog.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/product_card.dart';
import '../../../core/widgets/states.dart';
import '../view_models/listing_view_model.dart';
import 'filter_panel.dart';

/// Product grid with sort, filters and infinite scroll. Used by category
/// pages, search results and "view all" collections.
///
/// Landscape tablets show filters in a fixed side panel; phones and
/// portrait tablets open them in a bottom sheet.
class ListingView extends StatelessWidget {
  const ListingView({
    super.key,
    required this.viewModel,
    this.header,
    this.showCategoryFilter = true,
    this.emptyMessage = 'Try removing some filters.',
  });

  final ListingViewModel viewModel;
  final Widget? header;
  final bool showCategoryFilter;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final vm = viewModel;
        if (!vm.hasLoaded && vm.isLoading) return const LoadingView();
        if (!vm.hasLoaded && vm.error != null) return ErrorView(message: vm.error!, onRetry: vm.load);

        final grid = _Grid(vm: vm, header: header, emptyMessage: emptyMessage, showSidePanel: size.isExpanded,
            showCategoryFilter: showCategoryFilter);
        if (!size.isExpanded) return grid;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 300,
              child: ListView(
                padding: EdgeInsets.fromLTRB(size.gutter, 8, 16, 32),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Filters', style: Theme.of(context).textTheme.titleMedium)),
                      if (vm.query.activeFilterCount > 0)
                        TextButton(onPressed: vm.clearFilters, child: const Text('Clear all')),
                    ],
                  ),
                  FilterPanel(
                    facets: vm.facets,
                    query: vm.query,
                    onChanged: vm.apply,
                    showCategories: showCategoryFilter,
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: grid),
          ],
        );
      },
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.vm,
    required this.header,
    required this.emptyMessage,
    required this.showSidePanel,
    required this.showCategoryFilter,
  });

  final ListingViewModel vm;
  final Widget? header;
  final String emptyMessage;
  final bool showSidePanel;
  final bool showCategoryFilter;

  @override
  Widget build(BuildContext context) {
    final gutter = WindowSize.of(context).gutter;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 800) vm.loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: vm.load,
        child: CustomScrollView(
          slivers: [
            if (header != null) SliverToBoxAdapter(child: header),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 8),
              sliver: SliverToBoxAdapter(
                child: _Toolbar(vm: vm, showFilterButton: !showSidePanel, showCategoryFilter: showCategoryFilter),
              ),
            ),
            if (vm.isLoading)
              const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
            if (vm.products.isEmpty && !vm.isLoading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: MessageView(
                  icon: Icons.search_off,
                  title: 'No products found',
                  message: emptyMessage,
                  actionLabel: vm.query.activeFilterCount > 0 ? 'Clear filters' : null,
                  onAction: vm.query.activeFilterCount > 0 ? vm.clearFilters : null,
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                sliver: SliverProductGrid(products: vm.products),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: vm.isLoadingMore ? const LoadingView() : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.vm, required this.showFilterButton, required this.showCategoryFilter});

  final ListingViewModel vm;
  final bool showFilterButton;
  final bool showCategoryFilter;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final filters = vm.query.activeFilterCount;
    // Narrow phones or large accessibility text: icon-only filter button.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final tight = MediaQuery.sizeOf(context).width / scale < 400;
    return Row(
      children: [
        Expanded(
          child: Text(
            '${vm.total} ${vm.total == 1 ? 'product' : 'products'}',
            style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        if (showFilterButton && tight)
          IconButton.outlined(
            tooltip: 'Filter',
            onPressed: () => _openFilters(context),
            icon: Badge(isLabelVisible: filters > 0, label: Text('$filters'), child: const Icon(Icons.tune, size: 20)),
          )
        else if (showFilterButton)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
              onPressed: () => _openFilters(context),
              icon: Badge(isLabelVisible: filters > 0, label: Text('$filters'), child: const Icon(Icons.tune, size: 18)),
              label: const Text('Filter'),
            ),
          ),
        if (vm.sortOptions.isNotEmpty)
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tight ? 150 : 190),
              child: PopupMenuButton<String>(
            tooltip: 'Sort',
            initialValue: vm.query.sort,
            onSelected: vm.setSort,
            itemBuilder: (_) => [
              for (final o in vm.sortOptions) PopupMenuItem(value: o.key, child: Text(o.label)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.swap_vert, size: 18),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      vm.sortOptions.where((o) => o.key == vm.query.sort).firstOrNull?.label ?? 'Sort',
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openFilters(BuildContext context) async {
    var draft = vm.query;
    final result = await showModalBottomSheet<ListingQuery>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .75,
          minChildSize: .4,
          maxChildSize: .95,
          builder: (context, scroll) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(child: Text('Filters', style: Theme.of(context).textTheme.titleLarge)),
                    TextButton(
                      onPressed: () => setSheet(() => draft = draft.clearFilters()),
                      child: const Text('Clear all'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  children: [
                    FilterPanel(
                      facets: vm.facets,
                      query: draft,
                      showCategories: showCategoryFilter,
                      onChanged: (q) => setSheet(() => draft = q),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, draft),
                      child: const Text('Show results'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null) vm.apply(result);
  }
}
