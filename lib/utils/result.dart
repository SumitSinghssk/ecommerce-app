/// Outcome of an operation that can fail, so errors cross layers as values.
sealed class Result<T> {
  const Result();

  const factory Result.ok(T value) = Ok<T>;
  const factory Result.error(Exception error) = Error<T>;
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Error<T> extends Result<T> {
  const Error(this.error);
  final Exception error;
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.fieldErrors = const {}, this.data = const {}});

  final String message;
  final int? statusCode;

  /// Validation messages by field name (Laravel 422 `errors`).
  final Map<String, String> fieldErrors;

  /// The full error body, for responses that carry extra flags.
  final Map<String, dynamic> data;

  bool get isNotFound => statusCode == 404;
  bool get isOffline => statusCode == null;
  bool get isUnauthorized => statusCode == 401;
  bool get isValidation => statusCode == 422;

  @override
  String toString() => message;
}
