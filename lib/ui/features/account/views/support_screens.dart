import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/repositories/account_repository.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../domain/models/support.dart';
import '../../../../routing/routes.dart';
import '../../../../utils/result.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/states.dart';

void _snack(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

String _resultText<T>(Result<T> r, String ok) => switch (r) {
      Ok() => ok,
      Error(:final error) => error is ApiException && error.fieldErrors.isNotEmpty ? error.fieldErrors.values.first : error.toString(),
    };

/// Loads once, with retry. Keeps the screens below short.
class _Loader<T> extends StatefulWidget {
  const _Loader({super.key, required this.load, required this.builder, this.empty});

  final Future<Result<T>> Function() load;
  final Widget Function(BuildContext context, T value, Future<void> Function() reload) builder;
  final bool Function(T value)? empty;

  @override
  State<_Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<_Loader<T>> {
  Result<T>? _result;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final r = await widget.load();
    if (mounted) setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) => switch (_result) {
        null => const LoadingView(),
        Error(:final error) => ErrorView(message: error.toString(), onRetry: () {
            setState(() => _result = null);
            _reload();
          }),
        Ok(:final value) => RefreshIndicator(onRefresh: _reload, child: widget.builder(context, value, _reload)),
      };
}

// ---- Profile --------------------------------------------------------------

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _name = TextEditingController(text: context.read<AuthRepository>().customer?.name);
  late bool _whatsapp = context.read<AuthRepository>().customer?.whatsappOffers ?? false;
  final _current = TextEditingController();
  final _password = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _current.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    final r = await context.read<AccountRepository>().updateProfile(name: _name.text, whatsappOffers: _whatsapp);
    if (!mounted) return;
    setState(() => _saving = false);
    if (r is Ok) await context.read<AuthRepository>().restore();
    if (mounted) _snack(context, _resultText(r, 'Profile updated'));
  }

  Future<void> _changePassword() async {
    if (_password.text.length < 8) {
      _snack(context, 'Use at least 8 characters for the new password.');
      return;
    }
    final r = await context.read<AccountRepository>().changePassword(current: _current.text, password: _password.text);
    if (!mounted) return;
    if (r is Ok) {
      _current.clear();
      _password.clear();
    }
    _snack(context, _resultText(r, 'Password updated. Other devices were signed out.'));
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<AuthRepository>().customer;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: MaxWidth(
        maxWidth: 640,
        child: ListView(
          padding: EdgeInsets.all(WindowSize.of(context).gutter),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Your details', style: text.titleMedium),
                  const SizedBox(height: 12),
                  TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name')),
                  const SizedBox(height: 12),
                  if (customer?.email != null) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.mail_outline), title: Text(customer!.email!)),
                  if (customer?.phone != null) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_outlined), title: Text(customer!.phone!)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _whatsapp,
                    onChanged: (v) => setState(() => _whatsapp = v),
                    title: const Text('Offers on WhatsApp'),
                    subtitle: const Text('Deals and new arrivals. Order updates are always sent.'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _saving ? null : _saveProfile, child: const Text('Save')),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(customer?.hasPassword ?? false ? 'Change password' : 'Set a password', style: text.titleMedium),
                  const SizedBox(height: 12),
                  if (customer?.hasPassword ?? false) ...[
                    TextField(controller: _current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
                    const SizedBox(height: 12),
                  ],
                  TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters')),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _changePassword, child: const Text('Update password')),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Returns ----------------------------------------------------------------

class ReturnsScreen extends StatelessWidget {
  const ReturnsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final account = context.read<AccountRepository>();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Returns')),
      body: _Loader<List<ReturnRequestSummary>>(
        load: account.returns,
        builder: (context, returns, _) => returns.isEmpty
            ? ListView(children: const [
                SizedBox(height: 80),
                MessageView(
                  icon: Icons.assignment_return_outlined,
                  title: 'No returns',
                  message: 'To return an item, open a delivered order and tap "Return items".',
                ),
              ])
            : MaxWidth(
                maxWidth: 900,
                child: ListView.separated(
                  padding: EdgeInsets.all(WindowSize.of(context).gutter),
                  itemCount: returns.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final r = returns[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(r.rmaNumber, style: text.titleSmall)),
                            Chip(label: Text(r.statusLabel), visualDensity: VisualDensity.compact),
                          ]),
                          Text('Order #${r.orderNumber} · ${r.reason}', style: text.bodySmall),
                          for (final item in r.items) Text(item),
                          if (r.adminNote != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.adminNote!, style: text.bodySmall)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

/// Bottom sheet to request a return for a delivered order.
Future<bool?> showReturnRequest(BuildContext context, ReturnOptions options) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _ReturnForm(options: options, account: context.read<AccountRepository>()),
      ),
    );

class _ReturnForm extends StatefulWidget {
  const _ReturnForm({required this.options, required this.account});
  final ReturnOptions options;
  final AccountRepository account;

  @override
  State<_ReturnForm> createState() => _ReturnFormState();
}

class _ReturnFormState extends State<_ReturnForm> {
  final _qty = <int, int>{};
  String? _reason;
  final _comment = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_qty.values.every((q) => q == 0)) {
      setState(() => _error = 'Choose at least one item.');
      return;
    }
    if (_reason == null) {
      setState(() => _error = 'Choose a reason.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.account.requestReturn(orderId: widget.options.orderId, reason: _reason!, quantities: _qty, comment: _comment.text);
    if (!mounted) return;
    if (r case Ok(:final value)) {
      Navigator.pop(context, true);
      _snack(context, value);
    } else {
      setState(() {
        _busy = false;
        _error = _resultText(r, '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Return items', style: text.titleLarge),
          const SizedBox(height: 8),
          for (final item in widget.options.items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: item.eligible,
              title: Text(item.name),
              subtitle: Text(item.eligible ? [?item.variantName, 'Up to ${item.maxQuantity}'].join(' · ') : (item.message ?? 'Not returnable')),
              trailing: item.eligible
                  ? DropdownButton<int>(
                      value: _qty[item.orderItemId] ?? 0,
                      items: [for (var q = 0; q <= item.maxQuantity; q++) DropdownMenuItem(value: q, child: Text('$q'))],
                      onChanged: (v) => setState(() => _qty[item.orderItemId] = v ?? 0),
                    )
                  : null,
            ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Reason'),
            items: [for (final r in widget.options.reasons) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) => setState(() => _reason = v),
          ),
          const SizedBox(height: 12),
          TextField(controller: _comment, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'Comments (optional)')),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _submit, child: const Text('Request return')),
        ],
      ),
    );
  }
}

