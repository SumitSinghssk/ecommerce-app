import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../domain/models/store_config.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/states.dart';
import '../view_models/login_view_model.dart';

/// Sign-in / sign-up. Pops with `true` once signed in.
/// Phones: full screen. Tablets: a centred card.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.viewModel, this.reason, this.onSignedIn});

  final LoginViewModel viewModel;

  /// Called once signed in; defaults to closing the screen with `true`.
  final VoidCallback? onSignedIn;

  /// Shown under the title, e.g. "Sign in to check out".
  final String? reason;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  /// The view model from the first build; later router rebuilds pass new
  /// instances that must not replace the loaded one.
  late final _vm = widget.viewModel;

  bool _finished = false;
  late final AuthRepository _auth = context.read<AuthRepository>();

  @override
  void initState() {
    super.initState();
    _vm.init();
    _vm.addListener(_onChange);
    // Also watch the sign-in state itself: the router may rebuild this page
    // as a new screen when the customer signs in, and that screen must
    // still close.
    _auth.addListener(_onAuth);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAuth());
  }

  void _onChange() {
    if (_vm.stage == LoginStage.done) _finish();
  }

  void _onAuth() {
    if (_auth.isSignedIn) _finish();
  }

  void _finish() {
    if (!mounted || _finished) return;
    _finished = true;
    if (widget.onSignedIn != null) {
      widget.onSignedIn!();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    _vm.removeListener(_onChange);
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    final size = WindowSize.of(context);
    final scheme = Theme.of(context).colorScheme;

    final content = ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        if (!vm.methodsLoaded) return const LoadingView();
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: KeyedSubtree(
            key: ValueKey('${vm.stage}-${vm.method}-${vm.emailMode}'),
            child: switch (vm.stage) {
              LoginStage.start => _Start(vm: vm, reason: widget.reason),
              LoginStage.verifyEmail => _Otp(
                  vm: vm,
                  title: 'Verify your email',
                  subtitle: 'Enter the ${vm.otpLength}-digit code sent to ${vm.email}.',
                  onSubmit: vm.verifyEmail,
                  onResend: vm.resendEmail,
                ),
              LoginStage.phoneOtp => _Otp(
                  vm: vm,
                  title: 'Enter the code',
                  subtitle: 'We sent a ${vm.otpLength}-digit code to ${vm.phoneLabel}.',
                  onSubmit: vm.verifyPhone,
                  onResend: vm.resendPhone,
                ),
              LoginStage.profile => _Profile(vm: vm),
              LoginStage.done => const LoadingView(),
            },
          ),
        );
      },
    );

    return Scaffold(
      backgroundColor: size.isCompact ? null : scheme.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: size.isCompact ? null : Colors.transparent,
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: size.isCompact
            ? SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: content)
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Card(child: Padding(padding: const EdgeInsets.all(28), child: content)),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<StoreConfig>();
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (config.logoUrl != null && !config.logoUrl!.toLowerCase().endsWith('.svg'))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SizedBox(height: 36, width: 160, child: AppImage(config.logoUrl, fit: BoxFit.contain, alignment: Alignment.centerLeft)),
          ),
        Text(title, style: text.headlineSmall),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(subtitle!, style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages({required this.vm});
  final LoginViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget box(String text, Color bg, Color fg, IconData icon) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: TextStyle(color: fg))),
            ]),
          ),
        );
    return Column(children: [
      if (vm.error != null && vm.fieldError('email') == null && vm.fieldError('password') == null && vm.fieldError('otp') == null)
        box(vm.error!, scheme.errorContainer, scheme.onErrorContainer, Icons.error_outline),
      if (vm.notice != null) box(vm.notice!, scheme.secondaryContainer, scheme.onSecondaryContainer, Icons.info_outline),
    ]);
  }
}

// ---- Start: method choice + forms -------------------------------------------

class _Start extends StatelessWidget {
  const _Start({required this.vm, this.reason});
  final LoginViewModel vm;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final m = vm.methods;
    final title = vm.method == 'otp'
        ? 'Sign in with your mobile'
        : switch (vm.emailMode) {
            EmailMode.signIn => 'Welcome back',
            EmailMode.register => 'Create your account',
            EmailMode.forgot => 'Reset your password',
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(title: title, subtitle: reason),
        if (m.email && m.phone)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'otp', icon: Icon(Icons.smartphone), label: Text('Mobile')),
                ButtonSegment(value: 'email', icon: Icon(Icons.mail_outline), label: Text('Email')),
              ],
              selected: {vm.method},
              onSelectionChanged: (s) => vm.setMethod(s.first),
            ),
          ),
        _Messages(vm: vm),
        if (vm.method == 'otp') _PhoneForm(vm: vm) else _EmailForm(vm: vm),
      ],
    );
  }
}

class _PhoneForm extends StatefulWidget {
  const _PhoneForm({required this.vm});
  final LoginViewModel vm;

  @override
  State<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<_PhoneForm> {
  final _phone = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) widget.vm.sendPhone(_phone.text);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')), LengthLimitingTextInputFormatter(15)],
            decoration: InputDecoration(
              labelText: 'Mobile number',
              prefixText: '+91 ',
              errorText: widget.vm.fieldError('phone'),
            ),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? 'Enter your 10-digit mobile number' : null,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          _SubmitButton(label: 'Get code', busy: widget.vm.isBusy, onPressed: _submit),
        ],
      ),
    );
  }
}

