import 'package:flutter/material.dart';

import 'models.dart';
import 'orders.dart';
import 'restaurant_store.dart';
import 'ui.dart';

class CustomerHome extends StatefulWidget {
  const CustomerHome({
    required this.store,
    required this.cart,
    required this.uid,
    required this.name,
    required this.profile,
    super.key,
  });

  final RestaurantStore store;
  final Cart cart;
  final String uid;
  final String name;
  final Widget Function() profile;

  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<CustomerHome> {
  int tab = 0;
  String? pendingOrderId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Wordmark(),
      actions: [
        IconButton(
          tooltip: 'Profile',
          onPressed: () => openPage(context, widget.profile()),
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    ),
    body: switch (tab) {
      1 => MenuView(store: widget.store, cart: widget.cart),
      2 => OrderList(store: widget.store, uid: widget.uid),
      3 => CartView(
        cart: widget.cart,
        onBrowse: () => setState(() => tab = 1),
        checkout: () => CheckoutPage(
          id: pendingOrderId ??= widget.store.newOrderId(),
          store: widget.store,
          cart: widget.cart,
          uid: widget.uid,
          name: widget.name,
          onOrdered: () => setState(() {
            pendingOrderId = null;
            tab = 2;
          }),
        ),
      ),
      _ => _home(context),
    },
    bottomNavigationBar: ListenableBuilder(
      listenable: widget.cart,
      builder: (context, _) => NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: widget.cart.count > 0,
              label: Text('${widget.cart.count}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            label: 'Cart',
          ),
        ],
      ),
    ),
  );

  Widget _home(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.ramen_dining_rounded,
              color: Color(0xfff5bb8f),
              size: 54,
            ),
            const SizedBox(height: 28),
            Text(
              widget.name.isEmpty
                  ? 'What’s for dinner?'
                  : 'Hungry, ${widget.name.split(' ').first}?',
              style: Theme.of(context).textTheme.headlineLarge
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose a meal, make it yours, and get it delivered.',
              style: TextStyle(color: Color(0xffe4e8df)),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xfff5bb8f),
                foregroundColor: ink,
              ),
              onPressed: () => setState(() => tab = 1),
              child: const Text('Browse menu'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          leading: const Icon(Icons.receipt_long_outlined, color: orange),
          title: const Text('Track an order'),
          subtitle: const Text('See preparation and delivery updates'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => setState(() => tab = 2),
        ),
      ),
    ],
  );
}

class MenuView extends StatefulWidget {
  const MenuView({required this.store, required this.cart, super.key});
  final RestaurantStore store;
  final Cart cart;

