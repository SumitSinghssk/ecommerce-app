import 'package:flutter/foundation.dart';

import '../../domain/models/account.dart';
import '../../utils/result.dart';
import '../mappers/account_mappers.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';
import '../services/token_store.dart';

/// Sign-in state for the whole app. Each method mirrors a step of the
/// website's sign-in flows and returns the next [AuthStep] to show.
class AuthRepository extends ChangeNotifier {
  AuthRepository({required ApiClient api, required ApiCredentials credentials, required TokenStore tokens})
      : _api = api,
        _credentials = credentials,
        _tokens = tokens {
    _credentials.onUnauthorized = () => _setSignedOut();
  }

  final ApiClient _api;
  final ApiCredentials _credentials;
  final TokenStore _tokens;

  Customer? _customer;
  Customer? get customer => _customer;
  bool get isSignedIn => _customer != null;

  LoginMethods? _methods;

  /// Restores a saved session on app start.
  Future<void> restore() async {
    final token = await _tokens.read();
    if (token == null) return;
    _credentials.token = token;
    final result = await _api.get('me');
    switch (result) {
      case Ok(:final value):
        _customer = AccountMappers.customer(asMap(value['customer']));
        notifyListeners();
      case Error(:final error):
        // Keep the token when merely offline; drop it when the server rejects it.
        if (error is ApiException && error.isUnauthorized) await _setSignedOut();
    }
  }

  Future<Result<LoginMethods>> methods() async {
    if (_methods != null) return Result.ok(_methods!);
    final result = await _api.get('auth/methods');
    return switch (result) {
      Ok(:final value) => Result.ok(_methods = AccountMappers.methods(value)),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<AuthStep>> login(String email, String password) =>
      _step('auth/login', {'email': email.trim(), 'password': password});

  Future<Result<AuthStep>> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) =>
      _step('auth/register', {
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
        'password_confirmation': password,
      });

  Future<Result<AuthStep>> verifyEmail(String email, String otp) =>
      _step('auth/email/verify', {'email': email, 'otp': otp});

  Future<Result<AuthStep>> resendEmailOtp(String email) => _step('auth/email/resend', {'email': email});

  Future<Result<AuthStep>> forgotPassword(String email) => _step('auth/password/forgot', {'email': email.trim()});

  Future<Result<AuthStep>> sendPhoneOtp(String phone) => _step('auth/phone/send', {'phone': phone.trim()}, phone: phone.trim());

  Future<Result<AuthStep>> resendPhoneOtp(String phone) => _step('auth/phone/resend', {}, phone: phone);

  Future<Result<AuthStep>> verifyPhoneOtp(String phone, String otp) =>
      _step('auth/phone/verify', {'otp': otp}, phone: phone);

  Future<Result<AuthStep>> completeProfile({String? name, String? email}) => _step('auth/phone/profile', {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      });

  Future<Result<AuthStep>> google(String idToken) => _step('auth/google', {'id_token': idToken});

  Future<void> logout() async {
    if (_credentials.token != null) await _api.post('auth/logout');
    await _setSignedOut();
  }

  Future<Result<AuthStep>> _step(String path, Map<String, dynamic> body, {String? phone}) async {
    final result = await _api.post(path, {...body, 'device_name': 'Mobile app'});
    switch (result) {
      case Error(:final error):
        return Result.error(error);
      case Ok(:final value):
        final step = switch (asString(value['status'])) {
          'authenticated' => await _signIn(value),
          'verify_email' => VerifyEmailStep(email: asString(value['email'], asString(body['email'])), message: asStringOrNull(value['message'])),
          'otp_sent' => PhoneOtpStep(
              phone: phone ?? '',
              maskedPhone: asStringOrNull(value['masked_phone']),
              retryIn: asInt(value['retry_in'], 30),
              length: asInt(value['length'], 6),
              message: asStringOrNull(value['message']),
            ),
          'profile_required' => ProfileStep(askName: asBool(value['ask_name']), askEmail: asString(value['ask_email'], 'optional')),
          _ => MessageStep(asString(value['message'], 'Done.')),
        };
        return Result.ok(step);
    }
  }

  Future<AuthStep> _signIn(Map<String, dynamic> json) async {
    final token = asString(json['token']);
    _credentials.token = token;
    await _tokens.write(token);
    _customer = AccountMappers.customer(asMap(json['customer']));
    notifyListeners();
    return SignedIn(_customer!);
  }

  Future<void> _setSignedOut() async {
    _credentials.token = null;
    await _tokens.write(null);
    if (_customer != null) {
      _customer = null;
      notifyListeners();
    }
  }
}