class _EmailForm extends StatefulWidget {
  const _EmailForm({required this.vm});
  final LoginViewModel vm;

  @override
  State<_EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<_EmailForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final vm = widget.vm;
    switch (vm.emailMode) {
      case EmailMode.signIn:
        vm.signIn(_email.text, _password.text);
      case EmailMode.register:
        vm.register(name: _name.text, phone: _phone.text, email: _email.text, password: _password.text);
      case EmailMode.forgot:
        vm.forgot(_email.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final mode = vm.emailMode;
    final registering = mode == EmailMode.register;
    final gap = const SizedBox(height: 14);

    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (registering) ...[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: 'Full name', errorText: vm.fieldError('name')),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Please enter your name' : null,
              ),
              gap,
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
                decoration: InputDecoration(labelText: 'Mobile number', errorText: vm.fieldError('phone')),
                validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? 'Enter a valid mobile number' : null,
              ),
              gap,
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: mode == EmailMode.forgot ? TextInputAction.done : TextInputAction.next,
              decoration: InputDecoration(labelText: 'Email', errorText: vm.fieldError('email')),
              validator: (v) => RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email',
              onFieldSubmitted: mode == EmailMode.forgot ? (_) => _submit() : null,
            ),
            if (mode != EmailMode.forgot) ...[
              gap,
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: [registering ? AutofillHints.newPassword : AutofillHints.password],
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: registering ? 'At least 8 characters' : null,
                  errorText: vm.fieldError('password'),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v ?? '').length < (registering ? 8 : 1)
                    ? (registering ? 'Use at least 8 characters' : 'Enter your password')
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
            if (mode == EmailMode.signIn)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => vm.setEmailMode(EmailMode.forgot), child: const Text('Forgot password?')),
              )
            else
              const SizedBox(height: 20),
            _SubmitButton(
              label: switch (mode) {
                EmailMode.signIn => 'Sign in',
                EmailMode.register => 'Create account',
                EmailMode.forgot => 'Email me a reset link',
              },
              busy: vm.isBusy,
              onPressed: _submit,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => vm.setEmailMode(mode == EmailMode.signIn ? EmailMode.register : EmailMode.signIn),
              child: Text(mode == EmailMode.signIn ? 'New here? Create an account' : 'Already have an account? Sign in'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- OTP ---------------------------------------------------------------------

class _Otp extends StatefulWidget {
  const _Otp({required this.vm, required this.title, required this.subtitle, required this.onSubmit, required this.onResend});

  final LoginViewModel vm;
  final String title;
  final String subtitle;
  final Future<void> Function(String) onSubmit;
  final Future<void> Function() onResend;

  @override
  State<_Otp> createState() => _OtpState();
}

class _OtpState extends State<_Otp> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (_code.text.length == widget.vm.otpLength) widget.onSubmit(_code.text);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(title: widget.title, subtitle: widget.subtitle),
        _Messages(vm: vm),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(letterSpacing: 12),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(vm.otpLength)],
          decoration: InputDecoration(counterText: '', hintText: '•' * vm.otpLength, errorText: vm.fieldError('otp')),
          onChanged: (v) {
            if (v.length == vm.otpLength) _submit();
          },
        ),
        const SizedBox(height: 20),
        _SubmitButton(label: 'Verify', busy: vm.isBusy, onPressed: _submit),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(onPressed: vm.back, icon: const Icon(Icons.arrow_back, size: 18), label: const Text('Change')),
            TextButton(
              onPressed: vm.resendIn > 0 || vm.isBusy ? null : widget.onResend,
              child: Text(vm.resendIn > 0 ? 'Resend in ${vm.resendIn}s' : 'Resend code'),
            ),
          ],
        ),
      ],
    );
  }
}

// ---- New phone account profile -------------------------------------------

class _Profile extends StatefulWidget {
  const _Profile({required this.vm});
  final LoginViewModel vm;

  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final p = vm.profile;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header(title: 'Almost done', subtitle: 'Tell us a little about you.'),
          _Messages(vm: vm),
          if (p.askName) ...[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              decoration: InputDecoration(labelText: 'Full name', errorText: vm.fieldError('name')),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Please enter your name' : null,
            ),
            const SizedBox(height: 14),
          ],
          if (p.askEmail != 'off')
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(
                labelText: p.askEmail == 'required' ? 'Email' : 'Email (optional)',
                errorText: vm.fieldError('email'),
              ),
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return p.askEmail == 'required' ? 'Please enter your email' : null;
                return RegExp(r'^\S+@\S+\.\S+$').hasMatch(value) ? null : 'Enter a valid email';
              },
            ),
          const SizedBox(height: 20),
          _SubmitButton(
            label: 'Continue',
            busy: vm.isBusy,
            onPressed: () {
              if (_form.currentState!.validate()) vm.completeProfile(name: _name.text, email: _email.text);
            },
          ),
        ],
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(label),
      );
}
