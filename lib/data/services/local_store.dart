import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Small JSON key-value store on the device (cart, wishlist, history).
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<LocalStore> open() async =>
      LocalStore(await SharedPreferences.getInstance());

  List<dynamic> readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return const [];
    try {
      final value = jsonDecode(raw);
      return value is List ? value : const [];
    } on FormatException {
      return const [];
    }
  }

  Future<void> writeList(String key, List<Object?> value) =>
      _prefs.setString(key, jsonEncode(value));

  /// A random id for this install, created on first launch.
  String deviceId() {
    final existing = _prefs.getString('device.id');
    if (existing != null) return existing;
    final random = Random.secure();
    final id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
    _prefs.setString('device.id', id);
    return id;
  }
}
