import '../../domain/models/account.dart';
import '../../domain/models/order.dart';
import '../../domain/models/support.dart';
import '../mappers/extras_mappers.dart';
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

  Future<Result<String>> cancelOrder(String orderNumber) async => _map(
        await _api.post('orders/${Uri.encodeComponent(orderNumber)}/cancel'),
        (j) => asString(j['message'], 'Order cancelled.'),
      );

  // ---- Returns ------------------------------------------------------------

  Future<Result<List<ReturnRequestSummary>>> returns() async =>
      _map(await _api.get('returns'), (j) => asMapList(j['data']).map(ExtrasMappers.returnRequest).toList());

  /// [quantities] is order item id to quantity.
  Future<Result<String>> requestReturn({
    required int orderId,
    required String reason,
    required Map<int, int> quantities,
    String? comment,
  }) async =>
      _map(
        await _api.post('returns', {
          'order_id': orderId,
          'type': 'return',
          'reason': reason,
          if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
          'items': [
            for (final e in quantities.entries)
              if (e.value > 0) {'order_item_id': e.key, 'quantity': e.value},
          ],
        }),
        (j) => asString(j['message'], 'Return requested.'),
      );

  // ---- Support tickets ----------------------------------------------------

  Future<Result<List<Ticket>>> tickets() async => _map(await _api.get('tickets'), ExtrasMappers.tickets);

  Future<Result<Ticket>> ticket(String number) async =>
      _map(await _api.get('tickets/${Uri.encodeComponent(number)}'), (j) => ExtrasMappers.ticket(asMap(j['data'])));

  Future<Result<List<TicketMessage>>> ticketMessages(String number, {required String siteUrl}) async =>
      _map(await _api.get('tickets/${Uri.encodeComponent(number)}/chats'), (j) => ExtrasMappers.chats(j, siteUrl));

  Future<Result<Ticket>> createTicket({required String subject, required String message, String priority = 'medium'}) async => _map(
        await _api.post('tickets', {'subject': subject.trim(), 'message': message.trim(), 'priority': priority}),
        (j) => ExtrasMappers.ticket(asMap(j['data'])),
      );

  Future<Result<void>> replyToTicket(String number, String message) async =>
      _map(await _api.post('tickets/${Uri.encodeComponent(number)}/reply', {'message': message.trim()}), (_) {});

  Future<Result<void>> closeTicket(String number) async =>
      _map(await _api.post('tickets/${Uri.encodeComponent(number)}/close'), (_) {});

  // ---- Profile and refer & earn -------------------------------------------

  Future<Result<String>> updateProfile({required String name, bool? whatsappOffers}) async => _map(
        await _api.put('me', {'name': name.trim(), 'whatsapp_offers': ?whatsappOffers}),
        (j) => asString(j['message'], 'Profile updated.'),
      );

  Future<Result<String>> changePassword({String? current, required String password}) async => _map(
        await _api.put('me/password', {
          if (current != null && current.isNotEmpty) 'current_password': current,
          'password': password,
          'password_confirmation': password,
        }),
        (j) => asString(j['message'], 'Password updated.'),
      );

  Future<Result<ReferralInfo>> referral() async => _map(await _api.get('referral'), ExtrasMappers.referral);

  Result<T> _map<T>(Result<Map<String, dynamic>> r, T Function(Map<String, dynamic>) convert) => switch (r) {
        Ok(:final value) => Result.ok(convert(value)),
        Error(:final error) => Result.error(error),
      };
}
