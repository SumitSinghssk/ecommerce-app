import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/account.dart';
import '../../../../domain/models/order.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/price.dart';
import '../../../core/widgets/states.dart';
import '../view_models/orders_view_model.dart';
import 'address_form_screen.dart';
import 'support_screens.dart';

String _date(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);

String _statusLabel(String s) => switch (s) {
      'pending' => 'Placed',
      'processing' => 'Processing',
      'shipped' => 'Shipped',
      'delivered' => 'Delivered',
      'cancelled' => 'Cancelled',
      'failed' => 'Payment failed',
      'returned' => 'Returned',
      'refunded' => 'Refunded',
      _ => s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1),
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      'delivered' => (const Color(0xFFD1E9D1), const Color(0xFF0C2011)),
      'cancelled' || 'failed' => (scheme.errorContainer, scheme.onErrorContainer),
      'shipped' || 'processing' => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (scheme.surfaceContainerHigh, scheme.onSurface),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(_statusLabel(status), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg)),
      ),
    );
  }
}

// ---- Order placed ---------------------------------------------------------

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.orderNumber});
  final String orderNumber;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircleAvatar(
                  radius: 44,
                  backgroundColor: Color(0xFFD1E9D1),
                  child: Icon(Icons.check_rounded, size: 52, color: Color(0xFF11823B)),
                ),
                const SizedBox(height: 24),
                Text('Thank you for your order!', style: text.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text('Order $orderNumber has been placed. We will send updates by email and SMS.', textAlign: TextAlign.center),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      context.go(Routes.account);
                      context.push(Routes.order(orderNumber));
                    },
                    child: const Text('View order'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(onPressed: () => context.go(Routes.home), child: const Text('Continue shopping')),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- Order history ----------------------------------------------------------

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.viewModel});
  final OrdersViewModel viewModel;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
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
      appBar: AppBar(title: const Text('My orders')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.orders.isEmpty) return const LoadingView();
          if (vm.error != null && vm.orders.isEmpty) return ErrorView(message: vm.error!, onRetry: vm.load);
          if (vm.orders.isEmpty) {
            return MessageView(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'When you place an order it will show up here.',
              actionLabel: 'Start shopping',
              onAction: () => context.go(Routes.home),
            );
          }
          final gutter = WindowSize.of(context).gutter;
          return RefreshIndicator(
            onRefresh: vm.load,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400) vm.loadMore();
                return false;
              },
              child: MaxWidth(
                maxWidth: 900,
                child: ListView.separated(
                  padding: EdgeInsets.all(gutter),
                  itemCount: vm.orders.length + (vm.hasMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    if (i == vm.orders.length) return const LoadingView();
                    final o = vm.orders[i];
                    return Card(
                      child: InkWell(
                        onTap: () => context.push(Routes.order(o.orderNumber)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox.square(dimension: 64, child: AppImage(o.image))),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('#${o.orderNumber}', style: Theme.of(context).textTheme.titleSmall),
                                Text(
                                  '${o.firstItem ?? 'Order'}${o.itemsCount > 1 ? ' + ${o.itemsCount - 1} more' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text('${_date(o.createdAt)} · ${formatMoney(context, o.total)}', style: Theme.of(context).textTheme.bodySmall),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            StatusChip(o.status),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---- Order detail -------------------------------------------------------------

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.viewModel});
  final OrderDetailViewModel viewModel;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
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
      appBar: AppBar(title: Text('Order #${vm.orderNumber}')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final o = vm.order;
          if (o == null && vm.isLoading) return const LoadingView();
          if (o == null) return ErrorView(message: vm.error ?? 'Could not load this order.', onRetry: vm.load);
          final size = WindowSize.of(context);
          final items = _Items(order: o);
          final side = Column(children: [_Totals(order: o), const SizedBox(height: 12), _ShipTo(order: o)]);
          return RefreshIndicator(
            onRefresh: vm.load,
            child: MaxWidth(
              child: ListView(
                padding: EdgeInsets.all(size.gutter),
                children: [
                  _Header(order: o),
                  if (o.canCancel || (o.returns?.canRequest ?? false)) _Actions(order: o, vm: vm),
                  const SizedBox(height: 12),
                  if (size.isCompact) ...[items, const SizedBox(height: 12), side]
                  else
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: items),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: side),
                    ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final s = order.summary;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Placed on ${_date(s.createdAt)}', style: text.titleSmall)),
            StatusChip(s.status),
          ]),
          if (s.paymentStatus == 'pending' || s.paymentStatus == 'failed')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                s.paymentStatus == 'failed' ? 'Payment failed' : 'Waiting for payment confirmation',
                style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (order.statusReason != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(order.statusReason!)),
          if (order.timeline.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final e in order.timeline)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  const Icon(Icons.check_circle, size: 16, color: Color(0xFF11823B)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(e.label)),
                  Text(DateFormat('d MMM, h:mm a').format(e.at), style: text.bodySmall),
                ]),
              ),
          ],
          if (order.trackingNumber != null) ...[
            const Divider(height: 24),
            Row(children: [
              const Icon(Icons.local_shipping_outlined),
              const SizedBox(width: 8),
              Expanded(child: Text('${order.courier ?? 'Courier'} · ${order.trackingNumber}')),
              if (order.trackingUrl != null)
                TextButton(
                  onPressed: () => launchUrl(Uri.parse(order.trackingUrl!), mode: LaunchMode.externalApplication),
                  child: const Text('Track'),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.order, required this.vm});
  final OrderDetail order;
  final OrderDetailViewModel vm;

  Future<void> _cancel(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text('If you paid online, the refund is started automatically.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep order')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final message = await vm.cancel();
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          if (order.canCancel)
            OutlinedButton.icon(onPressed: () => _cancel(context), icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel order')),
          if (order.returns?.canRequest ?? false)
            OutlinedButton.icon(
              onPressed: () async {
                final done = await showReturnRequest(context, order.returns!);
                if (done == true) await vm.load();
              },
              icon: const Icon(Icons.assignment_return_outlined),
              label: const Text('Return items'),
            ),
        ]),
      );
}

class _Items extends StatelessWidget {
  const _Items({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Column(children: [
        for (final l in order.lines)
          ListTile(
            onTap: l.slug == null ? null : () => context.push(Routes.product(l.slug!)),
            leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox.square(dimension: 52, child: AppImage(l.image))),
            title: Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text([if (l.variantName != null) l.variantName!, 'Qty ${l.quantity}'].join(' · ')),
            trailing: Text(formatOrderMoney(l.totalPrice, currency: order.currency, rate: order.exchangeRate), style: text.titleSmall),
          ),
      ]),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    String money(double v) => formatOrderMoney(v, currency: order.currency, rate: order.exchangeRate);
    Widget row(String l, String v, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [Expanded(child: Text(l, style: style)), Text(v, style: style)]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          row('Subtotal', money(order.subtotal)),
          if (order.discount > 0) row('Discount${order.couponCode != null ? ' (${order.couponCode})' : ''}', '-${money(order.discount)}'),
          for (final c in order.charges) row(c.label, money(c.amount)),
          const Divider(height: 20),
          row('Total', money(order.summary.total), style: text.titleMedium),
          row('Payment', (order.summary.paymentMethod ?? '').toUpperCase(), style: text.bodySmall),
          if (order.invoiceUrl != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => launchUrl(Uri.parse(order.invoiceUrl!), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.receipt_outlined, size: 18),
                label: const Text('Invoice'),
              ),
            ),
        ]),
      ),
    );
  }
}

