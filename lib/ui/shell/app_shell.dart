import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/cart_repository.dart';
import '../../domain/models/store_config.dart';
import '../core/layout/breakpoints.dart';
import '../core/widgets/app_image.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Destination('Home', Icons.home_outlined, Icons.home),
  _Destination('Categories', Icons.grid_view_outlined, Icons.grid_view_rounded),
  _Destination('Search', Icons.search, Icons.search),
  _Destination('Cart', Icons.shopping_bag_outlined, Icons.shopping_bag),
  _Destination('Account', Icons.person_outline, Icons.person),
];

const cartTabIndex = 3;

/// Top-level layout. Phones: bottom navigation bar (like the website's
/// mobile tabs). Tablets: navigation rail, extended with labels in landscape.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _go(int index) => navigationShell.goBranch(
        index,
        // Tapping the current tab again returns to its first page.
        initialLocation: index == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    final cartCount = context.select<CartRepository, int>((c) => c.count);

    Widget icon(int i, {required bool selected}) {
      final d = _destinations[i];
      final glyph = Icon(selected ? d.selectedIcon : d.icon);
      if (i != cartTabIndex) return glyph;
      return Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'), child: glyph);
    }

    if (size.isCompact) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (var i = 0; i < _destinations.length; i++)
              NavigationDestination(
                icon: icon(i, selected: false),
                selectedIcon: icon(i, selected: true),
                label: _destinations[i].label,
              ),
          ],
        ),
      );
    }

    final extended = size.isExpanded;
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            right: false,
            child: NavigationRail(
              extended: extended,
              minExtendedWidth: 200,
              labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _go,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: _RailLogo(extended: extended),
              ),
              destinations: [
                for (var i = 0; i < _destinations.length; i++)
                  NavigationRailDestination(
                    icon: icon(i, selected: false),
                    selectedIcon: icon(i, selected: true),
                    label: Text(_destinations[i].label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}

class _RailLogo extends StatelessWidget {
  const _RailLogo({required this.extended});
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<StoreConfig>();
    final initial = config.siteName.isEmpty ? '•' : config.siteName.characters.first.toUpperCase();
    final scheme = Theme.of(context).colorScheme;
    final mark = config.logoUrl != null && !config.logoUrl!.endsWith('.svg')
        ? SizedBox(
            height: 40,
            width: extended ? 150 : 48,
            child: AppImage(config.logoUrl, fit: BoxFit.contain, semanticLabel: config.siteName),
          )
        : CircleAvatar(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            child: Text(initial),
          );
    if (!extended || config.logoUrl != null) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: Text(config.siteName, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
