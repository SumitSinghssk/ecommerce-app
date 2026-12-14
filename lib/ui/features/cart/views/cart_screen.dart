import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/repositories/cart_repository.dart';
import '../../../../domain/models/cart_item.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/price.dart';
import '../../../core/widgets/states.dart';

/// Phones: item list with a sticky summary bar. Tablets: item list with
/// an order summary card beside it.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartRepository>();
    final size = WindowSize.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(cart.isEmpty ? 'Cart' : 'Cart (${cart.count})')),
      body: cart.isEmpty
          ? MessageView(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              message: 'Add items you love and they will show up here.',
              actionLabel: 'Start shopping',
              onAction: () => context.go(Routes.home),
            )
          : size.isCompact
              ? _CartList(cart: cart, footer: _Summary(cart: cart, compact: true))
              : MaxWidth(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: _CartList(cart: cart)),
                      SizedBox(
                        width: size.isExpanded ? 380 : 320,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(0, 16, size.gutter, 16),
                          child: Card(child: Padding(padding: const EdgeInsets.all(20), child: _Summary(cart: cart))),
                        ),
                      ),
                    ],
                  ),
                ),
      bottomNavigationBar: !cart.isEmpty && size.isCompact ? _CheckoutBar(cart: cart) : null,
    );
  }
}

class _CartList extends StatelessWidget {
  const _CartList({required this.cart, this.footer});

  final CartRepository cart;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final gutter = WindowSize.of(context).gutter;
    final items = cart.items;
    return ListView(
      padding: EdgeInsets.all(gutter),
      children: [
        _FreeShippingProgress(subtotal: cart.subtotal),
        for (final item in items) ...[
          _CartLine(item: item),
          const SizedBox(height: 12),
        ],
        if (footer != null) ...[const SizedBox(height: 8), footer!],
      ],
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartRepository>();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: ValueKey(item.key),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(16)),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      onDismissed: (_) => _remove(context, cart),
      child: Card(
        child: InkWell(
          onTap: () => context.push(Routes.product(item.slug)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.square(dimension: 88, child: AppImage(item.imageUrl)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                      if (item.variantName != null && item.variantName!.isNotEmpty)
                        Text(item.variantName!, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 6),
                      PriceLine(
                        price: formatMoney(context, item.total),
                        regular: item.regularPrice != null && item.regularPrice! > item.unitPrice
                            ? formatMoney(context, item.regularPrice! * item.quantity)
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _Stepper(
                            quantity: item.quantity,
                            onChanged: (q) => q <= 0 ? _remove(context, cart) : cart.setQuantity(item.key, q),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Remove',
                            onPressed: () => _remove(context, cart),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _remove(BuildContext context, CartRepository cart) {
    cart.remove(item.key);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Removed ${item.title}'),
        action: SnackBarAction(label: 'Undo', onPressed: () => cart.add(item)),
      ));
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: quantity == 1 ? 'Remove' : 'Decrease quantity',
            onPressed: () => onChanged(quantity - 1),
            icon: Icon(quantity == 1 ? Icons.delete_outline : Icons.remove, size: 18),
          ),
          Text('$quantity', style: Theme.of(context).textTheme.titleSmall),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Increase quantity',
            onPressed: quantity < CartRepository.maxQuantity ? () => onChanged(quantity + 1) : null,
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}

class _FreeShippingProgress extends StatelessWidget {
  const _FreeShippingProgress({required this.subtotal});
  final double subtotal;

  @override
  Widget build(BuildContext context) {
    final threshold = context.watch<StoreConfig>().facts.freeShippingFrom;
    if (threshold == null || threshold <= 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final remaining = threshold - subtotal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            remaining > 0
                ? 'Add ${formatMoney(context, remaining)} more for free delivery'
                : 'You have unlocked free delivery',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: (subtotal / threshold).clamp(0, 1),
              backgroundColor: scheme.surfaceContainerHigh,
              color: remaining > 0 ? scheme.primary : const Color(0xFF11823B),
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.cart, this.compact = false});

  final CartRepository cart;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final facts = context.watch<StoreConfig>().facts;
    final freeDelivery = facts.freeShippingFrom != null && cart.subtotal >= facts.freeShippingFrom!;

    Widget row(String label, String value, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [Expanded(child: Text(label, style: style)), Text(value, style: style)]),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Order summary', style: text.titleMedium),
        const SizedBox(height: 8),
        row('Items (${cart.count})', formatMoney(context, cart.subtotal + cart.savings)),
        if (cart.savings > 0)
          row('Discount', '-${formatMoney(context, cart.savings)}',
              style: text.bodyMedium?.copyWith(color: const Color(0xFF11823B))),
        row('Delivery', freeDelivery ? 'Free' : 'Calculated at checkout'),
        const Divider(height: 24),
        row('Subtotal', formatMoney(context, cart.subtotal), style: text.titleMedium),
        if (!compact) ...[
          const SizedBox(height: 16),
          const _CheckoutButton(),
        ],
      ],
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.cart});
  final CartRepository cart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Subtotal', style: text.labelSmall),
                  Text(formatMoney(context, cart.subtotal), style: text.titleMedium),
                ],
              ),
              const SizedBox(width: 16),
              const Expanded(child: _CheckoutButton()),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckoutButton extends StatelessWidget {
  const _CheckoutButton();

  @override
  // Signed-out shoppers are sent to sign-in first (router guard), then
  // brought straight back to checkout.
  Widget build(BuildContext context) => FilledButton(
        onPressed: () async {
          if (context.read<AuthRepository>().isSignedIn) {
            context.push(Routes.checkout);
            return;
          }
          final choice = await showModalBottomSheet<String>(
            context: context,
            builder: (sheet) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('How would you like to check out?', style: Theme.of(sheet).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  const Text('Sign in to use saved addresses and track orders in your account.'),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => Navigator.pop(sheet, 'signin'), child: const Text('Sign in')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => Navigator.pop(sheet, 'guest'), child: const Text('Continue as guest')),
                ]),
              ),
            ),
          );
          if (!context.mounted || choice == null) return;
          context.push(choice == 'guest' ? Routes.checkout : Routes.loginThen(Routes.checkout));
        },
        child: const Text('Checkout'),
      );
}
