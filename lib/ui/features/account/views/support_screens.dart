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
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/photo_picker.dart';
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

  /// Change email or phone: enter it, then the code sent to it.
  Future<void> _changeContact(BuildContext context, {required bool email}) async {
    final account = context.read<AccountRepository>();
    final auth = context.read<AuthRepository>();
    final value = await _ask(context, email ? 'New email' : 'New mobile number', keyboard: email ? TextInputType.emailAddress : TextInputType.phone);
    if (value == null || !context.mounted) return;

    String message;
    var needsCode = email;
    if (email) {
      final r = await account.changeEmail(value);
      if (r is Error) {
        if (context.mounted) _snack(context, _resultText(r, ''));
        return;
      }
      message = (r as Ok<String>).value;
    } else {
      final r = await account.changePhone(value);
      switch (r) {
        case Ok(value: (final m, final code)):
          message = m;
          needsCode = code;
        case Error():
          if (context.mounted) _snack(context, _resultText(r, ''));
          return;
      }
    }
    if (!context.mounted) return;
    if (!needsCode) {
      await auth.restore();
      if (context.mounted) _snack(context, message);
      return;
    }
    final code = await _ask(context, 'Enter the code', hint: message, keyboard: TextInputType.number);
    if (code == null || !context.mounted) return;
    final verified = email ? await account.verifyEmail(code) : await account.verifyPhone(code);
    if (verified is Ok) await auth.restore();
    if (context.mounted) _snack(context, _resultText(verified, email ? 'Email verified' : 'Phone number verified'));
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
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.mail_outline),
                    title: Text(customer?.email ?? 'Add an email'),
                    subtitle: customer?.email == null ? null : Text((customer?.emailVerified ?? false) ? 'Verified' : 'Not verified'),
                    // The website lets customers change an email only until it is verified.
                    trailing: (customer?.emailVerified ?? false) ? null : TextButton(onPressed: () => _changeContact(context, email: true), child: Text(customer?.email == null ? 'Add' : 'Change')),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.phone_outlined),
                    title: Text(customer?.phone ?? 'Add a mobile number'),
                    subtitle: customer?.phone == null ? null : Text((customer?.phoneVerified ?? false) ? 'Verified' : 'Not verified'),
                    trailing: TextButton(onPressed: () => _changeContact(context, email: false), child: Text(customer?.phone == null ? 'Add' : 'Change')),
                  ),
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
            const SizedBox(height: 12),
            const _PrivacyCard(),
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
                          if (r.isExchange) ...[
                            const SizedBox(height: 6),
                            Text('Size exchange', style: text.labelLarge),
                            for (final st in r.steps)
                              Row(children: [
                                Icon(st.done ? Icons.check_circle : Icons.radio_button_unchecked, size: 16, color: st.done ? const Color(0xFF11823B) : null),
                                const SizedBox(width: 6),
                                Text(st.label, style: text.bodySmall),
                              ]),
                          ],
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

  /// Exchange instead of refund: order item id to the new size.
  bool _exchange = false;
  final _newSize = <int, int>{};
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
    if (_exchange && _qty.entries.any((e) => e.value > 0 && _newSize[e.key] == null)) {
      setState(() => _error = 'Choose the new size for each item.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.account.requestReturn(
      orderId: widget.options.orderId,
      reason: _reason!,
      quantities: _qty,
      comment: _comment.text,
      exchangeSizes: _exchange ? Map.of(_newSize) : null,
    );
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
          Text(_exchange ? 'Exchange for another size' : 'Return items', style: text.titleLarge),
          const SizedBox(height: 8),
          if (widget.options.canExchange)
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Refund'), icon: Icon(Icons.currency_rupee)),
                ButtonSegment(value: true, label: Text('Exchange size'), icon: Icon(Icons.swap_horiz)),
              ],
              selected: {_exchange},
              onSelectionChanged: (s) => setState(() {
                _exchange = s.first;
                _reason = null;
                _qty.clear();
              }),
            ),
          for (final item in widget.options.items.where((i) => !_exchange || (widget.options.exchangeOptions[i.orderItemId]?.anySelectable ?? false)))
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
          if (_exchange)
            for (final e in _qty.entries.where((e) => e.value > 0))
              if (widget.options.exchangeOptions[e.key] case final opt?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DropdownButtonFormField<int>(
                    initialValue: _newSize[e.key],
                    decoration: InputDecoration(labelText: 'New ${opt.axis.toLowerCase()} (now ${opt.current})'),
                    items: [
                      for (final z in opt.sizes)
                        DropdownMenuItem(value: z.combinationId, enabled: z.selectable, child: Text(z.note == null ? z.label : '${z.label} · ${z.note}')),
                    ],
                    onChanged: (v) => setState(() => _newSize[e.key] = v!),
                  ),
                ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey(_exchange),
            initialValue: _reason,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Reason'),
            items: [for (final r in (_exchange ? widget.options.exchangeReasons : widget.options.reasons)) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) => setState(() => _reason = v),
          ),
          const SizedBox(height: 12),
          TextField(controller: _comment, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'Comments (optional)')),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(_exchange ? 'Request exchange' : 'Request return')),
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
  List<String> _photo = const [];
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
    final r = await widget.account.createTicket(
      subject: _subject.text,
      message: _message.text,
      priority: _priority,
      photo: _photo.firstOrNull,
    );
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
            const SizedBox(height: 12),
            PhotoPicker(photos: _photo, max: 1, onChanged: (p) => setState(() => _photo = p)),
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
  List<String> _photos = const [];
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
    if (_reply.text.trim().isEmpty && _photos.isEmpty) return;
    setState(() => _sending = true);
    final r = await _account.replyToTicket(widget.number, _reply.text, photos: _photos);
    if (!mounted) return;
    setState(() => _sending = false);
    if (r is Ok) {
      _reply.clear();
      _photos = const [];
      await _load();
    } else {
      _snack(context, _resultText(r, ''));
    }
  }

  /// Opens the photo picker sheet (shared with the review form).
  Future<void> _pickPhotos(BuildContext context) async {
    var picked = _photos;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Attach photos', style: Theme.of(sheet).textTheme.titleMedium),
              const SizedBox(height: 12),
              PhotoPicker(photos: picked, onChanged: (p) => setSheet(() => picked = p)),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(sheet), child: const Text('Done')),
            ]),
          ),
        ),
      ),
    );
    if (mounted) setState(() => _photos = picked);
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
                                if (m.message.isNotEmpty) Text(m.message, style: TextStyle(color: m.fromCustomer ? scheme.onPrimary : scheme.onSurface)),
                                if (m.images.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                                      for (final img in m.images)
                                        ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox.square(dimension: 96, child: AppImage(img))),
                                    ]),
                                  ),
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
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (_photos.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: PhotoPicker(photos: _photos, onChanged: (p) => setState(() => _photos = p)),
                          ),
                        Row(children: [
                        IconButton(
                          tooltip: 'Attach photos',
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          onPressed: _photos.length >= 5 ? null : () => _pickPhotos(context),
                        ),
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

/// Simple one-field dialog; returns the trimmed text or null.
Future<String?> _ask(BuildContext context, String label, {String? hint, TextInputType? keyboard, bool obscure = false}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(label),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (hint != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(hint)),
        TextField(controller: c, autofocus: true, keyboardType: keyboard, obscureText: obscure),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, c.text.trim().isEmpty ? null : c.text.trim()), child: const Text('Continue')),
      ],
    ),
  );
}

