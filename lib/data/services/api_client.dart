import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;

import '../../utils/result.dart';

/// Credentials sent with every request: the sign-in token (once signed in)
/// and a random id for this install, which keeps multi-step sign-in flows
/// (e.g. phone OTP) together on the server.
class ApiCredentials {
  ApiCredentials({required this.deviceId, this.token});

  final String deviceId;
  String? token;

  /// Called when the server rejects the token (signed out elsewhere, expired).
  void Function()? onUnauthorized;
}

/// Source of storefront JSON. Implemented by [HttpApiClient] (the Laravel
/// `/api/v1` endpoints) and by the offline demo backend.
abstract class ApiClient {
  Future<Result<Map<String, dynamic>>> send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  });

  Future<Result<Map<String, dynamic>>> get(String path, {Map<String, dynamic>? query}) =>
      send('GET', path, query: query);

  Future<Result<Map<String, dynamic>>> post(String path, [Map<String, dynamic>? body]) =>
      send('POST', path, body: body ?? const {});

  Future<Result<Map<String, dynamic>>> put(String path, Map<String, dynamic> body) => send('PUT', path, body: body);

  Future<Result<Map<String, dynamic>>> delete(String path) => send('DELETE', path);

  /// Multipart POST with files, e.g. photos on reviews and ticket replies.
  /// [files] are (form field, file path) pairs; use `images[]` for several.
  Future<Result<Map<String, dynamic>>> upload(
    String path, {
    Map<String, String> fields = const {},
    List<(String field, String filePath)> files = const [],
  });
}

class HttpApiClient extends ApiClient {
  HttpApiClient({required String baseUrl, required this.credentials, http.Client? client})
      : _baseUri = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
        _client = client ?? http.Client();

  final Uri _baseUri;
  final http.Client _client;
  final ApiCredentials credentials;

  static const _timeout = Duration(seconds: 30);

  @override
  Future<Result<Map<String, dynamic>>> send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = _baseUri.resolve(path).replace(queryParameters: query == null || query.isEmpty ? null : query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'X-Device-Id': credentials.deviceId,
        if (credentials.token != null) 'Authorization': 'Bearer ${credentials.token}',
        if (body != null) 'Content-Type': 'application/json',
      });
    if (body != null) request.body = jsonEncode(body);

    try {
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      final text = utf8.decode(response.bodyBytes);
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      final json = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{'data': decoded};

      if (response.statusCode >= 200 && response.statusCode < 300) return Result.ok(json);

      if (response.statusCode == 401 && credentials.token != null) credentials.onUnauthorized?.call();
      return Result.error(_error(response.statusCode, json));
    } on SocketException {
      return const Result.error(ApiException('No internet connection.'));
    } on TimeoutException {
      return const Result.error(ApiException('The store took too long to respond.'));
    } on http.ClientException catch (e) {
      return Result.error(ApiException('Could not reach the store: ${e.message}'));
    } on FormatException {
      return const Result.error(ApiException('Unexpected response from the store.'));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> upload(
    String path, {
    Map<String, String> fields = const {},
    List<(String field, String filePath)> files = const [],
  }) async {
    final request = http.MultipartRequest('POST', _baseUri.resolve(path))
      ..headers.addAll({
        'Accept': 'application/json',
        'X-Device-Id': credentials.deviceId,
        if (credentials.token != null) 'Authorization': 'Bearer ${credentials.token}',
      })
      ..fields.addAll(fields);
    try {
      for (final (field, filePath) in files) {
        request.files.add(await http.MultipartFile.fromPath(field, filePath));
      }
      final response = await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 90)));
      final text = utf8.decode(response.bodyBytes);
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      final json = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{'data': decoded};
      if (response.statusCode >= 200 && response.statusCode < 300) return Result.ok(json);
      if (response.statusCode == 401 && credentials.token != null) credentials.onUnauthorized?.call();
      return Result.error(_error(response.statusCode, json));
    } on SocketException {
      return const Result.error(ApiException('No internet connection.'));
    } on TimeoutException {
      return const Result.error(ApiException('Upload took too long. Try fewer or smaller photos.'));
    } on Exception catch (e) {
      return Result.error(ApiException('Upload failed: $e'));
    }
  }

  static ApiException _error(int status, Map<String, dynamic> json) {
    final fields = <String, String>{};
    final errors = json['errors'];
    if (errors is Map) {
      errors.forEach((key, value) {
        final first = value is List && value.isNotEmpty ? value.first : value;
        if (first != null) fields['$key'] = '$first';
      });
    }
    final message = switch (json['message']) {
      final String m when m.isNotEmpty => m,
      _ => switch (status) {
          401 => 'Please sign in again.',
          403 => 'You are not allowed to do that.',
          404 => 'Not found.',
          429 => 'Too many attempts. Please wait a moment and try again.',
          _ => 'The store returned an error ($status).',
        },
    };
    return ApiException(message, statusCode: status, fieldErrors: fields, data: json);
  }
}
