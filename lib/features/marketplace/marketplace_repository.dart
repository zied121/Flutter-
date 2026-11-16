import 'package:sqflite/sqflite.dart';

import '../../core/local_database.dart';
import 'models.dart';

class MarketplaceRepository {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final path = await appDatabasePath('marketplace.db');
    _db = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE categories(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            icon TEXT NOT NULL,
            sortOrder INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE products(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            categoryId INTEGER NOT NULL,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            price REAL NOT NULL,
            stock INTEGER NOT NULL,
            active INTEGER NOT NULL DEFAULT 1,
            FOREIGN KEY(categoryId) REFERENCES categories(id)
          )
        ''');
        await db.execute('''
          CREATE TABLE cart_items(
            userId INTEGER NOT NULL,
            productId INTEGER NOT NULL,
            quantity INTEGER NOT NULL,
            PRIMARY KEY(userId, productId),
            FOREIGN KEY(productId) REFERENCES products(id) ON DELETE CASCADE
          )
        ''');
        await db.execute('''
          CREATE TABLE orders(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId INTEGER NOT NULL,
            userName TEXT NOT NULL,
            email TEXT NOT NULL,
            phone TEXT NOT NULL,
            address TEXT NOT NULL,
            note TEXT,
            status TEXT NOT NULL,
            total REAL NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE order_items(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            orderId INTEGER NOT NULL,
            productId INTEGER,
            name TEXT NOT NULL,
            unitPrice REAL NOT NULL,
            quantity INTEGER NOT NULL,
            FOREIGN KEY(orderId) REFERENCES orders(id) ON DELETE CASCADE
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> ensureSeed() async {
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM categories'),
    );
    if (count != 0) return;
    await db.transaction((txn) async {
      const catalog =
          <
            ({
              String name,
              String icon,
              List<({String name, String description, double price, int stock})>
              products,
            })
          >[
            (
              name: 'Whey',
              icon: 'fitness_center',
              products: [
                (
                  name: 'Whey Isolate Vanille',
                  description: 'Isolat de whey, 25 g de protéines par dose. Pot de 900 g, goût vanille.',
                  price: 34.90,
                  stock: 24,
                ),
                (
                  name: 'Whey Concentré Chocolat',
                  description: 'Concentré de whey au cacao. Sachet de 2 kg pour l\'entraînement quotidien.',
                  price: 49.90,
                  stock: 18,
                ),
                (
                  name: 'Whey Clear Fruits rouges',
                  description: 'Whey claire et légère, goût fruits rouges. Pot de 500 g.',
                  price: 29.90,
                  stock: 15,
                ),
              ],
            ),
            (
              name: 'Créatine',
              icon: 'science',
              products: [
                (
                  name: 'Créatine monohydrate',
                  description: 'Créatine micronisée, 5 g par dose. Pot de 300 g, sans goût.',
                  price: 19.90,
                  stock: 40,
                ),
                (
                  name: 'Créatine Creapure',
                  description: 'Créatine Creapure certifiée. Pot de 500 g pour 100 doses.',
                  price: 32.90,
                  stock: 22,
                ),
              ],
            ),
            (
              name: 'Vitamines',
              icon: 'medication',
              products: [
                (
                  name: 'Multivitamines sport',
                  description: 'Complexe de vitamines et minéraux pour l\'effort. 90 gélules.',
                  price: 16.90,
                  stock: 36,
                ),
                (
                  name: 'Vitamine D3',
                  description:
                      'Vitamine D3 dosée à 2000 UI. Boîte de 120 comprimés.',
                  price: 12.90,
                  stock: 48,
                ),
                (
                  name: 'Oméga-3',
                  description: 'Huile de poisson concentrée en EPA et DHA. 120 capsules.',
                  price: 18.50,
                  stock: 30,
                ),
              ],
            ),
            (
              name: 'T-shirts',
              icon: 'checkroom',
              products: [
                (
                  name: 'T-shirt NutriLens noir',
                  description: 'T-shirt d\'entraînement coupe regular, noir, taille M. Coton respirant.',
                  price: 24.90,
                  stock: 20,
                ),
                (
                  name: 'T-shirt training blanc',
                  description: 'T-shirt blanc léger pour la salle, taille L. Séchage rapide.',
                  price: 24.90,
                  stock: 16,
                ),
                (
                  name: 'T-shirt oversized gris',
                  description: 'Coupe oversized gris chiné, taille M. Logo NutriLens discret.',
                  price: 27.90,
                  stock: 12,
                ),
              ],
            ),
          ];

      for (var i = 0; i < catalog.length; i++) {
        final category = catalog[i];
        final categoryId = await txn.insert('categories', {
          'name': category.name,
          'icon': category.icon,
          'sortOrder': i,
        });
        for (final product in category.products) {
          await txn.insert('products', {
            'categoryId': categoryId,
            'name': product.name,
            'description': product.description,
            'price': product.price,
            'stock': product.stock,
            'active': 1,
          });
        }
      }
    });
  }

  Future<List<ShopCategory>> categories() async {
    final rows = await (await database).query(
      'categories',
      orderBy: 'sortOrder, name',
    );
    return rows.map(_category).toList();
  }

  Future<int> saveCategory({
    int? id,
    required String name,
    required String icon,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const MarketplaceException(
        'Le nom de la catégorie est obligatoire.',
      );
    }
    final db = await database;
    try {
      if (id == null) {
        final next =
            Sqflite.firstIntValue(
              await db.rawQuery(
                'SELECT COALESCE(MAX(sortOrder), -1) + 1 FROM categories',
              ),
            ) ??
            0;
        return await db.insert('categories', {
          'name': trimmed,
          'icon': icon,
          'sortOrder': next,
        });
      }
      await db.update(
        'categories',
        {'name': trimmed, 'icon': icon},
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const MarketplaceException('Cette catégorie existe déjà.');
      }
      rethrow;
    }
  }

  Future<void> deleteCategory(int id) async {
    final db = await database;
    final used = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM products WHERE categoryId = ?', [
        id,
      ]),
    );
    if ((used ?? 0) > 0) {
      throw const MarketplaceException(
        'Retirez d\'abord les articles de cette catégorie.',
      );
    }
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ShopProduct>> products() async {
    final rows = await (await database).rawQuery('''
      SELECT p.*, c.name AS categoryName, c.icon AS categoryIcon
      FROM products p
      JOIN categories c ON c.id = p.categoryId
      ORDER BY c.sortOrder, p.name
    ''');
    return rows.map(_product).toList();
  }

