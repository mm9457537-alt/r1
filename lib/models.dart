import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

typedef Data = Map<String, dynamic>;

String money(int piastres) => 'EGP ${(piastres / 100).toStringAsFixed(2)}';

int? parsePrice(String value) {
  final match = RegExp(r'^(\d{1,5})(?:\.(\d{1,2}))?$').firstMatch(value.trim());
  if (match == null) return null;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}

class MenuCategory {
  const MenuCategory(this.id, this.name);
  final String id;
  final String name;

  factory MenuCategory.read(DocumentSnapshot<Data> doc) =>
      MenuCategory(doc.id, doc.data()!['name'] as String);
}

class AddOn {
  const AddOn(this.name, this.price);
  final String name;
  final int price;

  factory AddOn.read(Data data) =>
      AddOn(data['name'] as String, data['price'] as int);

  Data toData() => {'name': name, 'price': price};
}

class Meal {
  const Meal({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    required this.available,
    required this.addOns,
  });

  final String id;
  final String categoryId;
  final String name;
  final String description;
  final int price;
  final bool available;
  final List<AddOn> addOns;

  factory Meal.read(DocumentSnapshot<Data> doc) {
    final data = doc.data()!;
    return Meal(
      id: doc.id,
      categoryId: data['categoryId'] as String,
      name: data['name'] as String,
      description: data['description'] as String,
      price: data['price'] as int,
      available: data['available'] as bool,
      addOns: (data['addOns'] as List).cast<Data>().map(AddOn.read).toList(),
    );
  }

  Data toData() => {
    'categoryId': categoryId,
    'name': name,
    'description': description,
    'price': price,
    'available': available,
    'addOns': addOns.map((option) => option.toData()).toList(),
  };
}

class CartLine {
  const CartLine(this.meal, this.addOns, this.quantity);
  final Meal meal;
  final List<AddOn> addOns;
  final int quantity;
  int get total =>
      (meal.price +
          addOns.fold<int>(0, (total, option) => total + option.price)) *
      quantity;

  Data toData() => {
    'mealId': meal.id,
    'name': meal.name,
    'price': meal.price,
    'addOns': addOns.map((option) => option.toData()).toList(),
    'quantity': quantity,
    'total': total,
  };
}

class Cart extends ChangeNotifier {
  List<CartLine> _lines = [];
  List<CartLine> get lines => List.unmodifiable(_lines);
  int get total => _lines.fold(0, (total, line) => total + line.total);
  int get count => _lines.fold(0, (total, line) => total + line.quantity);

  void replaceAll(List<CartLine> lines) {
    _lines = [...lines];
    notifyListeners();
  }

  void setLine(CartLine line, [int? index]) {
    if (index == null) {
      _lines.add(line);
    } else {
      _lines[index] = line;
    }
    notifyListeners();
  }

  void remove(int index) {
    _lines.removeAt(index);
    notifyListeners();
  }

  void clear() => replaceAll([]);
}

enum OrderStatus {
  placed('Placed'),
  preparing('Preparing'),
  outForDelivery('Out for delivery'),
  delivered('Delivered');

  const OrderStatus(this.label);
  final String label;
  OrderStatus? get next =>
      this == delivered ? null : OrderStatus.values[index + 1];
}

class RestaurantOrder {
  RestaurantOrder.read(DocumentSnapshot<Data> doc)
    : id = doc.id,
      customerName = doc.data()!['customerName'] as String,
      phone = doc.data()!['phone'] as String,
      address = doc.data()!['address'] as String,
      total = doc.data()!['total'] as int,
      items = (doc.data()!['items'] as List).cast<Data>(),
      status = OrderStatus.values.byName(doc.data()!['status'] as String),
      createdAt = (doc.data()!['createdAt'] as Timestamp?)?.toDate();

  final String id;
  final String customerName;
  final String phone;
  final String address;
  final int total;
  final List<Data> items;
  final OrderStatus status;
  final DateTime? createdAt;
  String get reference => id.substring(0, id.length.clamp(0, 8)).toUpperCase();
}
