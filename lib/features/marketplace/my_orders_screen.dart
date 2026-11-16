import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'marketplace_provider.dart';
import 'models.dart';

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<MarketplaceProvider>().myOrders;
    return Scaffold(
      appBar: AppBar(title: const Text('Mes commandes')),
      body: orders.isEmpty
          ? const Center(child: Text('Vous n\'avez pas encore commandé.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _OrderCard(order: orders[index]),
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, this.onStatus});

  final ShopOrder order;
  final ValueChanged<String>? onStatus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateFormat('dd/MM/yyyy HH:mm')
        .format(order.createdAt.toLocal());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Commande n°${order.id}',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  euro(order.total),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(date, style: Theme.of(context).textTheme.bodySmall),
            if (onStatus != null) ...[
              const SizedBox(height: 4),
              Text('${order.userName} · ${order.email}'),
              Text(order.phone),
              Text(order.address),
            ],
            const SizedBox(height: 8),
            if (onStatus == null)
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(label: Text(OrderStatuses.label(order.status))),
              )
            else
              DropdownButton<String>(
                value: order.status,
                items: [
                  for (final status in OrderStatuses.all)
                    DropdownMenuItem(
                      value: status,
                      child: Text(OrderStatuses.label(status)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onStatus!(value);
                },
              ),
            const SizedBox(height: 8),
            for (final line in order.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(child: Text('${line.quantity} × ${line.name}')),
                    Text(euro(line.lineTotal)),
                  ],
                ),
              ),
            if (order.note != null) ...[
              const SizedBox(height: 8),
              Text('Note : ${order.note}'),
            ],
          ],
        ),
      ),
    );
  }
}

class AdminOrderCard extends StatelessWidget {
  const AdminOrderCard({
    super.key,
    required this.order,
    required this.onStatus,
  });

  final ShopOrder order;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    return _OrderCard(order: order, onStatus: onStatus);
  }
}
