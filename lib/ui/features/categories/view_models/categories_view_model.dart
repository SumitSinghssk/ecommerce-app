import 'package:flutter/foundation.dart';

import '../../../../data/repositories/store_repository.dart';
import '../../../../domain/models/catalog.dart';
import '../../../../utils/result.dart';

class CategoriesViewModel extends ChangeNotifier {
  CategoriesViewModel({required StoreRepository store}) : _store = store;

  final StoreRepository _store;

  List<CategoryNode> _categories = const [];
  List<CategoryNode> get categories => _categories;

  int _selected = 0;
  CategoryNode? get selected => _categories.isEmpty ? null : _categories[_selected.clamp(0, _categories.length - 1)];

  bool _loading = false;
  bool get isLoading => _loading;

  String? _error;
  String? get error => _error;

  Future<void> load({bool refresh = false}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    final result = await _store.categories(refresh: refresh);
    switch (result) {
      case Ok(:final value):
        _categories = value;
      case Error(:final error):
        _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  void select(CategoryNode category) {
    final index = _categories.indexOf(category);
    if (index == -1 || index == _selected) return;
    _selected = index;
    notifyListeners();
  }
}