// ---- Support tickets ---------------------------------------------------------

class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  var _key = UniqueKey();

  Future<void> _new() async {
    final created = await showModalBottomSheet<Ticket>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: _NewTicket(account: context.read<AccountRepository>()),
      ),
    );
    if (created != null && mounted) {
      setState(() => _key = UniqueKey());
      context.push(Routes.ticket(created.number));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: const Text('New ticket')),
      body: _Loader<List<Ticket>>(
        key: _key,
        load: context.read<AccountRepository>().tickets,
        builder: (context, tickets, _) => tickets.isEmpty
            ? ListView(children: const [
                SizedBox(height: 80),
                MessageView(icon: Icons.support_agent_outlined, title: 'No tickets yet', message: 'Need help with an order? Open a ticket and our team will reply.'),
              ])
            : MaxWidth(
                maxWidth: 900,
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(WindowSize.of(context).gutter, WindowSize.of(context).gutter, WindowSize.of(context).gutter, 96),
                  itemCount: tickets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final t = tickets[i];
                    return Card(
                      child: ListTile(
                        onTap: () => context.push(Routes.ticket(t.number)),
                        title: Text(t.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${t.number}${t.updated != null ? ' · ${t.updated}' : ''}', style: text.bodySmall),
                        trailing: Chip(label: Text(t.statusLabel), visualDensity: VisualDensity.compact),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _NewTicket extends StatefulWidget {
  const _NewTicket({required this.account});
  final AccountRepository account;

  @override
  State<_NewTicket> createState() => _NewTicketState();
}

class _NewTicketState extends State<_NewTicket> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _priority = 'medium';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _error = 'Add a subject and a message.');
      return;
    }
    setState(() => _busy = true);
    final r = await widget.account.createTicket(subject: _subject.text, message: _message.text, priority: _priority);
    if (!mounted) return;
    if (r case Ok(:final value)) {
      Navigator.pop(context, value);
    } else {
      setState(() {
        _busy = false;
        _error = _resultText(r, '');
      });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New support ticket', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(controller: _subject, maxLength: 255, decoration: const InputDecoration(labelText: 'Subject')),
            TextField(controller: _message, maxLines: 5, maxLength: 5000, decoration: const InputDecoration(labelText: 'How can we help?')),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'low', label: Text('Low')),
                ButtonSegment(value: 'medium', label: Text('Medium')),
                ButtonSegment(value: 'high', label: Text('High')),
              ],
              selected: {_priority},
              onSelectionChanged: (s) => setState(() => _priority = s.first),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _submit, child: const Text('Send')),
          ],
        ),
      );
}

