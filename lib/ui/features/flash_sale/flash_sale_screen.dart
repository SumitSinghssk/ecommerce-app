import 'package:flutter/material.dart';

import '../../../data/repositories/shop_repository.dart';
import '../../../domain/models/extras.dart';
import '../../../domain/models/product.dart';
import '../../../utils/result.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/widgets/countdown.dart';
import '../../core/widgets/product_card.dart';
import '../../core/widgets/states.dart';

class FlashSaleViewModel extends ChangeNotifier {
  FlashSaleViewModel({required ShopRepository shop}) : _shop = shop;

  final ShopRepository _shop;
  FlashSalePage? _page;
  FlashSalePage? get page => _page;
  List<ProductSummary> _products = const [];
  List<ProductSummary> get products => _products;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final r = await _shop.flashSale();
    switch (r) {
      case Ok(:final value):
        _page = value;
        _products = value.products;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    final p = _page;
    if (p == null || !p.hasMore || _loading) return;
    _loading = true;
    final r = await _shop.flashSale(page: p.currentPage + 1);
    if (r case Ok(:final value)) {
      _page = value;
      _products = [..._products, ...value.products];
    }
    _loading = false;
    notifyListeners();
  }
}

class FlashSaleScreen extends StatefulWidget {
  const FlashSaleScreen({super.key, required this.viewModel});
  final FlashSaleViewModel viewModel;

  @override
  State<FlashSaleScreen> createState() => _FlashSaleScreenState();
}

class _FlashSaleScreenState extends State<FlashSaleScreen> {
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
      appBar: AppBar(title: const Text('Flash sale')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final page = vm.page;
          if (page == null && vm.isLoading) return const LoadingView();
          if (page == null) return ErrorView(message: vm.error ?? 'Could not load the sale.', onRetry: vm.load);
          if (!page.live || vm.products.isEmpty) {
            return const MessageView(icon: Icons.bolt_outlined, title: 'No flash sale right now', message: 'Check back soon for limited-time deals.');
          }
          final gutter = WindowSize.of(context).gutter;
          final text = Theme.of(context).textTheme;
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 600) vm.loadMore();
              return false;
            },
            child: RefreshIndicator(
              onRefresh: vm.load,
              child: MaxWidth(
                maxWidth: 1600,
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 12),
                      sliver: SliverToBoxAdapter(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(page.name ?? 'Flash sale', style: text.headlineSmall),
                            if (page.endsIn != null) Countdown(remaining: page.endsIn!, onEnd: vm.load),
                            if (page.banner != null) Text(page.banner!, style: text.bodyMedium),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 32),
                      sliver: SliverProductGrid(products: vm.products),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
