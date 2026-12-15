import 'package:flutter/material.dart';

import 'models.dart';
import 'restaurant_store.dart';
import 'ui.dart';

class OrderList extends StatelessWidget {
  const OrderList({required this.store, this.uid, super.key});
  final RestaurantStore store;
  final String? uid;

  @override
  Widget build(BuildContext context) => Live(() => store.orders(uid: uid), (
    orders,
  ) {
    if (orders.isEmpty) {
      return Notice(
        Icons.receipt_long_outlined,
        'No orders yet',
        uid == null
            ? 'New orders will appear here.'
            : 'Placed orders will appear here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (uid != null) ...[
          Text('Your orders', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 12),
        ],
        for (final order in orders)
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined, color: orange),
              title: Text('Order #${order.reference}'),
              subtitle: Text(
                [
                  if (uid == null) order.customerName,
                  order.status.label,
                ].join(' · '),
              ),
              trailing: Text(money(order.total)),
              onTap: () => openPage(
                context,
                OrderPage(store: store, id: order.id, staff: uid == null),
              ),
            ),
          ),
      ],
    );
  });
}

class OrderPage extends StatefulWidget {
  const OrderPage({
    required this.store,
    required this.id,
    this.staff = false,
    this.confirmation = false,
    super.key,
  });
  final RestaurantStore store;
  final String id;
  final bool staff;
  final bool confirmation;

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  bool busy = false;

  Future<void> advance(RestaurantOrder order) async {
    setState(() => busy = true);
    try {
      await widget.store.advance(order);
      if (mounted) message(context, 'Order status updated.');
    } catch (failure) {
      if (mounted) message(context, errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.staff ? 'Order details' : 'Order tracking'),
    ),
    body: Live(() => widget.store.order(widget.id), (order) {
      if (order == null) {
        return const Notice(
          Icons.receipt_long_outlined,
          'Order unavailable',
          'Return to your order list and try again.',
        );
      }
      final next = order.status.next;
      final date = order.createdAt?.toLocal();
      final labels = MaterialLocalizations.of(context);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.confirmation)
            const Text(
              'Order confirmed',
              style: TextStyle(color: orange, fontWeight: FontWeight.bold),
            ),
          Text(
            'Order #${order.reference}',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          if (date != null)
            Text(
              '${labels.formatMediumDate(date)} · ${labels.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
            ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                for (final step in OrderStatus.values)
                  ListTile(
                    leading: Icon(
                      step.index <= order.status.index
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: step.index <= order.status.index
                          ? ink
                          : Colors.black38,
                    ),
                    title: Text(step.label),
                    trailing: step == order.status
                        ? const Text('Current')
                        : null,
                  ),
              ],
            ),
          ),
          if (widget.staff && next != null)
            FilledButton(
              onPressed: busy ? null : () => advance(order),
              child: Text(
                busy ? 'Updating…' : 'Mark as ${next.label.toLowerCase()}',
              ),
            ),
          const SizedBox(height: 16),
          Text('Order summary', style: Theme.of(context).textTheme.titleLarge),
          for (final line in order.items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${line['quantity']} × ${line['name']}'),
              subtitle: (line['addOns'] as List).isEmpty
                  ? null
                  : Text(
                      (line['addOns'] as List)
                          .cast<Data>()
                          .map((option) => option['name'])
                          .join(', '),
                    ),
              trailing: Text(money(line['total'] as int)),
            ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Total · Cash on delivery'),
            trailing: Text(
              money(order.total),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Text('Deliver to', style: Theme.of(context).textTheme.titleMedium),
          Text([order.customerName, order.address, order.phone].join('\n')),
        ],
      );
    }),
  );
}
