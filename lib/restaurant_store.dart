import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';

class MenuChanged implements Exception {
  MenuChanged(this.lines, this.messages);
  final List<CartLine> lines;
  final List<String> messages;
}

class RestaurantStore {
  RestaurantStore(this.db);
  final FirebaseFirestore db;

  CollectionReference<Data> get users => db.collection('users');
  CollectionReference<Data> get _categories => db.collection('categories');
  CollectionReference<Data> get _meals => db.collection('meals');
  CollectionReference<Data> get _orders => db.collection('orders');

  Stream<List<MenuCategory>> categories() => _categories
      .orderBy('name')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(MenuCategory.read).toList());

  Stream<List<Meal>> meals() => _meals
      .orderBy('name')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Meal.read).toList());

  Stream<Meal?> meal(String id) => _meals
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? Meal.read(doc) : null);

  Future<void> ensureProfile(User user, {String? name}) async {
    final profile = users.doc(user.uid);
    await db.runTransaction((transaction) async {
      if ((await transaction.get(profile)).exists) return;
      transaction.set(profile, {
        'name': name ?? user.displayName ?? '',
        'email': user.email ?? '',
        'role': 'customer',
      });
    });
  }

  Future<void> saveCategory(String? id, String name) {
    if (id != null) return _categories.doc(id).update({'name': name});
    return _categories.doc().set({'name': name, 'mealCount': 0});
  }

  Future<void> deleteCategory(String id) => db.runTransaction((tx) async {
    final ref = _categories.doc(id);
    final category = await tx.get(ref);
    if (!category.exists) return;
    if (category.data()!['mealCount'] != 0) {
      throw StateError('Move or delete this category’s meals first.');
    }
    tx.delete(ref);
  });

  Future<void> saveMeal(Meal meal) => db.runTransaction((tx) async {
    final ref = meal.id.isEmpty ? _meals.doc() : _meals.doc(meal.id);
    final prior = await tx.get(ref);
    if (meal.id.isNotEmpty && !prior.exists) {
      throw StateError('This meal no longer exists.');
    }
    final oldCategory = prior.data()?['categoryId'] as String?;
    if (oldCategory != meal.categoryId) {
      final target = _categories.doc(meal.categoryId);
      if (!(await tx.get(target)).exists) {
        throw StateError('Choose an existing category.');
      }
      tx.update(target, {'mealCount': FieldValue.increment(1)});
      if (oldCategory != null) {
        tx.update(_categories.doc(oldCategory), {
          'mealCount': FieldValue.increment(-1),
        });
      }
    }
    tx.set(ref, meal.toData());
  });

  Future<void> deleteMeal(String id) => db.runTransaction((tx) async {
    final ref = _meals.doc(id);
    final meal = await tx.get(ref);
    if (!meal.exists) return;
    tx.update(_categories.doc(meal.data()!['categoryId'] as String), {
      'mealCount': FieldValue.increment(-1),
    });
    tx.delete(ref);
  });

  String newOrderId() => _orders.doc().id;

  Future<void> placeOrder({
    required String id,
    required String uid,
    required String name,
    required String phone,
    required String address,
    required List<CartLine> lines,
  }) => db.runTransaction((tx) async {
    final ref = _orders.doc(id);
    if ((await tx.get(ref)).exists) return;

    final currentMeals = <String, Meal?>{};
    final revised = <CartLine>[];
    final changes = <String>{};
    for (final line in lines) {
      final id = line.meal.id;
      if (!currentMeals.containsKey(id)) {
        final doc = await tx.get(_meals.doc(id));
        currentMeals[id] = doc.exists ? Meal.read(doc) : null;
      }
      final current = currentMeals[id];
      if (current == null || !current.available) {
        changes.add('${line.meal.name} is unavailable and was removed.');
        continue;
      }
      final currentOptions = {
        for (final option in current.addOns) option.name: option,
      };
      final selected = <AddOn>[];
      if (current.price != line.meal.price || current.name != line.meal.name) {
        changes.add('${line.meal.name} changed.');
      }
      for (final option in line.addOns) {
        final updated = currentOptions[option.name];
        if (updated == null) {
          changes.add('${option.name} was removed from ${current.name}.');
        } else {
          selected.add(updated);
          if (updated.price != option.price) {
            changes.add(
              'The price of ${option.name} changed on ${current.name}.',
            );
          }
        }
      }
      revised.add(CartLine(current, selected, line.quantity));
    }
    if (changes.isNotEmpty) throw MenuChanged(revised, changes.toList());
    tx.set(ref, {
      'customerUid': uid,
      'customerName': name,
      'phone': phone,
      'address': address,
      'items': revised.map((line) => line.toData()).toList(),
      'total': revised.fold<int>(0, (total, line) => total + line.total),
      'status': OrderStatus.placed.name,
      'payment': 'cashOnDelivery',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  });

  Stream<List<RestaurantOrder>> orders({String? uid}) {
    final Query<Data> query = uid == null
        ? _orders
        : _orders.where('customerUid', isEqualTo: uid);
    return query
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(RestaurantOrder.read).toList());
  }

  Stream<RestaurantOrder?> order(String id) => _orders
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? RestaurantOrder.read(doc) : null);

  Future<void> advance(RestaurantOrder order) async {
    final next = order.status.next;
    if (next == null) return;
    final ref = _orders.doc(order.id);
    await db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      if (!doc.exists || doc['status'] != order.status.name) {
        throw StateError(
          'This order has already changed. Refresh and try again.',
        );
      }
      tx.update(ref, {
        'status': next.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
