import 'package:material_ui/material_ui.dart';

class ShopIconOption {
  final String key;
  final String label;
  final IconData icon;

  const ShopIconOption(this.key, this.label, this.icon);
}

const shopIconOptions = <ShopIconOption>[
  ShopIconOption('fitness_center', 'Haltères', Icons.fitness_center),
  ShopIconOption('science', 'Science', Icons.science_outlined),
  ShopIconOption('medication', 'Gélules', Icons.medication_outlined),
  ShopIconOption('checkroom', 'Textile', Icons.checkroom_outlined),
  ShopIconOption('storefront', 'Boutique', Icons.storefront_outlined),
  ShopIconOption('local_drink', 'Boisson', Icons.local_drink_outlined),
  ShopIconOption('spa', 'Bien-être', Icons.spa_outlined),
];

IconData shopIcon(String key) {
  for (final option in shopIconOptions) {
    if (option.key == key) return option.icon;
  }
  return Icons.storefront_outlined;
}
