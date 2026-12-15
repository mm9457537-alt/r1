import 'package:flutter_test/flutter_test.dart';
import 'package:p07_restaurant/models.dart';

void main() {
  test('converts EGP input to integer piastres', () {
    expect(parsePrice(' 125.50 '), 12550);
    expect(parsePrice('0.1'), 10);
    expect(parsePrice('30'), 3000);
    expect(parsePrice('2.999'), isNull);
    expect(parsePrice('-1'), isNull);
  });

  test('cart totals account for options, quantities, edits and removals', () {
    const meal = Meal(
      id: 'kofta',
      categoryId: 'mains',
      name: 'Kofta',
      description: 'Grilled',
      price: 12500,
      available: true,
      addOns: [AddOn('Tahini', 1250)],
    );
    final cart = Cart();
    addTearDown(cart.dispose);

    cart.setLine(const CartLine(meal, [AddOn('Tahini', 1250)], 2));
    cart.setLine(const CartLine(meal, [], 1));
    expect(cart.total, 40000);
    expect(cart.count, 3);
    expect(cart.lines.first.toData()['total'], 27500);

    cart.setLine(const CartLine(meal, [], 2), 0);
    expect(cart.total, 37500);
    cart.remove(1);
    expect(cart.total, 25000);
    cart.clear();
    expect(cart.total, 0);
  });

  test('each order status advances only to the next step', () {
    expect(OrderStatus.placed.next, OrderStatus.preparing);
    expect(OrderStatus.preparing.next, OrderStatus.outForDelivery);
    expect(OrderStatus.outForDelivery.next, OrderStatus.delivered);
    expect(OrderStatus.delivered.next, isNull);
  });
}
