import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../auth/auth_provider.dart';
import '../auth/sign_out_button.dart';
import 'admin_screen.dart';
import 'cart_screen.dart';
import 'marketplace_provider.dart';
import 'models.dart';
import 'my_orders_screen.dart';
import 'product_screen.dart';
import 'shop_icons.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  int? _categoryId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requested = context.watch<AppNav>().shopCategory;
    if (requested == null) return;
    final categories = context.watch<MarketplaceProvider>().categories;
    for (final category in categories) {
      if (category.name.toLowerCase() == requested.toLowerCase()) {
        _categoryId = category.id;
        context.read<AppNav>().clearShopCategory();
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<MarketplaceProvider>();
    final isAdmin = context.watch<AuthProvider>().user?.isAdmin ?? false;
    final scheme = Theme.of(context).colorScheme;
    final products = shop.visibleProducts(_categoryId);
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Boutique'),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Administration',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminScreen()),
              ),
            ),
          IconButton(
            tooltip: 'Mes commandes',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyOrdersScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Panier',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CartScreen()),
            ),
            icon: Badge(
              isLabelVisible: shop.cartCount > 0,
              label: Text('${shop.cartCount}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          const SignOutButton(),
        ],
      ),
      body: shop.loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isAdmin)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          child: Icon(
                            Icons.admin_panel_settings_outlined,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        title: const Text(
                          'Gérer la boutique',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          'Catégories, articles et commandes',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AdminScreen()),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text(
                    'Compléments et textile',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: const Text('Tout'),
                          selected: _categoryId == null,
                          onSelected: (_) => setState(() => _categoryId = null),
                        ),
                      ),
                      for (final category in shop.categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: Icon(shopIcon(category.icon), size: 18),
                            label: Text(category.name),
                            selected: _categoryId == category.id,
                            onSelected: (_) => setState(
                              () => _categoryId = _categoryId == category.id
                                  ? null
                                  : category.id,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: products.isEmpty
                      ? const Center(
                          child: Text('Aucun article dans cette catégorie.'),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: wide ? 3 : 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: wide ? 0.82 : 0.72,
                              ),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            return _ProductCard(
                              product: product,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProductScreen(product: product),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final ShopProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 72,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  shopIcon(product.categoryIcon),
                  color: scheme.onPrimaryContainer,
                  size: 32,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                product.categoryName,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text(
                euro(product.price),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                product.stock == 0 ? 'Rupture' : '${product.stock} en stock',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: product.stock == 0
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