class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.number});
  final String number;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  final _reply = TextEditingController();
  List<TicketMessage>? _messages;
  Ticket? _ticket;
  bool _sending = false;
  String? _error;

  AccountRepository get _account => context.read<AccountRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final site = context.read<StoreConfig>().siteUrl;
    final results = await Future.wait([_account.ticket(widget.number), _account.ticketMessages(widget.number, siteUrl: site)]);
    if (!mounted) return;
    setState(() {
      if (results[0] case Ok(:final value)) _ticket = value as Ticket;
      switch (results[1]) {
        case Ok(:final value):
          _messages = value as List<TicketMessage>;
        case Error(:final error):
          _error = error.toString();
      }
    });
  }

  Future<void> _send() async {
    if (_reply.text.trim().isEmpty) return;
    setState(() => _sending = true);
    final r = await _account.replyToTicket(widget.number, _reply.text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (r is Ok) {
      _reply.clear();
      await _load();
    } else {
      _snack(context, _resultText(r, ''));
    }
  }

  Future<void> _close() async {
    final r = await _account.closeTicket(widget.number);
    if (!mounted) return;
    _snack(context, _resultText(r, 'Ticket closed'));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final open = _ticket?.isOpen ?? true;
    return Scaffold(
      appBar: AppBar(
        title: Text(_ticket?.subject ?? widget.number, overflow: TextOverflow.ellipsis),
        actions: [if (_ticket != null && open) TextButton(onPressed: _close, child: const Text('Close ticket'))],
      ),
      body: _messages == null
          ? (_error != null ? ErrorView(message: _error!, onRetry: _load) : const LoadingView())
          : MaxWidth(
              maxWidth: 800,
              child: Column(children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final m in _messages!)
                        Align(
                          alignment: m.fromCustomer ? Alignment.centerRight : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: m.fromCustomer ? scheme.primary : scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(m.message, style: TextStyle(color: m.fromCustomer ? scheme.onPrimary : scheme.onSurface)),
                                const SizedBox(height: 4),
                                Text('${m.sender}${m.at != null ? ' · ${m.at}' : ''}',
                                    style: text.labelSmall?.copyWith(color: m.fromCustomer ? scheme.onPrimary.withValues(alpha: .8) : scheme.onSurfaceVariant)),
                              ]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (open)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _reply,
                            minLines: 1,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(hintText: 'Write a reply'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(tooltip: 'Send', onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
                      ]),
                    ),
                  )
                else
                  const Padding(padding: EdgeInsets.all(16), child: Text('This ticket is closed.')),
              ]),
            ),
    );
  }
}

// ---- Refer & earn -------------------------------------------------------------

class ReferralScreen extends StatelessWidget {
  const ReferralScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Refer & earn')),
      body: _Loader<ReferralInfo>(
        load: context.read<AccountRepository>().referral,
        builder: (context, r, _) {
          if (!r.enabled) {
            return ListView(children: const [SizedBox(height: 80), MessageView(icon: Icons.card_giftcard, title: 'Referrals are not available right now')]);
          }
          Widget stat(String label, int n) => Expanded(
                child: Column(children: [Text('$n', style: text.headlineSmall), Text(label, style: text.bodySmall)]),
              );
          return MaxWidth(
            maxWidth: 640,
            child: ListView(
              padding: EdgeInsets.all(WindowSize.of(context).gutter),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Icon(Icons.card_giftcard, size: 40, color: scheme.primary),
                      const SizedBox(height: 8),
                      Text(r.headline ?? 'Invite friends, earn rewards', style: text.titleLarge, textAlign: TextAlign.center),
                      if (r.friendReward != null) Text(r.friendReward!, textAlign: TextAlign.center),
                      if (r.yourReward != null) Text(r.yourReward!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      if (r.canShare && r.link != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: scheme.surfaceContainerLow, borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            Expanded(child: SelectableText(r.link!, maxLines: 1)),
                            IconButton(
                              tooltip: 'Copy link',
                              icon: const Icon(Icons.copy),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: r.link!));
                                _snack(context, 'Link copied');
                              },
                            ),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => launchUrl(
                            Uri.parse('https://wa.me/?text=${Uri.encodeComponent(r.shareMessage ?? r.link!)}'),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.share),
                          label: const Text('Share on WhatsApp'),
                        ),
                      ] else
                        Text('Place ${r.ordersNeeded} order${r.ordersNeeded == 1 ? '' : 's'} to unlock your referral link.', textAlign: TextAlign.center),
                    ]),
                  ),
                ),
                if (r.canShare) ...[
                  const SizedBox(height: 12),
                  Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [stat('Joined', r.joined), stat('Ordered', r.ordered), stat('Rewarded', r.rewarded)]))),
                ],
                if (r.coupons.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Your rewards', style: text.titleMedium),
                  for (final c in r.coupons)
                    ListTile(
                      leading: const Icon(Icons.local_offer_outlined),
                      title: Text(c.code),
                      subtitle: Text(c.title),
                      trailing: Text(c.usable ? 'Ready to use' : 'Used / expired', style: text.labelSmall),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Shared date format for support screens.
String supportDate(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);
