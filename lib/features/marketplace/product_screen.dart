import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'marketplace_provider.dart';
import 'models.dart';
import 'shop_icons.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.product});

  final ShopProduct product;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  int _quantity = 1;

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<MarketplaceProvider>();
    ShopProduct? match;
    for (final item in shop.products) {
      if (item.id == widget.product.id) match = item;
    }
    if (match == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Article')),
        body: const Center(child: Text('Cet article n\'existe plus.')),
      );
    }
    final product = match;
    final scheme = Theme.of(context).colorScheme;
    final selected = product.inStock ? _quantity.clamp(1, product.stock) : 1;

    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              shopIcon(product.categoryIcon),
              size: 64,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            product.categoryName,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: scheme.primary, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            product.name,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            euro(product.price),
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: scheme.primary, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            product.inStock ? '${product.stock} en stock' : 'Rupture de stock',
            style: TextStyle(
              color: product.inStock ? scheme.onSurfaceVariant : scheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Text(product.description),
          const SizedBox(height: 24),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: selected > 1
                    ? () => setState(() => _quantity--)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '$selected',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filledTonal(
                onPressed: product.inStock && selected < product.stock
                    ? () => setState(() => _quantity++)
                    : null,
                icon: const Icon(Icons.add),
              ),
              const Spacer(),
              Text(
                euro(product.price * selected),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: product.inStock
                ? () async {
                    try {
                      await context.read<MarketplaceProvider>().setCartQuantity(
                        product.id,
                        _cartQuantity(shop, product, selected),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ajouté au panier')),
                      );
                    } on MarketplaceException catch (error) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(error.message)));
                    }
                  }
                : null,
            icon: const Icon(Icons.shopping_bag_outlined),
            label: const Text('Ajouter au panier'),
          ),
        ],
      ),
    );
  }

  int _cartQuantity(
    MarketplaceProvider shop,
    ShopProduct product,
    int selected,
  ) {
    var already = 0;
    for (final line in shop.cart) {
      if (line.productId == product.id) already = line.quantity;
    }
    return already + selected;
  }
}
