import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the sign-in token is kept between app launches.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String? token);
}

/// Android Keystore / iOS Keychain.
class SecureTokenStore implements TokenStore {
  static const _key = 'auth.token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> write(String? token) =>
      token == null ? _storage.delete(key: _key) : _storage.write(key: _key, value: token);
}

/// For tests and demo runs without platform storage.
class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String? token) async => _token = token;
}
