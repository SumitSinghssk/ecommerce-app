import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/home_section.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/states.dart';
import '../view_models/home_view_model.dart';
import 'home_sections.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.viewModel});

  final HomeViewModel viewModel;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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
      appBar: const _HomeAppBar(),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.sections.isEmpty) return const LoadingView();
          if (vm.error != null && vm.sections.isEmpty) {
            return ErrorView(message: vm.error!, onRetry: () => vm.load(refresh: true));
          }
          final gutter = WindowSize.of(context).gutter;
          final sections = [
            for (final s in vm.sections)
              if (s is! RecentlyViewedSection || vm.recentProducts.isNotEmpty) s,
          ];
          return RefreshIndicator(
            onRefresh: () => vm.load(refresh: true),
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 32),
              itemCount: sections.length,
              itemBuilder: (context, i) {
                final section = sections[i];
                final fullBleed = section is HeroSection || section is TrustStripSection;
                return MaxWidth(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      fullBleed ? 0 : gutter,
                      section is HeroSection ? 0 : 24,
                      fullBleed ? 0 : gutter,
                      0,
                    ),
                    child: HomeSectionView(section: section, recentProducts: vm.recentProducts),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HomeAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) {
    final config = context.watch<StoreConfig>();
    final size = WindowSize.of(context);
    final logo = config.logoUrl != null && !config.logoUrl!.toLowerCase().endsWith('.svg')
        ? SizedBox(height: 32, width: 140, child: AppImage(config.logoUrl, fit: BoxFit.contain, alignment: Alignment.centerLeft, semanticLabel: config.siteName))
        : Text(config.siteName);

    return AppBar(
      toolbarHeight: kToolbarHeight + 8,
      title: size.isCompact
          ? logo
          : Row(
              children: [
                // The rail already shows the logo on tablets; show search instead.
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _SearchField(onTap: () => context.go(Routes.search)),
                  ),
                ),
              ],
            ),
      actions: [
        if (size.isCompact)
          IconButton(tooltip: 'Search', onPressed: () => context.go(Routes.search), icon: const Icon(Icons.search)),
        IconButton(
          tooltip: 'Wishlist',
          onPressed: () => context.push(Routes.wishlist),
          icon: const Icon(Icons.favorite_border),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Search products',
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.search, color: scheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Text('Search products, brands…', style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
