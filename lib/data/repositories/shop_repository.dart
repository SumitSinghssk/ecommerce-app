import '../../domain/models/extras.dart';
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

  Future<Result<String>> submitReview({required int productId, required int rating, required String comment}) async => _map(
        await _api.post('reviews', {'product_id': productId, 'rating': rating, 'comment': comment.trim()}),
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

  Result<T> _map<T>(Result<Map<String, dynamic>> r, T Function(Map<String, dynamic>) convert) => switch (r) {
        Ok(:final value) => Result.ok(convert(value)),
        Error(:final error) => Result.error(error),
      };
}
