import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth/sign_out_button.dart';
import 'marketplace_provider.dart';
import 'models.dart';
import 'my_orders_screen.dart';
import 'shop_icons.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MarketplaceProvider>().loadAdminOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<MarketplaceProvider>();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gérer la boutique'),
          actions: const [SignOutButton()],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Catégories'),
              Tab(text: 'Articles'),
              Tab(text: 'Commandes'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _CategoriesTab(shop: shop),
            _ProductsTab(shop: shop),
            _OrdersTab(shop: shop),
          ],
        ),
      ),
    );
  }
}

class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab({required this.shop});

  final MarketplaceProvider shop;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shop.categories.isEmpty
          ? const Center(child: Text('Aucune catégorie.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: shop.categories.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final category = shop.categories[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Icon(shopIcon(category.icon))),
                    title: Text(category.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Modifier',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _editCategory(context, category),
                        ),
                        IconButton(
                          tooltip: 'Supprimer',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteCategory(context, category),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editCategory(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Catégorie'),
      ),
    );
  }

  Future<void> _editCategory(
    BuildContext context,
    ShopCategory? category,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CategoryDialog(category: category),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Catégorie enregistrée')));
    }
  }

  Future<void> _deleteCategory(
    BuildContext context,
    ShopCategory category,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la catégorie'),
        content: Text('Supprimer « ${category.name} » ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<MarketplaceProvider>().deleteCategory(category.id);
    } on MarketplaceException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.category});

  final ShopCategory? category;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _name;
  late String _icon;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.category?.name ?? '');
    _icon = widget.category?.icon ?? shopIconOptions.first.key;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.category == null
            ? 'Nouvelle catégorie'
            : 'Modifier la catégorie',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nom'),
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _icon,
            decoration: const InputDecoration(labelText: 'Icône'),
            items: [
              for (final option in shopIconOptions)
                DropdownMenuItem(
                  value: option.key,
                  child: Row(
                    children: [
                      Icon(option.icon),
                      const SizedBox(width: 12),
                      Text(option.label),
                    ],
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _icon = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<MarketplaceProvider>().saveCategory(
        id: widget.category?.id,
        name: _name.text,
        icon: _icon,
      );
      if (mounted) Navigator.pop(context, true);
    } on MarketplaceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ProductsTab extends StatelessWidget {
  const _ProductsTab({required this.shop});

  final MarketplaceProvider shop;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shop.products.isEmpty
          ? const Center(child: Text('Aucun article.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: shop.products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final product = shop.products[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(shopIcon(product.categoryIcon)),
                    ),
                    title: Text(product.name),
                    subtitle: Text(
                      '${product.categoryName} · ${euro(product.price)} · stock ${product.stock}'
                      '${product.active ? '' : ' · masqué'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Modifier',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _editProduct(context, product),
                        ),
                        IconButton(
                          tooltip: 'Supprimer',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteProduct(context, product),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: shop.categories.isEmpty
            ? null
            : () => _editProduct(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Article'),
      ),
    );
  }

  Future<void> _editProduct(BuildContext context, ShopProduct? product) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ProductDialog(product: product, categories: shop.categories),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Article enregistré')));
    }
  }

  Future<void> _deleteProduct(BuildContext context, ShopProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l\'article'),
        content: Text('Supprimer « ${product.name} » ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<MarketplaceProvider>().deleteProduct(product.id);
  }
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({required this.product, required this.categories});

  final ShopProduct? product;
  final List<ShopCategory> categories;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late int _categoryId;
  late bool _active;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _description = TextEditingController(text: product?.description ?? '');
    _price = TextEditingController(
      text: product == null ? '' : product.price.toStringAsFixed(2),
    );
    _stock = TextEditingController(
      text: product == null ? '0' : '${product.stock}',
    );
    _categoryId = product?.categoryId ?? widget.categories.first.id;
    _active = product?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.product == null ? 'Nouvel article' : 'Modifier l\'article',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _categoryId,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: [
                  for (final category in widget.categories)
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _categoryId = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nom obligatoire' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Prix (€)'),
                validator: (value) {
                  final price = double.tryParse(
                    (value ?? '').replaceAll(',', '.'),
                  );
                  if (price == null || price <= 0) return 'Prix invalide';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _stock,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stock'),
                validator: (value) {
                  final stock = int.tryParse(value ?? '');
                  if (stock == null || stock < 0) return 'Stock invalide';
                  return null;
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible dans la boutique'),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<MarketplaceProvider>().saveProduct(
        id: widget.product?.id,
        categoryId: _categoryId,
        name: _name.text,
        description: _description.text,
        price: double.parse(_price.text.replaceAll(',', '.')),
        stock: int.parse(_stock.text),
        active: _active,
      );
      if (mounted) Navigator.pop(context, true);
    } on MarketplaceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _OrdersTab extends StatelessWidget {
  const _OrdersTab({required this.shop});

  final MarketplaceProvider shop;

  @override
  Widget build(BuildContext context) {
    final orders = shop.adminOrders;
    if (orders.isEmpty) {
      return const Center(child: Text('Aucune commande.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = orders[index];
        return AdminOrderCard(
          order: order,
          onStatus: (status) async {
            try {
              await context.read<MarketplaceProvider>().setOrderStatus(
                order.id,
                status,
              );
            } on MarketplaceException catch (error) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(error.message)));
            }
          },
        );
      },
    );
  }
}
