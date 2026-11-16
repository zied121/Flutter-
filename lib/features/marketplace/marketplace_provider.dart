import 'package:flutter/foundation.dart';

import '../../core/app_session.dart';
import 'marketplace_repository.dart';
import 'models.dart';

class MarketplaceProvider extends ChangeNotifier {
  MarketplaceProvider(this._repo);

  final MarketplaceRepository _repo;

  List<ShopCategory> categories = [];
  List<ShopProduct> products = [];
  List<CartLine> cart = [];
  List<ShopOrder> myOrders = [];
  List<ShopOrder> adminOrders = [];
  bool loading = true;

  int get cartCount => cart.fold(0, (sum, line) => sum + line.quantity);

  double get cartTotal => cart.fold(0, (sum, line) => sum + line.lineTotal);

  List<ShopProduct> visibleProducts(int? categoryId) {
    return products.where((product) {
      if (!product.active) return false;
      if (categoryId != null && product.categoryId != categoryId) return false;
      return true;
    }).toList();
  }

  Future<void> bindSession() async {
    categories = [];
    products = [];
    cart = [];
    myOrders = [];
    adminOrders = [];
    loading = AppSession.userId != null;
    notifyListeners();
    if (AppSession.userId == null) return;
    await _repo.ensureSeed();
    await refresh();
  }

  Future<void> refresh() async {
    final userId = AppSession.userId;
    if (userId == null) return;
    categories = await _repo.categories();
    products = await _repo.products();
    cart = await _repo.cart(userId);
    myOrders = await _repo.orders(userId: userId);
    if (adminOrders.isNotEmpty) {
      adminOrders = await _repo.orders();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadAdminOrders() async {
    adminOrders = await _repo.orders();
    notifyListeners();
  }

  Future<void> setCartQuantity(int productId, int quantity) async {
    await _repo.setCartQuantity(
      userId: signedInUserId,
      productId: productId,
      quantity: quantity,
    );
    cart = await _repo.cart(signedInUserId);
    notifyListeners();
  }

  Future<int> placeOrder({
    required String userName,
    required String email,
    required String phone,
    required String address,
    String? note,
  }) async {
    final id = await _repo.placeOrder(
      userId: signedInUserId,
      userName: userName,
      email: email,
      phone: phone,
      address: address,
      note: note,
    );
    await refresh();
    return id;
  }

  Future<void> saveCategory({
    int? id,
    required String name,
    required String icon,
  }) async {
    await _repo.saveCategory(id: id, name: name, icon: icon);
    await refresh();
  }

  Future<void> deleteCategory(int id) async {
    await _repo.deleteCategory(id);
    await refresh();
  }

  Future<void> saveProduct({
    int? id,
    required int categoryId,
    required String name,
    required String description,
    required double price,
    required int stock,
    required bool active,
  }) async {
    await _repo.saveProduct(
      id: id,
      categoryId: categoryId,
      name: name,
      description: description,
      price: price,
      stock: stock,
      active: active,
    );
    await refresh();
  }

  Future<void> deleteProduct(int id) async {
    await _repo.deleteProduct(id);
    await refresh();
  }

  Future<void> setOrderStatus(int orderId, String status) async {
    await _repo.setOrderStatus(orderId, status);
    await refresh();
    adminOrders = await _repo.orders();
    notifyListeners();
  }
}
