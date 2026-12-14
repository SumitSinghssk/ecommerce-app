import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/account.dart';
import '../../../../domain/models/checkout.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/price.dart';
import '../../../core/widgets/states.dart';
import '../../account/views/address_form_screen.dart';
import '../../../core/push/push_service.dart';
import '../payment_launcher.dart';
import '../view_models/checkout_view_model.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.viewModel});

  final CheckoutViewModel viewModel;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  /// The view model from the first build; later router rebuilds pass new
  /// instances that must not replace the loaded one.
  late final _vm = widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.start();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    final launcher = context.read<PaymentLauncher>();
    final outcome = await _vm.placeOrder(
      collect: (start) => switch (start) {
        SdkPayment() => launcher.pay(context, start),
        HostedPayment() => launcher.hosted(context, start),
        AlreadyPaid() => Future.value(const SdkFinished()),
      },
    );
    if (!mounted) return;
    switch (outcome) {
      case OrderConfirmed(:final orderNumber):
        if (_vm.isGuest) context.read<PushService>().register(orderNumber: orderNumber);
        context.go(Routes.orderSuccess(orderNumber));
      case PaymentIncomplete(:final message) || CheckoutFailed(:final message):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 5)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    final size = WindowSize.of(context);
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final options = vm.options;
        Widget body;
        if (options == null && vm.isLoading) {
          body = const LoadingView();
        } else if (options == null) {
          body = ErrorView(message: vm.error ?? 'Could not start checkout.', onRetry: vm.start);
        } else if (options.items.isEmpty) {
          body = MessageView(
            icon: Icons.remove_shopping_cart_outlined,
            title: 'Nothing to check out',
            message: options.problems.isEmpty ? null : options.problems.map((p) => p.message).toSet().join('\n'),
            actionLabel: 'Back to cart',
            onAction: () => context.go(Routes.cart),
          );
        } else {
          final sections = _Sections(vm: vm, options: options);
          body = size.isCompact
              ? ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [sections, const SizedBox(height: 16), _Summary(vm: vm)])
              : MaxWidth(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: ListView(padding: EdgeInsets.all(size.gutter), children: [sections])),
                      SizedBox(
                        width: size.isExpanded ? 400 : 330,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(0, size.gutter, size.gutter, size.gutter),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [_Summary(vm: vm), const SizedBox(height: 16), _PlaceButton(vm: vm, onPressed: _place)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Checkout')),
          body: body,
          bottomNavigationBar: size.isCompact && options != null && options.items.isNotEmpty
              ? _BottomBar(vm: vm, onPressed: _place)
              : null,
        );
      },
    );
  }
}

// ---- Sections ---------------------------------------------------------------

class _Sections extends StatelessWidget {
  const _Sections({required this.vm, required this.options});
  final CheckoutViewModel vm;
  final CheckoutOptions options;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (options.problems.isNotEmpty || options.couponNotice != null)
          _Banner(messages: [...options.problems.map((p) => p.message).toSet(), ?options.couponNotice]),
        _Section(step: 1, title: 'Delivery address', child: _AddressSection(vm: vm, options: options)),
        _Section(step: 2, title: 'Contact', child: _EmailField(vm: vm)),
        _Section(step: 3, title: 'Offers', child: _CouponSection(vm: vm, options: options)),
        if (vm.quote?.giftFee != null) _Section(step: 4, title: 'Gift wrap', child: _GiftSection(vm: vm)),
        _Section(step: vm.quote?.giftFee != null ? 5 : 4, title: 'Payment', child: _PaymentSection(vm: vm, options: options)),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.step, required this.title, required this.child});
  final int step;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  child: Text('$step', style: const TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 10),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ]),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.messages});
  final List<String> messages;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, color: scheme.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(messages.join('\n'), style: TextStyle(color: scheme.onErrorContainer))),
      ]),
    );
  }
}

class _AddressSection extends StatelessWidget {
  const _AddressSection({required this.vm, required this.options});
  final CheckoutViewModel vm;
  final CheckoutOptions options;

  Future<void> _openForm(BuildContext context, {Address? initial}) async {
    await Navigator.of(context).push<Address>(MaterialPageRoute(
      builder: (_) => AddressFormScreen(
        initial: initial ??
            (options.savedAddresses.isEmpty && options.prefillFirstName != null
                ? Address(
                    firstName: options.prefillFirstName!,
                    lastName: options.prefillLastName ?? '',
                    phone: options.prefillPhone ?? '',
                    address: '',
                    city: '',
                    state: '',
                    postalCode: '',
                    country: options.defaultCountry,
                    isDefault: true,
                  )
                : null),
        states: options.states,
        countries: options.countries,
        defaultCountry: options.defaultCountry,
        onSave: vm.saveAddress,
      ),
    ));
  }

