import 'package:flutter/foundation.dart';

import '../../../../data/repositories/account_repository.dart';
import '../../../../domain/models/account.dart';
import '../../../../domain/models/order.dart';
import '../../../../utils/result.dart';

class OrdersViewModel extends ChangeNotifier {
  OrdersViewModel({required AccountRepository account}) : _account = account;

  final AccountRepository _account;

  List<OrderSummary> _orders = const [];
  List<OrderSummary> get orders => _orders;
  int _page = 1;
  bool _hasMore = false;
  bool get hasMore => _hasMore;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    _page = 1;
    notifyListeners();
    final result = await _account.orders();
    switch (result) {
      case Ok(:final value):
        _orders = value.$1;
        _hasMore = value.$2;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!_hasMore || _loading) return;
    _loading = true;
    notifyListeners();
    final result = await _account.orders(page: _page + 1);
    if (result case Ok(:final value)) {
      _page++;
      _orders = [..._orders, ...value.$1];
      _hasMore = value.$2;
    }
    _loading = false;
    notifyListeners();
  }
}

class OrderDetailViewModel extends ChangeNotifier {
  /// Cancels the order; returns the message to show.
  Future<String> cancel() async {
    final r = await _account.cancelOrder(orderNumber);
    await load();
    return switch (r) {
      Ok(:final value) => value,
      Error(:final error) => error.toString(),
    };
  }

  OrderDetailViewModel({required AccountRepository account, required this.orderNumber}) : _account = account;

  final AccountRepository _account;
  final String orderNumber;

  OrderDetail? _order;
  OrderDetail? get order => _order;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _account.order(orderNumber);
    switch (result) {
      case Ok(:final value):
        _order = value;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }
}

class AddressesViewModel extends ChangeNotifier {
  AddressesViewModel({required AccountRepository account}) : _account = account;

  final AccountRepository _account;

  List<Address> _addresses = const [];
  List<Address> get addresses => _addresses;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _account.addresses();
    switch (result) {
      case Ok(:final value):
        _addresses = value;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<String?> save(Address address) async {
    final result = await _account.saveAddress(address);
    if (result case Error(:final error)) return error.toString();
    await load();
    return null;
  }

  Future<void> delete(Address address) async {
    if (address.id == null) return;
    await _account.deleteAddress(address.id!);
    await load();
  }

  Future<void> makeDefault(Address address) async {
    if (address.id == null) return;
    await _account.setDefaultAddress(address.id!);
    await load();
  }
}
