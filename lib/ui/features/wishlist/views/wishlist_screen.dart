import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/product_card.dart';
import '../../../core/widgets/states.dart';
import '../view_models/wishlist_view_model.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key, required this.viewModel});

  final WishlistViewModel viewModel;

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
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
      appBar: AppBar(title: const Text('Wishlist')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.products.isEmpty) return const LoadingView();
          if (vm.error != null && vm.products.isEmpty) return ErrorView(message: vm.error!, onRetry: vm.load);
          if (vm.products.isEmpty) {
            return MessageView(
              icon: Icons.favorite_border,
              title: 'Your wishlist is empty',
              message: 'Tap the heart on any product to save it for later.',
              actionLabel: 'Discover products',
              onAction: () => context.go(Routes.home),
            );
          }
          final gutter = WindowSize.of(context).gutter;
          return MaxWidth(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.all(gutter),
                  sliver: SliverProductGrid(products: vm.products),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
