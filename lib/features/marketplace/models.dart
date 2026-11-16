class MarketplaceException implements Exception {
  final String message;
  const MarketplaceException(this.message);

  @override
  String toString() => message;
}

class ShopCategory {
  final int id;
  final String name;
  final String icon;
  final int sortOrder;

  const ShopCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.sortOrder,
  });
}

class ShopProduct {
  final int id;
  final int categoryId;
  final String categoryName;
  final String categoryIcon;
  final String name;
  final String description;
  final double price;
  final int stock;
  final bool active;

  const ShopProduct({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.name,
    required this.description,
    required this.price,
    required this.stock,
    required this.active,
  });

  bool get inStock => active && stock > 0;
}

class CartLine {
  final int productId;
  final String name;
  final String categoryIcon;
  final double price;
  final int stock;
  final bool active;
  final int quantity;

  const CartLine({
    required this.productId,
    required this.name,
    required this.categoryIcon,
    required this.price,
    required this.stock,
    required this.quantity,
    required this.active,
  });

  double get lineTotal => price * quantity;
}

class OrderLine {
  final int? productId;
  final String name;
  final double unitPrice;
  final int quantity;

  const OrderLine({
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
  });

  double get lineTotal => unitPrice * quantity;
}

class ShopOrder {
  final int id;
  final int userId;
  final String userName;
  final String email;
  final String phone;
  final String address;
  final String? note;
  final String status;
  final double total;
  final DateTime createdAt;
  final List<OrderLine> lines;

  const ShopOrder({
    required this.id,
    required this.userId,
    required this.userName,
    required this.email,
    required this.phone,
    required this.address,
    required this.note,
    required this.status,
    required this.total,
    required this.createdAt,
    required this.lines,
  });
}

class OrderStatuses {
  static const pending = 'en_attente';
  static const confirmed = 'confirmee';
  static const shipped = 'expediee';
  static const delivered = 'livree';
  static const cancelled = 'annulee';

  static const all = [pending, confirmed, shipped, delivered, cancelled];

  static String label(String code) => switch (code) {
    pending => 'En attente',
    confirmed => 'Confirmée',
    shipped => 'Expédiée',
    delivered => 'Livrée',
    cancelled => 'Annulée',
    _ => code,
  };
}

String euro(double value) {
  final fixed = value.toStringAsFixed(2).replaceAll('.', ',');
  return '$fixed €';
}
