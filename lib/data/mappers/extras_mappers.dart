import '../../domain/models/extras.dart';
import '../../domain/models/support.dart';
import 'json.dart';
import 'mappers.dart';

/// JSON to models for reviews, delivery check, flash sale, compare,
/// currency, returns, tickets and referrals.
abstract final class ExtrasMappers {
  static Review review(Json r) => Review(
        id: asInt(r['id']),
        rating: asInt(r['rating']),
        comment: asString(r['comment']),
        author: asString(r['author'], 'Customer'),
        verified: asBool(r['verified']),
        date: asStringOrNull(r['date']),
        images: asMapList(r['images']).map((i) => asString(i['url'])).where((u) => u.isNotEmpty).toList(),
      );

  static ReviewPage reviews(Json j) {
    final page = asMap(asMap(j['data'])['reviews']);
    return ReviewPage(
      reviews: asMapList(page['data']).map(review).toList(),
      currentPage: asInt(page['current_page'], 1),
      lastPage: asInt(page['last_page'], 1),
      total: asInt(page['total']),
    );
  }

  static DeliveryEstimate delivery(Json j) => DeliveryEstimate(
        serviceable: asBool(j['serviceable']),
        message: asStringOrNull(j['message']),
        place: asStringOrNull(j['place']),
        delivery: asStringOrNull(j['delivery']),
        cod: asBool(j['cod']),
        shipping: asStringOrNull(j['shipping']),
        freeAbove: asStringOrNull(j['free_above']),
      );

  static FlashSalePage flashSale(Json j) {
    final p = asMap(j['pagination']);
    final ends = asIntOrNull(j['ends_in']);
    return FlashSalePage(
      live: asBool(j['live']),
      name: asStringOrNull(j['name']),
      banner: asStringOrNull(j['banner']),
      endsIn: ends == null ? null : Duration(seconds: ends),
      products: Mappers.productCards(j['products']),
      currentPage: asInt(p['current_page'], 1),
      lastPage: asInt(p['last_page'], 1),
    );
  }

  static CompareTable compare(Json j) => CompareTable(
        products: Mappers.productCards(j['products']),
        max: asInt(j['max'], 4),
        rows: asMapList(j['rows'])
            .map((r) => CompareRow(
                  label: asString(r['label']),
                  values: (r['values'] as List? ?? const []).map((v) => asString(v, '—')).toList(),
                  differs: asBool(r['differs']),
                ))
            .toList(),
      );

  static List<CurrencyOption> currencies(Json j) => asMapList(j['currencies'])
      .map((c) => CurrencyOption(code: asString(c['code']), name: asString(c['name']), symbol: asString(c['symbol'])))
      .where((c) => c.code.isNotEmpty)
      .toList();

  static ReturnRequestSummary returnRequest(Json r) => ReturnRequestSummary(
        rmaNumber: asString(r['rma_number']),
        orderNumber: asString(r['order_number']),
        status: asString(r['status']),
        statusLabel: asString(r['status_label'], asString(r['status'])),
        reason: asString(r['reason']),
        items: asMapList(r['items']).map((i) => '${asString(i['product_name'])} × ${asInt(i['quantity'], 1)}').toList(),
        adminNote: asStringOrNull(r['admin_note']),
        refundAmount: asDoubleOrNull(r['refund_amount']),
        createdAt: DateTime.tryParse(asString(r['created_at']))?.toLocal(),
        isExchange: asString(r['type']) == 'exchange',
        steps: [
          for (final st in asMapList(asMap(r['exchange'])['steps'])) (label: asString(st['label']), done: asBool(st['done'])),
        ],
      );

  static Ticket ticket(Json t) => Ticket(
        number: asString(t['ticket_number']),
        subject: asString(t['subject']),
        status: asString(t['status'], 'open'),
        statusLabel: asString(t['status_label'], asString(t['status'], 'Open')),
        priority: asStringOrNull(t['priority']),
        message: asStringOrNull(t['message']),
        replies: asInt(t['replies_count']),
        updated: asStringOrNull(t['updated_at_formatted']),
      );

  static List<Ticket> tickets(Json j) {
    final data = j['data'];
    return asMapList(data is Map ? data['data'] : data).map(ticket).toList();
  }

  static List<TicketMessage> chats(Json j, String storageBase) => asMapList(j['data'])
      .map((m) => TicketMessage(
            message: asString(m['message']),
            fromCustomer: asBool(m['is_customer']),
            sender: asString(m['sender_name'], 'Support'),
            at: asStringOrNull(m['created_at']),
            images: asStringList(m['images']).map((p) => p.startsWith('http') ? p : '$storageBase/storage/$p').toList(),
          ))
      .toList();

  static ReferralInfo referral(Json j) {
    final summary = asMap(j['summary']);
    return ReferralInfo(
      enabled: asBool(j['enabled']),
      headline: asStringOrNull(j['headline']),
      friendReward: asStringOrNull(j['friend_reward']),
      yourReward: asStringOrNull(j['your_reward']),
      canShare: asBool(j['can_share']),
      ordersNeeded: asInt(j['orders_needed'], 1),
      code: asStringOrNull(j['code']),
      link: asStringOrNull(j['link']),
      shareMessage: asStringOrNull(j['share_message']),
      joined: asInt(summary['joined']),
      ordered: asInt(summary['ordered']),
      rewarded: asInt(summary['rewarded']),
      coupons: [
        for (final c in asMapList(summary['coupons']))
          (code: asString(c['code']), title: asString(c['title']), usable: !asBool(c['used']) && !asBool(c['expired'])),
      ],
    );
  }
}