  @override
  State<MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends State<MenuView> {
  String? category;

  @override
  Widget build(BuildContext context) => Live(widget.store.categories, (
    categories,
  ) {
    final current = categories.any((item) => item.id == category)
        ? category
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Text('Menu', style: Theme.of(context).textTheme.headlineLarge),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: current == null,
                onSelected: (_) => setState(() => category = null),
              ),
              for (final item in categories)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(item.name),
                    selected: current == item.id,
                    onSelected: (_) => setState(() => category = item.id),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Live(widget.store.meals, (meals) {
            final visible = meals
                .where((meal) => current == null || current == meal.categoryId)
                .toList();
            if (visible.isEmpty) {
              return const Notice(
                Icons.restaurant_menu,
                'No meals here yet',
                'Try another category or check back later.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final meal = visible[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xfff1ddcb),
                      child: Icon(Icons.restaurant_rounded, color: orange),
                    ),
                    title: Text(
                      meal.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      meal.available
                          ? meal.description
                          : 'Currently unavailable',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text(
                      money(meal.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    onTap: () => openPage(
                      context,
                      Scaffold(
                        appBar: AppBar(title: const Text('Meal details')),
                        body: Live(
                          () => widget.store.meal(meal.id),
                          (current) => current == null
                              ? const Notice(
                                  Icons.no_meals,
                                  'Meal unavailable',
                                  'This meal was removed from the menu.',
                                )
                              : MealEditor(meal: current, cart: widget.cart),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ],
    );
  });
}

class MealEditor extends StatefulWidget {
  const MealEditor({
    required this.meal,
    required this.cart,
    this.editIndex,
    super.key,
  });
  final Meal meal;
  final Cart cart;
  final int? editIndex;

  @override
  State<MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<MealEditor> {
  late final CartLine? original = widget.editIndex == null
      ? null
      : widget.cart.lines[widget.editIndex!];
  late final Set<String> selected = {
    for (final option in original?.addOns ?? <AddOn>[]) option.name,
  };
  late int quantity = original?.quantity ?? 1;

  @override
  Widget build(BuildContext context) {
    final meal = widget.meal;
    final line = CartLine(
      meal,
      meal.addOns.where((option) => selected.contains(option.name)).toList(),
      quantity,
    );
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xffefdac9),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.restaurant_menu_rounded,
                  color: orange,
                  size: 46,
                ),
              ),
              const SizedBox(height: 18),
              Text(meal.name, style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 8),
              Text(meal.description),
              const SizedBox(height: 8),
              Text(
                money(meal.price),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!meal.available) const Text('Currently unavailable'),
              if (meal.addOns.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  'Optional add-ons',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final option in meal.addOns)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(option.name),
                    secondary: Text('+${money(option.price)}'),
                    value: selected.contains(option.name),
                    onChanged: (checked) => setState(() {
                      if (checked == true) {
                        selected.add(option.name);
                      } else {
                        selected.remove(option.name);
                      }
                    }),
                  ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(child: Text('Quantity')),
                  IconButton(
                    tooltip: 'Decrease quantity',
                    onPressed: quantity <= 1
                        ? null
                        : () => setState(() => quantity--),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$quantity'),
                  IconButton(
                    tooltip: 'Increase quantity',
                    onPressed: quantity >= 99
                        ? null
                        : () => setState(() => quantity++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
          ),
        ),
        SummaryBar(
          total: money(line.total),
          label: original == null ? 'Add to cart' : 'Save changes',
          onPressed: !meal.available
              ? null
              : () {
                  if (widget.editIndex == null &&
                      widget.cart.lines.length >= 30) {
                    message(
                      context,
                      'Your cart can hold up to 30 meal selections.',
                    );
                    return;
                  }
                  widget.cart.setLine(line, widget.editIndex);
                  Navigator.pop(context);
                  message(
                    context,
                    original == null ? 'Added to cart.' : 'Cart updated.',
                  );
                },
        ),
      ],
    );
  }
}

class CartView extends StatelessWidget {
  const CartView({
    required this.cart,
    required this.onBrowse,
    required this.checkout,
    super.key,
  });
  final Cart cart;
  final VoidCallback onBrowse;
  final Widget Function() checkout;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cart,
    builder: (context, _) {
      final lines = cart.lines;
      if (lines.isEmpty) {
        return Notice(
          Icons.shopping_bag_outlined,
          'Your cart is empty',
          'Add a meal from the menu to get started.',
          action: FilledButton(
            onPressed: onBrowse,
            child: const Text('Browse menu'),
          ),
        );
      }
      return Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Your cart',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 12),
                for (final (index, line) in lines.indexed)
                  Card(
                    child: ListTile(
                      title: Text('${line.quantity} × ${line.meal.name}'),
                      subtitle: Text(
                        [
                          if (line.addOns.isNotEmpty)
                            line.addOns.map((option) => option.name).join(', '),
                          money(line.total),
                        ].join('\n'),
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove ${line.meal.name}',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => cart.remove(index),
                      ),
                      onTap: () => openPage(
                        context,
                        Scaffold(
                          appBar: AppBar(title: const Text('Edit meal')),
                          body: MealEditor(
                            meal: line.meal,
                            cart: cart,
                            editIndex: index,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SummaryBar(
            total: money(cart.total),
            label: 'Checkout',
            onPressed: () => openPage(context, checkout()),
          ),
        ],
      );
    },
  );
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    required this.id,
    required this.store,
    required this.cart,
    required this.uid,
    required this.name,
    required this.onOrdered,
    super.key,
  });
  final String id;
  final RestaurantStore store;
  final Cart cart;
  final String uid;
  final String name;
  final VoidCallback onOrdered;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final form = GlobalKey<FormState>();
  final phone = TextEditingController();
  final address = TextEditingController();
  late final name = TextEditingController(text: widget.name);
  bool busy = false;
  String? problem;

  Future<void> submit() async {
    if (busy || widget.cart.lines.isEmpty || !form.currentState!.validate()) {
      return;
    }
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await widget.store.placeOrder(
        id: widget.id,
        uid: widget.uid,
        name: name.text.trim(),
        phone: phone.text.trim(),
        address: address.text.trim(),
        lines: widget.cart.lines,
      );
      if (!mounted) return;
      widget.cart.clear();
      widget.onOrdered();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              OrderPage(store: widget.store, id: widget.id, confirmation: true),
        ),
      );
    } on MenuChanged catch (failure) {
      if (!mounted) return;
      widget.cart.replaceAll(failure.lines);
      setState(
        () => problem = [
          ...failure.messages,
          if (failure.lines.isNotEmpty)
            'Review the updated items and total before placing the order.',
        ].join('\n'),
      );
    } catch (failure) {
      if (mounted) setState(() => problem = errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Delivery details',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: name,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Recipient name'),
              validator: (value) =>
                  requiredText(value, 'the recipient’s name', 80),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: phone,
              enabled: !busy,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
              validator: (value) =>
                  RegExp(r'^\+?[0-9][0-9 -]{6,18}[0-9]$')
                      .hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Enter a valid phone number.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: address,
              enabled: !busy,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Delivery address'),
              validator: (value) =>
                  requiredText(value, 'your delivery address', 250),
            ),
            const SizedBox(height: 16),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.payments_outlined),
              title: Text('Cash on delivery'),
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  problem!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            for (final line in widget.cart.lines)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${line.quantity} × ${line.meal.name}'),
                subtitle: line.addOns.isEmpty
                    ? null
                    : Text(line.addOns.map((option) => option.name).join(', ')),
                trailing: Text(money(line.total)),
              ),
            if (widget.cart.lines.isEmpty)
              const Text(
                'The cart is empty. Return to the menu to add another meal.',
              ),
          ],
        ),
      ),
      bottomNavigationBar: SummaryBar(
        total: money(widget.cart.total),
        label: busy ? 'Placing order…' : 'Place order',
        onPressed: busy || widget.cart.lines.isEmpty ? null : submit,
      ),
    ),
  );
}