  Future<int> saveProduct({
    int? id,
    required int categoryId,
    required String name,
    required String description,
    required double price,
    required int stock,
    required bool active,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const MarketplaceException('Le nom de l\'article est obligatoire.');
    }
    if (price <= 0) {
      throw const MarketplaceException('Le prix doit être supérieur à 0.');
    }
    if (stock < 0) {
      throw const MarketplaceException('Le stock ne peut pas être négatif.');
    }
    final data = {
      'categoryId': categoryId,
      'name': trimmed,
      'description': description.trim(),
      'price': price,
      'stock': stock,
      'active': active ? 1 : 0,
    };
    final db = await database;
    if (id == null) return db.insert('products', data);
    await db.update('products', data, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> deleteProduct(int id) async {
    await (await database).delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<CartLine>> cart(int userId) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT c.quantity, p.id AS productId, p.name, p.price, p.stock, p.active,
             cat.icon AS categoryIcon
      FROM cart_items c
      JOIN products p ON p.id = c.productId
      JOIN categories cat ON cat.id = p.categoryId
      WHERE c.userId = ?
      ORDER BY p.name
    ''',
      [userId],
    );
    return rows
        .map(
          (row) => CartLine(
            productId: row['productId'] as int,
            name: row['name'] as String,
            categoryIcon: row['categoryIcon'] as String,
            price: _asDouble(row['price']),
            stock: row['stock'] as int,
            active: (row['active'] as int) == 1,
            quantity: row['quantity'] as int,
          ),
        )
        .toList();
  }

  Future<void> setCartQuantity({
    required int userId,
    required int productId,
    required int quantity,
  }) async {
    final db = await database;
    if (quantity <= 0) {
      await db.delete(
        'cart_items',
        where: 'userId = ? AND productId = ?',
        whereArgs: [userId, productId],
      );
      return;
    }
    final rows = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: [productId],
    );
    if (rows.isEmpty || (rows.first['active'] as int) != 1) {
      throw const MarketplaceException('Cet article n\'est plus disponible.');
    }
    final stock = rows.first['stock'] as int;
    if (quantity > stock) {
      throw MarketplaceException('Stock disponible : $stock.');
    }
    await db.insert('cart_items', {
      'userId': userId,
      'productId': productId,
      'quantity': quantity,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> placeOrder({
    required int userId,
    required String userName,
    required String email,
    required String phone,
    required String address,
    String? note,
  }) async {
    final trimmedPhone = phone.trim();
    final trimmedAddress = address.trim();
    if (trimmedPhone.length < 8) {
      throw const MarketplaceException(
        'Indiquez un numéro de téléphone valide.',
      );
    }
    if (trimmedAddress.length < 5) {
      throw const MarketplaceException('Indiquez une adresse de livraison.');
    }
    final db = await database;
    return db.transaction((txn) async {
      final cartRows = await txn.query(
        'cart_items',
        where: 'userId = ?',
        whereArgs: [userId],
      );
      if (cartRows.isEmpty) {
        throw const MarketplaceException('Votre panier est vide.');
      }
      final lines = <Map<String, Object?>>[];
      var total = 0.0;
      for (final row in cartRows) {
        final productId = row['productId'] as int;
        final quantity = row['quantity'] as int;
        final products = await txn.query(
          'products',
          where: 'id = ? AND active = 1',
          whereArgs: [productId],
        );
        if (products.isEmpty) {
          throw const MarketplaceException(
            'Un article du panier n\'est plus disponible.',
          );
        }
        final product = products.first;
        final stock = product['stock'] as int;
        if (quantity > stock) {
          throw MarketplaceException(
            'Stock insuffisant pour ${product['name']}.',
          );
        }
        final price = _asDouble(product['price']);
        total += price * quantity;
        lines.add({
          'productId': productId,
          'name': product['name'],
          'unitPrice': price,
          'quantity': quantity,
        });
      }
      final orderId = await txn.insert('orders', {
        'userId': userId,
        'userName': userName,
        'email': email,
        'phone': trimmedPhone,
        'address': trimmedAddress,
        'note': note?.trim().isEmpty ?? true ? null : note!.trim(),
        'status': OrderStatuses.pending,
        'total': total,
        'createdAt': DateTime.now().toIso8601String(),
      });
      for (final line in lines) {
        await txn.insert('order_items', {...line, 'orderId': orderId});
        await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? WHERE id = ?',
          [line['quantity'], line['productId']],
        );
      }
      await txn.delete('cart_items', where: 'userId = ?', whereArgs: [userId]);
      return orderId;
    });
  }

  Future<List<ShopOrder>> orders({int? userId}) async {
    final db = await database;
    final rows = await db.query(
      'orders',
      where: userId == null ? null : 'userId = ?',
      whereArgs: userId == null ? null : [userId],
      orderBy: 'createdAt DESC',
    );
    final result = <ShopOrder>[];
    for (final row in rows) {
      final items = await db.query(
        'order_items',
        where: 'orderId = ?',
        whereArgs: [row['id']],
      );
      result.add(_order(row, items));
    }
    return result;
  }

  Future<void> setOrderStatus(int orderId, String status) async {
    if (!OrderStatuses.all.contains(status)) {
      throw const MarketplaceException('Statut inconnu.');
    }
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
      );
      if (rows.isEmpty) {
        throw const MarketplaceException('Commande introuvable.');
      }
      final current = rows.first['status'] as String;
      if (current == status) return;
      final items = await txn.query(
        'order_items',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
      final cancelling =
          status == OrderStatuses.cancelled &&
          current != OrderStatuses.cancelled;
      final reopening =
          current == OrderStatuses.cancelled &&
          status != OrderStatuses.cancelled;
      if (reopening) {
        for (final item in items) {
          final productId = item['productId'] as int?;
          if (productId == null) continue;
          final quantity = item['quantity'] as int;
          final products = await txn.query(
            'products',
            where: 'id = ?',
            whereArgs: [productId],
          );
          if (products.isEmpty || (products.first['stock'] as int) < quantity) {
            throw const MarketplaceException(
              'Stock insuffisant pour réactiver cette commande.',
            );
          }
        }
      }
      Future<void> shiftStock(int delta) async {
        for (final item in items) {
          final productId = item['productId'] as int?;
          if (productId == null) continue;
          await txn.rawUpdate(
            'UPDATE products SET stock = stock + ? WHERE id = ?',
            [delta * (item['quantity'] as int), productId],
          );
        }
      }

      if (cancelling) await shiftStock(1);
      if (reopening) await shiftStock(-1);
      await txn.update(
        'orders',
        {'status': status},
        where: 'id = ?',
        whereArgs: [orderId],
      );
    });
  }

  ShopCategory _category(Map<String, Object?> row) => ShopCategory(
    id: row['id'] as int,
    name: row['name'] as String,
    icon: row['icon'] as String,
    sortOrder: row['sortOrder'] as int,
  );

  ShopProduct _product(Map<String, Object?> row) => ShopProduct(
    id: row['id'] as int,
    categoryId: row['categoryId'] as int,
    categoryName: row['categoryName'] as String,
    categoryIcon: row['categoryIcon'] as String,
    name: row['name'] as String,
    description: row['description'] as String,
    price: _asDouble(row['price']),
    stock: row['stock'] as int,
    active: (row['active'] as int) == 1,
  );

  ShopOrder _order(Map<String, Object?> row, List<Map<String, Object?>> items) {
    final note = row['note'] as String?;
    return ShopOrder(
      id: row['id'] as int,
      userId: row['userId'] as int,
      userName: row['userName'] as String,
      email: row['email'] as String,
      phone: row['phone'] as String,
      address: row['address'] as String,
      note: note == null || note.isEmpty ? null : note,
      status: row['status'] as String,
      total: _asDouble(row['total']),
      createdAt: DateTime.parse(row['createdAt'] as String),
      lines: items
          .map(
            (item) => OrderLine(
              productId: item['productId'] as int?,
              name: item['name'] as String,
              unitPrice: _asDouble(item['unitPrice']),
              quantity: item['quantity'] as int,
            ),
          )
          .toList(),
    );
  }

  double _asDouble(Object? value) => (value as num).toDouble();
}
