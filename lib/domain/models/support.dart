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

/// What the shopper can return on a delivered order.
@immutable
class ReturnOptions {
  const ReturnOptions({required this.orderId, required this.canRequest, this.reasons = const [], this.items = const []});
  final int orderId;
  final bool canRequest;
  final List<String> reasons;
  final List<ReturnableItem> items;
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
