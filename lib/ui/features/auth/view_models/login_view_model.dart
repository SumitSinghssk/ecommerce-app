import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../domain/models/account.dart';
import '../../../../utils/result.dart';

enum LoginStage {
  /// Choose method and enter email/password or phone.
  start,

  /// Email sign-up: enter the code emailed to verify the address.
  verifyEmail,

  /// Phone sign-in: enter the SMS / WhatsApp code.
  phoneOtp,

  /// New phone account: name (and email if the store asks).
  profile,

  done,
}

enum EmailMode { signIn, register, forgot }

/// Drives the sign-in screen through the same steps as the website.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({required AuthRepository auth}) : _auth = auth;

  final AuthRepository _auth;

  LoginMethods? _methods;
  LoginMethods get methods => _methods ?? const LoginMethods();
  bool get methodsLoaded => _methods != null;

  /// 'email' or 'otp'.
  String _method = 'email';
  String get method => _method;

  EmailMode _emailMode = EmailMode.signIn;
  EmailMode get emailMode => _emailMode;

  LoginStage _stage = LoginStage.start;
  LoginStage get stage => _stage;

  bool _busy = false;
  bool get isBusy => _busy;

  String? _error;
  String? get error => _error;

  Map<String, String> _fieldErrors = const {};
  String? fieldError(String field) => _fieldErrors[field];

  String? _notice;
  String? get notice => _notice;

  String _email = '';
  String get email => _email;
  String _phone = '';
  String? _maskedPhone;
  String get phoneLabel => _maskedPhone ?? _phone;
  int _otpLength = 6;
  int get otpLength => _otpLength;

  ProfileStep _profile = const ProfileStep();
  ProfileStep get profile => _profile;

  int _resendIn = 0;
  int get resendIn => _resendIn;
  Timer? _timer;

  Future<void> init() async {
    final result = await _auth.methods();
    _methods = switch (result) {
      Ok(:final value) => value,
      Error() => const LoginMethods(),
    };
    _method = methods.email ? (methods.primary == 'otp' && methods.phone ? 'otp' : 'email') : 'otp';
    _otpLength = methods.otpLength;
    notifyListeners();
  }

  void setMethod(String method) {
    _method = method;
    _clearMessages();
    notifyListeners();
  }

  void setEmailMode(EmailMode mode) {
    _emailMode = mode;
    _clearMessages();
    notifyListeners();
  }

  void back() {
    _stage = LoginStage.start;
    _clearMessages();
    notifyListeners();
  }

  Future<void> signIn(String email, String password) {
    _email = email.trim();
    return _run(() => _auth.login(email, password));
  }

  Future<void> register({required String name, required String phone, required String email, required String password}) {
    _email = email.trim();
    return _run(() => _auth.register(name: name, phone: phone, email: email, password: password));
  }

  Future<void> forgot(String email) => _run(() => _auth.forgotPassword(email));

  Future<void> verifyEmail(String otp) => _run(() => _auth.verifyEmail(_email, otp));

  Future<void> resendEmail() => _run(() => _auth.resendEmailOtp(_email));

  Future<void> sendPhone(String phone) {
    _phone = phone.trim();
    return _run(() => _auth.sendPhoneOtp(_phone));
  }

  Future<void> resendPhone() => _run(() => _auth.resendPhoneOtp(_phone));

  Future<void> verifyPhone(String otp) => _run(() => _auth.verifyPhoneOtp(_phone, otp));

  Future<void> completeProfile({String? name, String? email}) => _run(() => _auth.completeProfile(name: name, email: email));

  Future<void> _run(Future<Result<AuthStep>> Function() action) async {
    if (_busy) return;
    _busy = true;
    _clearMessages();
    notifyListeners();

    final result = await action();
    switch (result) {
      case Ok(:final value):
        _apply(value);
      case Error(:final error):
        _error = error.toString();
        if (error is ApiException) _fieldErrors = error.fieldErrors;
    }
    _busy = false;
    notifyListeners();
  }

  void _apply(AuthStep step) {
    switch (step) {
      case SignedIn():
        _stage = LoginStage.done;
      case VerifyEmailStep(:final email, :final message):
        _email = email;
        _stage = LoginStage.verifyEmail;
        _notice = message ?? 'We emailed a code to $email.';
        _startResendTimer(methods.otpResendSeconds);
      case PhoneOtpStep(:final maskedPhone, :final retryIn, :final length, :final message):
        _maskedPhone = maskedPhone;
        _otpLength = length;
        _stage = LoginStage.phoneOtp;
        _notice = message;
        _startResendTimer(retryIn);
      case ProfileStep():
        _profile = step;
        _stage = LoginStage.profile;
      case MessageStep(:final message):
        _notice = message;
        if (_emailMode == EmailMode.forgot) _emailMode = EmailMode.signIn;
    }
  }

  void _startResendTimer(int seconds) {
    _timer?.cancel();
    _resendIn = seconds;
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _resendIn = (_resendIn - 1).clamp(0, 999);
      if (_resendIn == 0) t.cancel();
      notifyListeners();
    });
  }

  void _clearMessages() {
    _error = null;
    _notice = null;
    _fieldErrors = const {};
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
