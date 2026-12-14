import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../domain/models/catalog.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/states.dart';
import '../view_models/categories_view_model.dart';

/// Phones: list of categories with expandable subcategories.
/// Tablets: two panes, top-level categories left, subcategories right.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, required this.viewModel});

  final CategoriesViewModel viewModel;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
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
        title: const Text('Categories'),
        actions: [
          IconButton(tooltip: 'Search', onPressed: () => context.go(Routes.search), icon: const Icon(Icons.search)),
        ],
      ),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.categories.isEmpty) return const LoadingView();
          if (vm.error != null && vm.categories.isEmpty) {
            return ErrorView(message: vm.error!, onRetry: () => vm.load(refresh: true));
          }
          if (vm.categories.isEmpty) {
            return const MessageView(icon: Icons.category_outlined, title: 'No categories yet');
          }
          return WindowSize.of(context).isCompact ? _PhoneList(vm: vm) : _TwoPane(vm: vm);
        },
      ),
    );
  }
}

class _PhoneList extends StatelessWidget {
  const _PhoneList({required this.vm});
  final CategoriesViewModel vm;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => vm.load(refresh: true),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: vm.categories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final c = vm.categories[i];
          final leading = ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox.square(dimension: 56, child: AppImage(c.image ?? c.icon)),
          );
          final subtitle = Text('${c.count} products');
          if (c.children.isEmpty) {
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                leading: leading,
                title: Text(c.name),
                subtitle: subtitle,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.category(c.slug)),
              ),
            );
          }
          return Card(
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: const Border(),
              leading: leading,
              title: Text(c.name),
              subtitle: subtitle,
              children: [
                ListTile(
                  title: Text('All ${c.name}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.category(c.slug)),
                ),
                for (final child in c.children)
                  ListTile(
                    title: Text(child.name),
                    subtitle: Text('${child.count} products'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(Routes.category(child.slug)),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TwoPane extends StatelessWidget {
  const _TwoPane({required this.vm});
  final CategoriesViewModel vm;

  @override
  Widget build(BuildContext context) {
    final selected = vm.selected!;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final gutter = WindowSize.of(context).gutter;
    final tiles = [selected, ...selected.children];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: WindowSize.of(context).isExpanded ? 300 : 240,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final c in vm.categories)
                ListTile(
                  selected: c == selected,
                  selectedTileColor: scheme.surfaceContainer,
                  selectedColor: scheme.onSurface,
                  title: Text(c.name, style: c == selected ? const TextStyle(fontWeight: FontWeight.w600) : null),
                  subtitle: Text('${c.count} products'),
                  onTap: () => vm.select(c),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 20, gutter, 12),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(child: Text(selected.name, style: text.headlineSmall)),
                      FilledButton(
                        onPressed: () => context.push(Routes.category(selected.slug)),
                        child: const Text('View all'),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 32),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: .8,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _CategoryTile(category: tiles[i], isAll: i == 0),
                    childCount: tiles.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.isAll});

  final CategoryNode category;
  final bool isAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: () => context.push(Routes.category(category.slug)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: AppImage(category.image ?? category.icon)),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isAll ? 'All ${category.name}' : category.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                  Text('${category.count} products', style: text.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
