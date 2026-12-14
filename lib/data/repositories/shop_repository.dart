import '../../domain/models/extras.dart';
import '../../domain/models/order.dart';
import '../mappers/account_mappers.dart';
import '../../utils/result.dart';
import '../mappers/extras_mappers.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';

/// Storefront extras: reviews, PIN code check, stock alerts, flash sale,
/// compare and currency.
class ShopRepository {
  ShopRepository({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<Result<ReviewPage>> reviews(int productId, {int page = 1, int? stars}) async => _map(
        await _api.get('products/$productId/reviews', query: {'page': '$page', 'per_page': '10', if (stars != null) 'rating': '$stars'}),
        ExtrasMappers.reviews,
      );

  /// [photos] are local file paths (sent as `images[]`, like the website).
  Future<Result<String>> submitReview({
    required int productId,
    required int rating,
    required String comment,
    List<String> photos = const [],
  }) async =>
      _map(
        photos.isEmpty
            ? await _api.post('reviews', {'product_id': productId, 'rating': rating, 'comment': comment.trim()})
            : await _api.upload('reviews', fields: {
                'product_id': '$productId',
                'rating': '$rating',
                'comment': comment.trim(),
              }, files: [
                for (final p in photos) ('images[]', p),
              ]),
        (j) => asString(j['message'], 'Thanks for your review!'),
      );

  Future<Result<DeliveryEstimate>> deliveryCheck({required String pincode, required int productId, int? combinationId}) async {
    final result = await _api.get('delivery-check', query: {
      'pincode': pincode,
      'product': '$productId',
      if (combinationId != null) 'combination': '$combinationId',
    });
    return switch (result) {
      Ok(:final value) => Result.ok(ExtrasMappers.delivery(value)),
      Error(:final error) when error is ApiException && error.isNotFound =>
        const Result.ok(DeliveryEstimate(serviceable: true, message: 'Delivery checks are not available right now.')),
      Error(:final error) => Result.error(error),
    };
  }

  Future<Result<String>> notifyWhenInStock({required int productId, int? combinationId, String? email}) async => _map(
        await _api.post('stock-alerts', {
          'product_id': productId,
          'combination_id': ?combinationId,
          if (email != null && email.isNotEmpty) 'email': email.trim(),
        }),
        (j) => asString(j['message'], "We'll let you know when it's back."),
      );

  Future<Result<FlashSalePage>> flashSale({int page = 1}) async =>
      _map(await _api.get('flash-sale', query: {'page': '$page'}), ExtrasMappers.flashSale);

  Future<Result<CompareTable>> compare(List<int> ids) async =>
      _map(await _api.get('compare', query: {'ids': ids.join(',')}), ExtrasMappers.compare);

  /// Whether the admin's compare rules allow this product.
  Future<Result<bool>> canCompare(int productId) async => _map(await _api.get('compare/$productId'), (j) => asBool(j['allowed']));

  Future<Result<List<CurrencyOption>>> currencies() async => _map(await _api.get('currencies'), ExtrasMappers.currencies);

  Future<Result<void>> setCurrency(String code) async => _map(await _api.post('currency', {'currency': code}), (_) {});

  /// Order status without signing in (order number + phone on the order).
  Future<Result<TrackedOrder>> trackOrder({required String orderNumber, required String phone}) async => _map(
        await _api.post('track-order', {'order_id': orderNumber.trim(), 'phone': phone.trim()}),
        AccountMappers.trackedOrder,
      );

  Future<Result<String>> bulkOrder({required String name, required String email, required String phone, required String requirements}) async =>
      _map(
        await _api.post('bulk-orders', {'name': name.trim(), 'email': email.trim(), 'phone': phone.trim(), 'requirements': requirements.trim()}),
        (j) => asString(j['message'], 'Thanks! We will get back to you soon.'),
      );

  // ---- Push devices -----------------------------------------------------

  /// (enabled, topics) as set by the store admin.
  Future<Result<(bool, List<String>)>> pushConfig() async =>
      _map(await _api.get('push/config'), (j) => (asBool(j['enabled']), asStringList(j['topics'])));

  Future<Result<List<String>>> registerDevice({
    required String token,
    required String platform,
    List<String>? topics,
    String? orderNumber,
  }) async =>
      _map(
        await _api.post('push/devices', {'token': token, 'platform': platform, 'topics': ?topics, 'order_number': ?orderNumber}),
        (j) => asStringList(j['topics']),
      );

  Future<Result<List<String>>> setDeviceTopics(String token, List<String> topics) async =>
      _map(await _api.put('push/devices', {'token': token, 'topics': topics}), (j) => asStringList(j['topics']));

  Future<Result<void>> unregisterDevice(String token) async =>
      _map(await _api.send('DELETE', 'push/devices', body: {'token': token}), (_) {});

  Result<T> _map<T>(Result<Map<String, dynamic>> r, T Function(Map<String, dynamic>) convert) => switch (r) {
        Ok(:final value) => Result.ok(convert(value)),
        Error(:final error) => Result.error(error),
      };
}