/// Download my data and delete account, with the website's rules (waiting
/// period, open orders block deletion, confirm with password or a code).
class _PrivacyCard extends StatefulWidget {
  const _PrivacyCard();

  @override
  State<_PrivacyCard> createState() => _PrivacyCardState();
}

class _PrivacyCardState extends State<_PrivacyCard> {
  PrivacyInfo? _info;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await context.read<AccountRepository>().privacy();
    if (!mounted) return;
    if (r case Ok(:final value)) setState(() => _info = value);
  }

  Future<void> _download() async {
    final r = await context.read<AccountRepository>().exportLink();
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
      case Error():
        _snack(context, _resultText(r, ''));
    }
  }

  Future<void> _delete() async {
    final info = _info!;
    final account = context.read<AccountRepository>();
    final auth = context.read<AuthRepository>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Text(info.graceDays > 0
            ? 'Your account will be deleted after ${info.graceDays} days. You can change your mind until then by signing in again.'
            : 'Your account and personal data will be deleted now. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep account')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(dialog).colorScheme.error),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    String? password;
    String? code;
    if (info.confirmWithPassword) {
      password = await _ask(context, 'Confirm with your password', obscure: true);
      if (password == null) return;
    } else {
      final sent = await account.sendDeleteCode();
      if (!mounted) return;
      if (sent is Error) {
        _snack(context, _resultText(sent, ''));
        return;
      }
      code = await _ask(context, 'Enter the code we sent you', hint: (sent as Ok<String>).value, keyboard: TextInputType.number);
      if (code == null) return;
    }
    final r = await account.deleteAccount(password: password, code: code);
    if (!mounted) return;
    if (r is Ok) {
      await auth.logout();
      if (mounted) {
        _snack(context, (r as Ok<String>).value);
        context.go(Routes.home);
      }
    } else {
      _snack(context, _resultText(r, ''));
    }
  }

  Future<void> _keep() async {
    final r = await context.read<AccountRepository>().cancelDeletion();
    if (!mounted) return;
    _snack(context, _resultText(r, 'Your account will not be deleted.'));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    if (info == null || (!info.canDelete && !info.canExport)) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ListTile(leading: Icon(Icons.privacy_tip_outlined), title: Text('Privacy')),
        if (info.canExport)
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Download my data'),
            subtitle: const Text('Your profile, orders, addresses and more as a file'),
            onTap: _download,
          ),
        if (info.scheduledFor != null)
          ListTile(
            leading: Icon(Icons.schedule, color: scheme.error),
            title: Text('Account deletion scheduled for ${info.scheduledFor}'),
            trailing: TextButton(onPressed: _keep, child: const Text('Keep account')),
          )
        else if (info.canDelete)
          ListTile(
            leading: Icon(Icons.delete_outline, color: scheme.error),
            title: Text('Delete account', style: TextStyle(color: scheme.error)),
            subtitle: info.blockers.isEmpty ? null : Text(info.blockers.join('\n')),
            enabled: info.blockers.isEmpty,
            onTap: _delete,
          ),
      ]),
    );
  }
}
