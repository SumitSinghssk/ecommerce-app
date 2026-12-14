import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/repositories/shop_repository.dart';
import '../../../../domain/models/order.dart';
import '../../../../utils/result.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/push/push_service.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/price.dart';

String _errorText(Exception e) =>
    e is ApiException && e.fieldErrors.isNotEmpty ? e.fieldErrors.values.first : e.toString();

// ---- Track an order (no sign-in) ----------------------------------------------

class TrackOrderScreen extends StatefulWidget {
  const TrackOrderScreen({super.key, this.orderNumber});
  final String? orderNumber;

  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  late final _number = TextEditingController(text: widget.orderNumber);
  final _phone = TextEditingController();
  TrackedOrder? _order;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _track() async {
    if (_number.text.trim().isEmpty || _phone.text.replaceAll(RegExp(r'\D'), '').length < 6) {
      setState(() => _error = 'Enter your order number and the phone number used on the order.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await context.read<ShopRepository>().trackOrder(orderNumber: _number.text, phone: _phone.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok(:final value):
          _order = value;
        case Error(:final error):
          _order = null;
          _error = _errorText(error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final o = _order;
    String money(double v) => formatOrderMoney(v, currency: o?.currency, rate: o?.exchangeRate ?? 1);
    return Scaffold(
      appBar: AppBar(title: const Text('Track your order')),
      body: MaxWidth(
        maxWidth: 720,
        child: ListView(
          padding: EdgeInsets.all(WindowSize.of(context).gutter),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextField(controller: _number, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Order number')),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-()]'))],
                    decoration: const InputDecoration(labelText: 'Phone number on the order'),
                    onSubmitted: (_) => _track(),
                  ),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _busy ? null : _track, child: const Text('Track order')),
                ]),
              ),
            ),
            if (o != null) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('#${o.orderNumber}', style: text.titleMedium)),
                      Chip(label: Text(o.statusLabel), visualDensity: VisualDensity.compact),
                    ]),
                    if (o.destination != null) Text('Delivering to ${o.destination}', style: text.bodySmall),
                    const SizedBox(height: 8),
                    for (final e in o.timeline)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          const Icon(Icons.check_circle, size: 16, color: Color(0xFF11823B)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.label)),
                          Text(DateFormat('d MMM, h:mm a').format(e.at), style: text.bodySmall),
                        ]),
                      ),
                    if (o.trackingNumber != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text('${o.courier ?? 'Courier'} · ${o.trackingNumber}'),
                        trailing: o.trackingUrl == null
                            ? null
                            : TextButton(onPressed: () => launchUrl(Uri.parse(o.trackingUrl!), mode: LaunchMode.externalApplication), child: const Text('Track')),
                      ),
                    for (final ev in o.events.take(5))
                      Text('• ${ev.status}${ev.location != null ? ' — ${ev.location}' : ''}${ev.time != null ? ' (${ev.time})' : ''}', style: text.bodySmall),
                    const Divider(height: 24),
                    for (final l in o.lines)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox.square(dimension: 44, child: AppImage(l.image))),
                        title: Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text([?l.variantName, 'Qty ${l.quantity}'].join(' · ')),
                        trailing: Text(money(l.totalPrice)),
                      ),
                    Align(alignment: Alignment.centerRight, child: Text('Total ${money(o.total)}', style: text.titleMedium)),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---- Bulk orders -----------------------------------------------------------------

class BulkOrderScreen extends StatefulWidget {
  const BulkOrderScreen({super.key});

  @override
  State<BulkOrderScreen> createState() => _BulkOrderScreenState();
}

class _BulkOrderScreenState extends State<BulkOrderScreen> {
  final _form = GlobalKey<FormState>();
  late final _customer = context.read<AuthRepository>().customer;
  late final _name = TextEditingController(text: _customer?.name);
  late final _email = TextEditingController(text: _customer?.email);
  late final _phone = TextEditingController(text: _customer?.phone);
  final _needs = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _needs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final r = await context.read<ShopRepository>().bulkOrder(name: _name.text, email: _email.text, phone: _phone.text, requirements: _needs.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case Ok():
          _sent = true;
        case Error(:final error):
          _errors = error is ApiException ? error.fieldErrors : {'requirements': error.toString()};
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Bulk orders')),
      body: MaxWidth(
        maxWidth: 640,
        child: _sent
            ? ListView(padding: const EdgeInsets.all(32), children: [
                const Icon(Icons.check_circle, size: 56, color: Color(0xFF11823B)),
                const SizedBox(height: 12),
                Text('Request sent', style: text.headlineSmall, textAlign: TextAlign.center),
                const Text('Our team will contact you with a quote soon.', textAlign: TextAlign.center),
              ])
            : Form(
                key: _form,
                child: ListView(
                  padding: EdgeInsets.all(WindowSize.of(context).gutter),
                  children: [
                    Text('Buying for a business, event or gifting? Tell us what you need and we will send a quote.', style: text.bodyMedium),
                    const SizedBox(height: 16),
                    TextFormField(controller: _name, decoration: InputDecoration(labelText: 'Name', errorText: _errors['name']), validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(labelText: 'Email', errorText: _errors['email']),
                      validator: (v) => RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(labelText: 'Phone', errorText: _errors['phone']),
                      validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? 'Enter a valid phone number' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _needs,
                      maxLines: 5,
                      maxLength: 1000,
                      decoration: InputDecoration(labelText: 'What do you need? (products, quantities, date)', errorText: _errors['requirements']),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Tell us what you need' : null,
                    ),
                    const SizedBox(height: 8),
                    FilledButton(onPressed: _busy ? null : _submit, child: const Text('Request a quote')),
                  ],
                ),
              ),
      ),
    );
  }
}

// ---- Notification preferences ----------------------------------------------------

const _topicLabels = {
  'orders': ('Order updates', 'Shipping, delivery, returns and support replies'),
  'stock': ('Back in stock', 'When items you asked about are available'),
  'price_drop': ('Price drops', 'When prices fall on items you like'),
  'offers': ('Offers', 'Deals, sales and reminders'),
};

/// Shown in Account when push notifications are set up.
class NotificationSettings extends StatelessWidget {
  const NotificationSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final push = context.watch<PushService>();
    if (!push.isAvailable) return const SizedBox.shrink();
    return Card(
      child: Column(children: [
        const ListTile(leading: Icon(Icons.notifications_outlined), title: Text('Notifications')),
        for (final topic in push.allTopics)
          SwitchListTile(
            value: push.topics.contains(topic),
            onChanged: (on) => push.setTopic(topic, on),
            title: Text(_topicLabels[topic]?.$1 ?? topic),
            subtitle: _topicLabels[topic] == null ? null : Text(_topicLabels[topic]!.$2),
          ),
      ]),
    );
  }
}
