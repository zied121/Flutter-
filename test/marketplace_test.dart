import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/core/local_database.dart';
import 'package:main_app/features/marketplace/marketplace_repository.dart';
import 'package:main_app/features/marketplace/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late MarketplaceRepository shop;

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('nutrilens_shop_');
    localDatabaseDirectoryOverride = tempDir.path;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    shop = MarketplaceRepository();
  });

  test(
    'seeded catalog can be ordered, and cancelling restores stock',
    () async {
      await shop.ensureSeed();
      final products = await shop.products();
      final whey = products.firstWhere(
        (product) => product.name == 'Whey Isolate Vanille',
      );
      expect(whey.stock, 24);

      await shop.setCartQuantity(userId: 7, productId: whey.id, quantity: 2);
      final orderId = await shop.placeOrder(
        userId: 7,
        userName: 'Lina',
        email: 'lina@example.com',
        phone: '0612345678',
        address: '12 rue des Sports',
      );

      final after = (await shop.products()).firstWhere(
        (product) => product.id == whey.id,
      );
      expect(after.stock, 22);
      expect(await shop.cart(7), isEmpty);

      final orders = await shop.orders();
      expect(orders.single.id, orderId);
      expect(orders.single.total, closeTo(69.80, 0.001));
      expect(orders.single.status, OrderStatuses.pending);

      await shop.setOrderStatus(orderId, OrderStatuses.cancelled);
      final restored = (await shop.products()).firstWhere(
        (product) => product.id == whey.id,
      );
      expect(restored.stock, 24);

      await expectLater(
        shop.setCartQuantity(userId: 7, productId: whey.id, quantity: 100),
        throwsA(isA<MarketplaceException>()),
      );
    },
  );

  test('a category that still has products cannot be deleted', () async {
    await shop.ensureSeed();
    final category = (await shop.categories()).first;
    await expectLater(
      shop.deleteCategory(category.id),
      throwsA(isA<MarketplaceException>()),
    );

    final id = await shop.saveCategory(name: 'Barres', icon: 'spa');
    await shop.deleteCategory(id);
    expect(
      (await shop.categories()).where((item) => item.name == 'Barres'),
      isEmpty,
    );
  });

  test('the catalog is not seeded twice', () async {
    await shop.ensureSeed();
    await shop.ensureSeed();
    expect((await shop.categories()).length, 4);
    expect((await shop.products()).length, 11);
  });
}
