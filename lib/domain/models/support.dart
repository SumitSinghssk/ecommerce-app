import 'package:flutter/foundation.dart';

// ---- Returns ------------------------------------------------------------

@immutable
class ReturnableItem {
  const ReturnableItem({
    required this.orderItemId,
    required this.name,
    required this.maxQuantity,
    this.variantName,
    this.eligible = true,
    this.message,
  });

  final int orderItemId;
  final String name;
  final String? variantName;
  final int maxQuantity;
  final bool eligible;

  /// Why it can't be returned (window closed, not returnable...).
  final String? message;
}

/// A size the shopper can exchange an item for.
@immutable
class ExchangeSize {
  const ExchangeSize({required this.combinationId, required this.label, this.selectable = true, this.note});
  final int combinationId;
  final String label;
  final bool selectable;

  /// 'Sold out', 'Different price'...
  final String? note;
}

@immutable
class ExchangeOption {
  const ExchangeOption({required this.axis, required this.current, required this.sizes});

  /// e.g. "Size".
  final String axis;
  final String current;
  final List<ExchangeSize> sizes;
  bool get anySelectable => sizes.any((s) => s.selectable);
}

/// What the shopper can return or exchange on a delivered order.
@immutable
class ReturnOptions {
  const ReturnOptions({
    required this.orderId,
    required this.canRequest,
    this.reasons = const [],
    this.items = const [],
    this.exchangeReasons = const [],
    this.exchangeOptions = const {},
  });
  final int orderId;
  final bool canRequest;
  final List<String> reasons;
  final List<ReturnableItem> items;
  final List<String> exchangeReasons;

  /// Order item id to the sizes it can be exchanged for.
  final Map<int, ExchangeOption> exchangeOptions;

  bool get canExchange => exchangeOptions.values.any((o) => o.anySelectable);
}

@immutable
class ReturnRequestSummary {
  const ReturnRequestSummary({
    required this.rmaNumber,
    required this.orderNumber,
    required this.status,
    required this.statusLabel,
    required this.reason,
    this.items = const [],
    this.adminNote,
    this.refundAmount,
    this.createdAt,
    this.isExchange = false,
    this.steps = const [],
  });

  final String rmaNumber;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final String reason;
  final List<String> items;
  final String? adminNote;
  final double? refundAmount;
  final DateTime? createdAt;
  final bool isExchange;

  /// Exchange progress: (label, done).
  final List<({String label, bool done})> steps;
}

// ---- Privacy -----------------------------------------------------------------

@immutable
class PrivacyInfo {
  const PrivacyInfo({
    this.canDelete = false,
    this.canExport = false,
    this.graceDays = 7,
    this.scheduledFor,
    this.blockers = const [],
    this.confirmWithPassword = true,
  });
  final bool canDelete;
  final bool canExport;
  final int graceDays;
  final String? scheduledFor;
  final List<String> blockers;
  final bool confirmWithPassword;
}

// ---- Support tickets ----------------------------------------------------

@immutable
class Ticket {
  const Ticket({
    required this.number,
    required this.subject,
    required this.status,
    required this.statusLabel,
    this.priority,
    this.message,
    this.replies = 0,
    this.updated,
  });

  final String number;
  final String subject;
  final String status;
  final String statusLabel;
  final String? priority;
  final String? message;
  final int replies;
  final String? updated;

  bool get isOpen => status != 'closed' && status != 'resolved';
}

@immutable
class TicketMessage {
  const TicketMessage({required this.message, required this.fromCustomer, required this.sender, this.at, this.images = const []});
  final String message;
  final bool fromCustomer;
  final String sender;
  final String? at;
  final List<String> images;
}

// ---- Refer & earn -------------------------------------------------------

@immutable
class ReferralInfo {
  const ReferralInfo({
    required this.enabled,
    this.headline,
    this.friendReward,
    this.yourReward,
    this.canShare = false,
    this.ordersNeeded = 1,
    this.code,
    this.link,
    this.shareMessage,
    this.joined = 0,
    this.ordered = 0,
    this.rewarded = 0,
    this.coupons = const [],
  });

  final bool enabled;
  final String? headline;
  final String? friendReward;
  final String? yourReward;
  final bool canShare;
  final int ordersNeeded;
  final String? code;
  final String? link;
  final String? shareMessage;
  final int joined;
  final int ordered;
  final int rewarded;

  /// Reward coupons earned: (code, title, used or expired).
  final List<({String code, String title, bool usable})> coupons;
}
