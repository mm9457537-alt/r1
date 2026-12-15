import 'package:flutter/material.dart';

import 'models.dart';
import 'orders.dart';
import 'restaurant_store.dart';
import 'ui.dart';

class StaffDashboard extends StatelessWidget {
  const StaffDashboard({required this.store, required this.profile, super.key});
  final RestaurantStore store;
  final Widget Function() profile;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Staff dashboard'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => openPage(context, profile()),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Orders'),
            Tab(text: 'Meals'),
            Tab(text: 'Categories'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          OrderList(store: store),
          StaffMeals(store: store),
          StaffCategories(store: store),
        ],
      ),
    ),
  );
}

class StaffCategories extends StatefulWidget {
  const StaffCategories({required this.store, super.key});
  final RestaurantStore store;

  @override
  State<StaffCategories> createState() => _StaffCategoriesState();
}

class _StaffCategoriesState extends State<StaffCategories> {
  bool busy = false;

  Future<void> perform(Future<void> Function() action, String success) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) message(context, success);
    } catch (failure) {
      if (mounted) message(context, errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([MenuCategory? category]) async {
    final form = GlobalKey<FormState>();
    var name = category?.name ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(category == null ? 'Add category' : 'Edit category'),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            initialValue: name,
            decoration: const InputDecoration(labelText: 'Category name'),
            onChanged: (value) => name = value,
            validator: (value) => requiredText(value, 'a category name', 60),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialog, name.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    await perform(
      () => widget.store.saveCategory(category?.id, result),
      'Category saved.',
    );
  }

  Future<void> delete(MenuCategory category) async {
    if (!await confirmDelete(context, category.name) || !mounted) return;
    await perform(
      () => widget.store.deleteCategory(category.id),
      'Category deleted.',
    );
  }

  @override
  Widget build(BuildContext context) => Live(
    widget.store.categories,
    (categories) => Column(
      children: [
        ListTile(
          title: const Text('Menu categories'),
          trailing: FilledButton.icon(
            onPressed: busy ? null : edit,
            icon: const Icon(Icons.add),
            label: const Text('Add category'),
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: categories.isEmpty
              ? const Notice(
                  Icons.category_outlined,
                  'No categories',
                  'Add a category before creating meals.',
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final category in categories)
                      Card(
                        child: ListTile(
                          title: Text(category.name),
                          onTap: busy ? null : () => edit(category),
                          trailing: IconButton(
                            tooltip: 'Delete ${category.name}',
                            onPressed: busy ? null : () => delete(category),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    ),
  );
}

class StaffMeals extends StatefulWidget {
  const StaffMeals({required this.store, super.key});
  final RestaurantStore store;

  @override
  State<StaffMeals> createState() => _StaffMealsState();
}

class _StaffMealsState extends State<StaffMeals> {
  bool busy = false;

  Future<void> delete(Meal meal) async {
    if (!await confirmDelete(context, meal.name) || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.store.deleteMeal(meal.id);
      if (mounted) message(context, 'Meal deleted.');
    } catch (failure) {
      if (mounted) message(context, errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Live(widget.store.categories, (
    categories,
  ) {
    final names = {
      for (final category in categories) category.id: category.name,
    };
    return Live(
      widget.store.meals,
      (meals) => Column(
        children: [
          ListTile(
            title: const Text('Restaurant menu'),
            trailing: FilledButton.icon(
              onPressed: busy || categories.isEmpty
                  ? null
                  : () => openPage(
                      context,
                      StaffMealEditor(
                        store: widget.store,
                        categories: categories,
                      ),
                    ),
              icon: const Icon(Icons.add),
              label: const Text('Add meal'),
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: meals.isEmpty
                ? Notice(
                    Icons.restaurant_menu,
                    'No meals',
                    categories.isEmpty
                        ? 'Create a category first.'
                        : 'Add a meal to publish the restaurant menu.',
                  )
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final meal in meals)
                        Card(
                          child: ListTile(
                            title: Text(meal.name),
                            subtitle: Text(
                              [
                                names[meal.categoryId] ?? 'Category missing',
                                money(meal.price),
                                if (!meal.available) 'Unavailable',
                              ].join(' · '),
                            ),
                            onTap: busy
                                ? null
                                : () => openPage(
                                    context,
                                    StaffMealEditor(
                                      store: widget.store,
                                      categories: categories,
                                      meal: meal,
                                    ),
                                  ),
                            trailing: IconButton(
                              tooltip: 'Delete ${meal.name}',
                              onPressed: busy ? null : () => delete(meal),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  });
}

class StaffMealEditor extends StatefulWidget {
  const StaffMealEditor({
    required this.store,
    required this.categories,
    this.meal,
    super.key,
  });
  final RestaurantStore store;
  final List<MenuCategory> categories;
  final Meal? meal;

  @override
  State<StaffMealEditor> createState() => _StaffMealEditorState();
}

class _StaffMealEditorState extends State<StaffMealEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.meal?.name);
  late final description = TextEditingController(
    text: widget.meal?.description,
  );
  late final price = TextEditingController(
    text: widget.meal == null
        ? ''
        : (widget.meal!.price / 100).toStringAsFixed(2),
  );
  late final addOns = [...?widget.meal?.addOns];
  late bool available = widget.meal?.available ?? true;
  late String? categoryId =
      widget.meal?.categoryId ?? widget.categories.firstOrNull?.id;
  bool busy = false;
  String? error;

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.saveMeal(
        Meal(
          id: widget.meal?.id ?? '',
          categoryId: categoryId!,
          name: name.text.trim(),
          description: description.text.trim(),
          price: parsePrice(price.text)!,
          available: available,
          addOns: addOns,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context);
      message(context, 'Meal saved.');
    } catch (failure) {
      if (mounted) setState(() => error = errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editAddOn([int? index]) async {
    final option = index == null ? null : addOns[index];
    var label = option?.name ?? '';
    var cost = option == null ? '' : (option.price / 100).toStringAsFixed(2);
    final optionForm = GlobalKey<FormState>();
    final result = await showDialog<AddOn>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(option == null ? 'Add an option' : 'Edit option'),
        content: Form(
          key: optionForm,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: label,
                onChanged: (value) => label = value,
                decoration: const InputDecoration(labelText: 'Option name'),
                validator: (value) {
                  final invalid = requiredText(value, 'an option name', 50);
                  if (invalid != null) return invalid;
                  final duplicate = addOns.indexed.any(
                    (entry) =>
                        entry.$1 != index &&
                        entry.$2.name.toLowerCase() ==
                            value!.trim().toLowerCase(),
                  );
                  return duplicate ? 'That option is already listed.' : null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: cost,
                onChanged: (value) => cost = value,
                decoration: const InputDecoration(labelText: 'Price in EGP'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) => parsePrice(value ?? '') == null
                    ? 'Enter an amount like 12.50.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (optionForm.currentState!.validate()) {
                Navigator.pop(dialog, AddOn(label.trim(), parsePrice(cost)!));
              }
            },
            child: const Text('Save option'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (index == null) {
        addOns.add(result);
      } else {
        addOns[index] = result;
      }
    });
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.meal == null ? 'Add meal' : 'Edit meal'),
      ),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue:
                  widget.categories.any((category) => category.id == categoryId)
                  ? categoryId
                  : null,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => categoryId = value),
              validator: (value) => value == null ? 'Choose a category.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: name,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Meal name'),
              validator: (value) => requiredText(value, 'a meal name', 80),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: description,
              enabled: !busy,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (value) => requiredText(value, 'a description', 300),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: price,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Price in EGP'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) => (parsePrice(value ?? '') ?? 0) <= 0
                  ? 'Enter a positive amount like 125.00.'
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available to order'),
              value: available,
              onChanged: busy
                  ? null
                  : (value) => setState(() => available = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Optional add-ons'),
              trailing: TextButton.icon(
                onPressed: busy || addOns.length >= 10 ? null : editAddOn,
                icon: const Icon(Icons.add),
                label: const Text('Add option'),
              ),
            ),
            for (final (index, option) in addOns.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(option.name),
                subtitle: Text(money(option.price)),
                onTap: busy ? null : () => editAddOn(index),
                trailing: IconButton(
                  tooltip: 'Remove ${option.name}',
                  icon: const Icon(Icons.close),
                  onPressed: busy
                      ? null
                      : () => setState(() => addOns.removeAt(index)),
                ),
              ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(busy ? 'Saving…' : 'Save meal'),
            ),
          ],
        ),
      ),
    ),
  );
}
