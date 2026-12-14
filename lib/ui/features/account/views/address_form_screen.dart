import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../domain/models/account.dart';
import '../../../core/layout/breakpoints.dart';

/// Add or edit an address. Pops with the [Address]; the caller saves it.
/// Rules match the website (Indian mobile and 6-digit PIN for India).
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({
    super.key,
    this.initial,
    this.states = const [],
    this.countries = const {'IN': 'India'},
    this.defaultCountry = 'IN',
    this.serverErrors = const {},
    this.onSave,
  });

  final Address? initial;
  final List<String> states;
  final Map<String, String> countries;
  final String defaultCountry;
  final Map<String, String> serverErrors;

  /// Saves the address; returns an error message, or null on success.
  final Future<String?> Function(Address)? onSave;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _first = TextEditingController(text: widget.initial?.firstName);
  late final _last = TextEditingController(text: widget.initial?.lastName);
  late final _phone = TextEditingController(text: widget.initial?.phone);
  late final _line = TextEditingController(text: widget.initial?.address);
  late final _city = TextEditingController(text: widget.initial?.city);
  late final _state = TextEditingController(text: widget.initial?.state);
  late final _pin = TextEditingController(text: widget.initial?.postalCode);
  late String _label = widget.initial?.label ?? 'Home';
  late String _country = widget.initial?.country ?? widget.defaultCountry;
  late bool _default = widget.initial?.isDefault ?? false;
  bool _saving = false;
  String? _error;

  bool get _india => _country == 'IN';

  @override
  void dispose() {
    for (final c in [_first, _last, _phone, _line, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final address = Address(
      id: widget.initial?.id,
      label: _label,
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      phone: _phone.text.replaceAll(RegExp(r'\s'), ''),
      address: _line.text.trim(),
      city: _city.text.trim(),
      state: _state.text.trim(),
      postalCode: _pin.text.trim(),
      country: _country,
      isDefault: _default,
    );
    if (widget.onSave == null) {
      Navigator.of(context).pop(address);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave!(address);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(address);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  String? _required(String? v, String label) => (v ?? '').trim().isEmpty ? 'Enter $label' : null;

  @override
  Widget build(BuildContext context) {
    final wide = WindowSize.of(context).isTabletOrLarger;
    final gap = const SizedBox(height: 14, width: 14);
    InputDecoration deco(String label, String field, {String? hint}) =>
        InputDecoration(labelText: label, hintText: hint, errorText: widget.serverErrors[field]);

    Widget pair(Widget a, Widget b) => wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), gap, Expanded(child: b)])
        : Column(children: [a, gap, b]);

    return Scaffold(
      appBar: AppBar(title: Text(widget.initial == null ? 'Add address' : 'Edit address')),
      body: Form(
        key: _form,
        child: MaxWidth(
          maxWidth: 720,
          child: ListView(
            padding: EdgeInsets.all(WindowSize.of(context).gutter),
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              Wrap(
                spacing: 8,
                children: [
                  for (final l in const ['Home', 'Work', 'Other'])
                    ChoiceChip(
                      label: Text(l),
                      selected: _label == l,
                      showCheckmark: false,
                      labelStyle: TextStyle(color: _label == l ? Theme.of(context).colorScheme.onPrimary : null),
                      onSelected: (_) => setState(() => _label = l),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              pair(
                TextFormField(
                  controller: _first,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  decoration: deco('First name', 'first_name'),
                  validator: (v) => _required(v, 'first name'),
                ),
                TextFormField(
                  controller: _last,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName],
                  decoration: deco('Last name', 'last_name'),
                  validator: (v) => _required(v, 'last name'),
                ),
              ),
              gap,
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
                decoration: deco('Mobile number', 'phone', hint: _india ? '10-digit mobile number' : null),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (_india) return RegExp(r'^[6-9]\d{9}$').hasMatch(digits) ? null : 'Enter a valid 10-digit mobile number';
                  return digits.length < 6 ? 'Enter a valid phone number' : null;
                },
              ),
              gap,
              TextFormField(
                controller: _line,
                textCapitalization: TextCapitalization.sentences,
                autofillHints: const [AutofillHints.fullStreetAddress],
                maxLines: 2,
                decoration: deco('House no., building, street, area', 'address'),
                validator: (v) => (v ?? '').trim().length < 5 ? 'Enter the full address' : null,
              ),
              gap,
              pair(
                TextFormField(
                  controller: _pin,
                  keyboardType: _india ? TextInputType.number : TextInputType.text,
                  autofillHints: const [AutofillHints.postalCode],
                  inputFormatters: _india ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)] : null,
                  decoration: deco(_india ? 'PIN code' : 'Postal code', 'postal_code'),
                  validator: (v) => _india
                      ? (RegExp(r'^[1-9]\d{5}$').hasMatch(v ?? '') ? null : 'Enter a valid 6-digit PIN code')
                      : _required(v, 'postal code'),
                ),
                TextFormField(
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.addressCity],
                  decoration: deco('City', 'city'),
                  validator: (v) => _required(v, 'city'),
                ),
              ),
              gap,
              pair(
                _india && widget.states.isNotEmpty
                    ? DropdownButtonFormField<String>(
                        initialValue: widget.states.contains(_state.text) ? _state.text : null,
                        isExpanded: true,
                        decoration: deco('State', 'state'),
                        items: [for (final s in widget.states) DropdownMenuItem(value: s, child: Text(s))],
                        onChanged: (v) => _state.text = v ?? '',
                        validator: (v) => v == null ? 'Choose a state' : null,
                      )
                    : TextFormField(
                        controller: _state,
                        textCapitalization: TextCapitalization.words,
                        decoration: deco('State / region', 'state'),
                        validator: (v) => _required(v, 'state'),
                      ),
                widget.countries.length > 1
                    ? DropdownButtonFormField<String>(
                        initialValue: widget.countries.containsKey(_country) ? _country : null,
                        isExpanded: true,
                        decoration: deco('Country', 'country'),
                        items: [for (final e in widget.countries.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                        onChanged: (v) => setState(() => _country = v ?? _country),
                      )
                    : InputDecorator(decoration: deco('Country', 'country'), child: Text(widget.countries[_country] ?? _country)),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _default,
                onChanged: (v) => setState(() => _default = v ?? false),
                title: const Text('Use as my default address'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save address'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