  Future<void> _choose(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Deliver to', style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 8),
            RadioGroup<int?>(
              groupValue: vm.address?.id,
              onChanged: (id) {
                final a = options.savedAddresses.where((x) => x.id == id).firstOrNull;
                if (a != null) vm.selectAddress(a);
                Navigator.pop(sheet);
              },
              child: Column(children: [
            for (final a in options.savedAddresses)
              RadioListTile<int?>(
                value: a.id,
                title: Text('${a.fullName}${a.label != null ? ' · ${a.label}' : ''}'),
                subtitle: Text('${a.oneLine}\n${a.phone}'),
                isThreeLine: true,
                secondary: IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () {
                    Navigator.pop(sheet);
                    _openForm(context, initial: a);
                  },
                ),
              ),
              ]),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                _openForm(context);
              },
              icon: const Icon(Icons.add),
              label: const Text('Add a new address'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = vm.address;
    final text = Theme.of(context).textTheme;
    final q = vm.quote;
    if (a == null) {
      return OutlinedButton.icon(onPressed: () => _openForm(context), icon: const Icon(Icons.add_location_alt_outlined), label: const Text('Add delivery address'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.location_on_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.fullName, style: text.titleSmall),
                Text(a.oneLine, style: text.bodyMedium),
                Text(a.phone, style: text.bodySmall),
              ]),
            ),
            TextButton(onPressed: () => _choose(context), child: const Text('Change')),
          ],
        ),
        if (vm.isQuoting)
          const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(minHeight: 2))
        else if (q != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: !q.available
                ? Text(q.unavailableMessage ?? 'We cannot deliver to this address.', style: TextStyle(color: Theme.of(context).colorScheme.error))
                : Row(children: [
                    const Icon(Icons.local_shipping_outlined, size: 18, color: Color(0xFF11823B)),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        q.daysMin != null
                            ? 'Delivery in ${q.daysMin}${q.daysMax != null && q.daysMax != q.daysMin ? '–${q.daysMax}' : ''} days'
                            : 'Delivers to this address',
                        style: text.labelLarge?.copyWith(color: const Color(0xFF11823B)),
                      ),
                    ),
                  ]),
          ),
      ],
    );
  }
}

class _EmailField extends StatefulWidget {
  const _EmailField({required this.vm});
  final CheckoutViewModel vm;

  @override
  State<_EmailField> createState() => _EmailFieldState();
}

class _EmailFieldState extends State<_EmailField> {
  late final _c = TextEditingController(text: widget.vm.email);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: InputDecoration(
          labelText: 'Email for order updates',
          errorText: widget.vm.fieldErrors['email'],
        ),
        onChanged: widget.vm.setEmail,
      );
}

class _CouponSection extends StatefulWidget {
  const _CouponSection({required this.vm, required this.options});
  final CheckoutViewModel vm;
  final CheckoutOptions options;

  @override
  State<_CouponSection> createState() => _CouponSectionState();
}

class _CouponSectionState extends State<_CouponSection> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final scheme = Theme.of(context).colorScheme;
    final applied = vm.coupon;
    if (applied != null) {
      return Row(children: [
        Icon(Icons.local_offer, color: scheme.tertiary),
        const SizedBox(width: 8),
        Expanded(child: Text('${applied.code} applied · You save ${formatMoney(context, applied.discount)}')),
        TextButton(onPressed: vm.isCouponBusy ? null : vm.removeCoupon, child: const Text('Remove')),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(50)],
              decoration: InputDecoration(labelText: 'Coupon code', errorText: vm.couponError),
              onSubmitted: vm.applyCoupon,
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: OutlinedButton(onPressed: vm.isCouponBusy ? null : () => vm.applyCoupon(_code.text), child: const Text('Apply')),
          ),
        ]),
        if (widget.options.offers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in widget.options.offers)
              ActionChip(
                avatar: const Icon(Icons.local_offer_outlined, size: 18),
                label: Text('${o.code} · ${o.title}'),
                onPressed: vm.isCouponBusy ? null : () => vm.applyCoupon(o.code),
              ),
          ]),
        ],
        for (final o in widget.options.almostOffers.take(1))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Add ${formatMoney(context, o.needed ?? 0)} more to use ${o.code} (${o.title}).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _GiftSection extends StatelessWidget {
  const _GiftSection({required this.vm});
  final CheckoutViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: vm.giftWrap,
        onChanged: vm.setGiftWrap,
        title: const Text('Gift wrap this order'),
        subtitle: Text('+ ${formatMoney(context, vm.quote?.giftFee ?? 0)}'),
      ),
      if (vm.giftWrap)
        TextFormField(
          initialValue: vm.giftMessage,
          maxLength: 200,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Gift message (optional)'),
          onChanged: (v) => vm.giftMessage = v,
        ),
    ]);
  }
}

class _PaymentSection extends StatelessWidget {
  const _PaymentSection({required this.vm, required this.options});
  final CheckoutViewModel vm;
  final CheckoutOptions options;

