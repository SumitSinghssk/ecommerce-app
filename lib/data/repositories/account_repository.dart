import '../../domain/models/account.dart';
import '../../domain/models/order.dart';
import '../../utils/result.dart';
import '../mappers/account_mappers.dart';
import '../mappers/json.dart';
import '../services/api_client.dart';

/// Saved addresses and order history of the signed-in customer.
class AccountRepository {
  AccountRepository({required ApiClient api}) : _api = api;

  final ApiClient _api;

  Future<Result<List<Address>>> addresses() async => _map(await _api.get('addresses'), (j) => AccountMappers.addresses(j['data']));

  Future<Result<Address>> saveAddress(Address address) async {
    final result = address.id == null
        ? await _api.post('addresses', address.toJson())
        : await _api.put('addresses/${address.id}', address.toJson());
    return _map(result, (j) => AccountMappers.address(asMap(j['data'])));
  }

  Future<Result<void>> deleteAddress(int id) async => _map(await _api.delete('addresses/$id'), (_) {});

  Future<Result<void>> setDefaultAddress(int id) async => _map(await _api.post('addresses/$id/default'), (_) {});

  Future<Result<(List<OrderSummary>, bool hasMore)>> orders({int page = 1}) async => _map(
        await _api.get('orders', query: {'page': '$page'}),
        (j) {
          final p = asMap(j['pagination']);
          return (asMapList(j['orders']).map(AccountMappers.orderSummary).toList(), asInt(p['current_page'], 1) < asInt(p['last_page'], 1));
        },
      );

  Future<Result<OrderDetail>> order(String orderNumber) async =>
      _map(await _api.get('orders/${Uri.encodeComponent(orderNumber)}'), AccountMappers.orderDetail);

  Result<T> _map<T>(Result<Map<String, dynamic>> r, T Function(Map<String, dynamic>) convert) => switch (r) {
        Ok(:final value) => Result.ok(convert(value)),
        Error(:final error) => Result.error(error),
      };
}
