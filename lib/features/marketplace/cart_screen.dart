import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import 'marketplace_provider.dart';
import 'models.dart';
import 'my_orders_screen.dart';
import 'shop_icons.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<MarketplaceProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Panier')),
      body: shop.cart.isEmpty
          ? const Center(child: Text('Votre panier est vide.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final line in shop.cart) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(shopIcon(line.categoryIcon)),
                      ),
                      title: Text(line.name),
                      subtitle: Text(
                        '${euro(line.price)} · ${line.stock} en stock',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Diminuer',
                            onPressed: () => _setQty(line, line.quantity - 1),
                            icon: const Icon(Icons.remove),
                          ),
                          Text('${line.quantity}'),
                          IconButton(
                            tooltip: 'Augmenter',
                            onPressed: line.quantity < line.stock
                                ? () => _setQty(line, line.quantity + 1)
                                : null,
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                Text(
                  'Livraison',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Téléphone',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        validator: (value) => (value ?? '').trim().length < 8
                            ? 'Numéro trop court'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _address,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Adresse de livraison',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                        validator: (value) => (value ?? '').trim().length < 5
                            ? 'Adresse trop courte'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _note,
                        decoration: const InputDecoration(
                          labelText: 'Note (facultatif)',
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      'Total',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    Text(
                      euro(shop.cartTotal),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _sending ? null : () => _checkout(shop),
                  child: Text(_sending ? 'Commande en cours…' : 'Commander'),
                ),
              ],
            ),
    );
  }

  Future<void> _setQty(CartLine line, int quantity) async {
    try {
      await context.read<MarketplaceProvider>().setCartQuantity(
        line.productId,
        quantity,
      );
    } on MarketplaceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _checkout(MarketplaceProvider shop) async {
    if (!_formKey.currentState!.validate()) return;
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    setState(() => _sending = true);
    try {
      final id = await context.read<MarketplaceProvider>().placeOrder(
        userName: user.name,
        email: user.email,
        phone: _phone.text,
        address: _address.text,
        note: _note.text,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Commande n°$id enregistrée'),
          action: SnackBarAction(
            label: 'Voir',
            onPressed: () => navigator.push(
              MaterialPageRoute(builder: (_) => const MyOrdersScreen()),
            ),
          ),
        ),
      );
    } on MarketplaceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