  static const _icons = {
    'cod': Icons.payments_outlined,
    'razorpay': Icons.account_balance_wallet_outlined,
    'phonepe': Icons.phone_android,
    'cashfree': Icons.account_balance_outlined,
    'stripe': Icons.credit_card,
    'paypal': Icons.public,
  };

  @override
  Widget build(BuildContext context) {
    final q = vm.quote;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<String>(
          groupValue: vm.paymentMethod,
          onChanged: (v) => v == null ? null : vm.setPaymentMethod(v),
          child: Column(children: [
            for (final m in options.paymentMethods)
              Builder(builder: (context) {
                final codBlocked = m.isCod && q != null && !q.codAllowed;
                return RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: m.key,
                  enabled: !codBlocked,
                  secondary: Icon(_icons[m.key] ?? Icons.payment),
                  title: Text(m.title),
                  subtitle: Text(
                    codBlocked ? (q.codMessage ?? 'Not available for this order') : m.description,
                    style: codBlocked ? TextStyle(color: scheme.error) : null,
                  ),
                );
              }),
          ]),
        ),
        if (vm.paymentMethod == 'cod' && (q?.codOtpRequired ?? false)) _CodOtp(vm: vm),
        if (vm.pendingOrder != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Order ${vm.pendingOrder} is waiting for payment. Tap "Pay now" to try again.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _CodOtp extends StatefulWidget {
  const _CodOtp({required this.vm});
  final CheckoutViewModel vm;

  @override
  State<_CodOtp> createState() => _CodOtpState();
}

class _CodOtpState extends State<_CodOtp> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final scheme = Theme.of(context).colorScheme;
    if (vm.codVerified) {
      return const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.verified, color: Color(0xFF11823B)),
        title: Text('Phone confirmed for cash on delivery'),
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.surfaceContainerLow, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Confirm ${vm.address?.phone ?? 'your phone'} to use cash on delivery.'),
        if (vm.codMessage != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(vm.codMessage!, style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(height: 8),
        if (!vm.codOtpSent)
          OutlinedButton(onPressed: vm.sendCodOtp, child: const Text('Send code'))
        else
          Row(children: [
            Expanded(
              child: TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                decoration: const InputDecoration(labelText: 'Code'),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(onPressed: () => vm.verifyCodOtp(_code.text), child: const Text('Confirm')),
          ]),
      ]),
    );
  }
}

// ---- Summary and buttons -------------------------------------------------

class _Summary extends StatelessWidget {
  const _Summary({required this.vm});
  final CheckoutViewModel vm;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final options = vm.options!;
    final q = vm.quote;
    Widget row(String label, String value, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [Expanded(child: Text(label, style: style)), Text(value, style: style)]),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Order summary (${options.count})', style: text.titleMedium),
        const SizedBox(height: 10),
        for (final item in options.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox.square(dimension: 48, child: AppImage(item.image))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                  Text(
                    [if (item.variantName != null) item.variantName!, 'Qty ${item.quantity}'].join(' · '),
                    style: text.bodySmall,
                  ),
                ]),
              ),
              Text(formatMoney(context, item.total), style: text.bodyMedium),
            ]),
          ),
        const Divider(height: 20),
        row('Subtotal', formatMoney(context, vm.subtotal)),
        if (vm.discount > 0)
          row('Coupon (${vm.coupon!.code})', '-${formatMoney(context, vm.discount)}', style: const TextStyle(color: Color(0xFF11823B))),
        if (q != null)
          for (final c in q.charges) row(c.label, c.amount == 0 ? 'Free' : formatMoney(context, c.amount)),
        if (q != null && q.charges.isEmpty && q.available) row('Delivery', 'Free'),
        if (vm.giftFee > 0) row('Gift wrap', formatMoney(context, vm.giftFee)),
        const Divider(height: 20),
        row('Total', formatMoney(context, vm.total), style: text.titleMedium),
        if (q == null)
          Text('Delivery charges are shown after you choose an address.', style: text.bodySmall),
      ],
    );
  }
}

class _PlaceButton extends StatelessWidget {
  const _PlaceButton({required this.vm, required this.onPressed});
  final CheckoutViewModel vm;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final blocker = vm.blocker;
    final label = vm.pendingOrder != null
        ? 'Pay now'
        : vm.paymentMethod == 'cod'
            ? 'Place order'
            : 'Pay ${formatMoney(context, vm.total)}';
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton(
        onPressed: vm.isPlacing || blocker != null ? null : onPressed,
        child: vm.isPlacing
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : FittedBox(child: Text(label)),
      ),
      if (blocker != null && !vm.isLoading)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(blocker, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.vm, required this.onPressed});
  final CheckoutViewModel vm;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.surfaceContainerLowest, border: Border(top: BorderSide(color: scheme.outlineVariant))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total', style: text.labelSmall),
              Text(formatMoney(context, vm.total), style: text.titleMedium),
            ]),
            const SizedBox(width: 16),
            Expanded(child: _PlaceButton(vm: vm, onPressed: onPressed)),
          ]),
        ),
      ),
    );
  }
}