class _ShipTo extends StatelessWidget {
  const _ShipTo({required this.order});
  final OrderDetail order;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.location_on_outlined),
          title: Text(order.shipTo),
          subtitle: Text([order.shipAddress, ?order.phone].join('\n')),
          isThreeLine: true,
        ),
      );
}

// ---- Address book -------------------------------------------------------------

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key, required this.viewModel});
  final AddressesViewModel viewModel;

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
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

  void _edit([Address? address]) => Navigator.of(context).push(MaterialPageRoute<Address>(
        builder: (_) => AddressFormScreen(initial: address, onSave: _vm.save),
      ));

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved addresses')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _edit, icon: const Icon(Icons.add), label: const Text('Add address')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.addresses.isEmpty) return const LoadingView();
          if (vm.error != null && vm.addresses.isEmpty) return ErrorView(message: vm.error!, onRetry: vm.load);
          if (vm.addresses.isEmpty) {
            return const MessageView(icon: Icons.location_off_outlined, title: 'No saved addresses', message: 'Add one to check out faster.');
          }
          final gutter = WindowSize.of(context).gutter;
          return MaxWidth(
            maxWidth: 900,
            child: ListView(
              padding: EdgeInsets.fromLTRB(gutter, gutter, gutter, 96),
              children: [
                for (final a in vm.addresses)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      title: Row(children: [
                        Flexible(child: Text(a.fullName, overflow: TextOverflow.ellipsis)),
                        if (a.label != null) ...[const SizedBox(width: 8), Chip(label: Text(a.label!), visualDensity: VisualDensity.compact)],
                        if (a.isDefault) ...[const SizedBox(width: 4), const Icon(Icons.star, size: 18)],
                      ]),
                      subtitle: Text('${a.oneLine}\n${a.phone}'),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) => switch (v) {
                          'edit' => _edit(a),
                          'default' => vm.makeDefault(a),
                          _ => vm.delete(a),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                          if (!a.isDefault) const PopupMenuItem(value: 'default', child: Text('Make default')),
                          const PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
