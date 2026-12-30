import 'package:animekitchen/features/recipes/domain/recipe.dart';
import 'package:animekitchen/features/shopping/application/shopping_provider.dart';
import 'package:animekitchen/features/shopping/data/shared_preferences_shopping_repository.dart';
import 'package:animekitchen/features/shopping/domain/shopping_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Recipe _recipe(String id, String title, double grams, {String unit = 'g'}) =>
    Recipe(
      id: id,
      contentVersion: 1,
      contentOrigin: RecipeContentOrigin.original,
      title: title,
      animeSource: 'Test',
      prepMinutes: 10,
      cookMinutes: 20,
      servings: 2,
      difficulty: RecipeDifficulty.easy,
      ingredients: [
        RecipeIngredient(
          id: 'riso_cotto',
          name: 'rice',
          quantity: grams,
          unit: unit,
        ),
        const RecipeIngredient(
          id: 'cipollotto_fresco',
          name: 'spring onion',
          quantity: 1,
          unit: 'piece',
        ),
      ],
      steps: const [RecipeStep(id: 'step_one', text: 'Cook the rice.')],
    );

class _TrackedShoppingRepository extends SharedPreferencesShoppingRepository {
  _TrackedShoppingRepository(super.prefs);

  Future<void>? lastSave;

  @override
  Future<void> saveItems(List<ShoppingItem> items) =>
      lastSave = super.saveItems(items);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('recipe ingredient quantities scale and merge only in the same unit', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        shoppingRepositoryProvider.overrideWithValue(
          SharedPreferencesShoppingRepository(prefs),
        ),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(shoppingProvider.notifier);
    notifier.addManual('rice', 'Manual');
    notifier.addRecipe(_recipe('r1', 'A', 100), servings: 4);
    var items = container.read(shoppingProvider);
    expect(items.where((i) => i.name == 'rice'), hasLength(2));
    expect(items.first.quantity, isNull);
    expect(items.last.category, 'produce');

    notifier.addRecipe(_recipe('r2', 'B', 70), servings: 2);
    items = container.read(shoppingProvider);
    final rice = items.singleWhere((i) => i.name == 'rice' && i.quantity != null);
    expect(rice.quantity, 270); // 100 × (4/2) + 70 × (2/2).
    expect(rice.recipeSource, contains('A'));
    expect(rice.recipeSource, contains('B'));

    notifier.addRecipe(_recipe('r3', 'C', 50, unit: 'ml'), servings: 2);
    items = container.read(shoppingProvider);
    expect(items.where((i) => i.name == 'rice' && i.quantity != null), hasLength(2));

    notifier.setCategory(rice.id, 'pantry');
    expect(container.read(shoppingProvider).firstWhere((i) => i.id == rice.id).category, 'pantry');
    notifier.setCategory(rice.id, 'invalid');
    expect(container.read(shoppingProvider).firstWhere((i) => i.id == rice.id).category, 'pantry');
  });

  test('malformed stored rows do not prevent recovery of valid shopping items',
      () async {
    const key = 'shopping_list_items_v1';
    const rows = [
      '{"id":"first","name":"Rice","recipeSource":"Manual","isBought":true}',
      '{"id":7,"name":"Broken","recipeSource":"Manual"}',
      '{"id":"bad-quantity","name":"Salt","recipeSource":"Manual","quantity":"2"}',
      '{"id":"bad-bought","name":"Milk","recipeSource":"Manual","isBought":1}',
      '{"id":"missing-name","recipeSource":"Manual"}',
      '{"id":"overflow","name":"Sugar","recipeSource":"Import","quantity":1e999}',
      '[1,2]',
      '{invalid json',
      '{invalid json',
      '{"id":"last","name":"Oil","recipeSource":"Recipe","quantity":2,"unit":"ml","category":"pantry"}',
    ];
    SharedPreferences.setMockInitialValues({key: rows});
    final prefs = await SharedPreferences.getInstance();
    final repository = _TrackedShoppingRepository(prefs);
    final container = ProviderContainer(
      overrides: [shoppingRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final items = container.read(shoppingProvider);
    expect(items.map((item) => item.id), ['first', 'last']);
    expect(items.first.isBought, isTrue);
    expect(items.last.displayText, '2 ml Oil');
    expect(items.last.category, 'pantry');
    // Reading must not silently rewrite the persisted list.
    expect(prefs.getStringList(key), rows);

    final rejected = rows.sublist(1, rows.length - 1);
    void expectRejectedPreserved() {
      final persisted = prefs.getStringList(key)!;
      expect(persisted.where(rejected.contains), rejected);
      expect(persisted.length, repository.loadItems().length + rejected.length);
    }

    final notifier = container.read(shoppingProvider.notifier);
    notifier.toggle('first');
    await repository.lastSave!;
    expect(repository.loadItems().first.isBought, isFalse);
    expectRejectedPreserved();

    notifier.remove('last');
    await repository.lastSave!;
    expect(repository.loadItems().map((item) => item.id), ['first']);
    expectRejectedPreserved();

    notifier.addManual('Tea', 'Manual');
    await repository.lastSave!;
    expect(repository.loadItems().map((item) => item.name), ['Rice', 'Tea']);
    expectRejectedPreserved();

    // Repeated ordinary writes must not duplicate the rejected raw rows.
    notifier.toggle('first');
    await repository.lastSave!;
    expect(repository.loadItems().first.isBought, isTrue);
    expectRejectedPreserved();
  });

  test('duplicate readable IDs remain independently editable and stable',
      () async {
    const key = 'shopping_list_items_v1';
    const rows = [
      '{"id":"same","name":"Rice","recipeSource":"Manual"}',
      '{"id":"same","name":"Tea","recipeSource":"Manual"}',
      '{"id":"same-1","name":"Oil","recipeSource":"Manual"}',
      '{"id":"same","name":"Milk","recipeSource":"Manual"}',
      '{invalid json',
    ];
    SharedPreferences.setMockInitialValues({key: rows});
    final prefs = await SharedPreferences.getInstance();
    final repository = _TrackedShoppingRepository(prefs);
    final container = ProviderContainer(
      overrides: [shoppingRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    List<String> ids() =>
        repository.loadItems().map((item) => item.id).toList();
    expect(ids(), ['same', 'same-2', 'same-1', 'same-3']);
    expect(ids(), ['same', 'same-2', 'same-1', 'same-3']);
    expect(prefs.getStringList(key), rows);

    final notifier = container.read(shoppingProvider.notifier);
    notifier.toggle('same-2');
    await repository.lastSave!;
    expect(
      repository.loadItems().where((item) => item.isBought).map((item) => item.name),
      ['Tea'],
    );
    notifier.remove('same');
    await repository.lastSave!;
    expect(repository.loadItems().map((item) => item.name), ['Tea', 'Oil', 'Milk']);
    expect(ids(), ['same-2', 'same-1', 'same-3']);
    expect(prefs.getStringList(key)!.where((row) => row == '{invalid json'),
        ['{invalid json']);
  });

  test('new ID allocation reserves each ID across a batch', () {
    final occupied = {'stamp', 'stamp-1', 'recipe-stamp-0'};
    expect(allocateShoppingItemId('stamp', occupied), 'stamp-2');
    expect(allocateShoppingItemId('stamp', occupied), 'stamp-3');
    expect(allocateShoppingItemId('recipe-stamp-0', occupied), 'recipe-stamp-0-1');
    expect(allocateShoppingItemId('new', occupied), 'new');
    expect(occupied, hasLength(7));
  });

  test('legacy shopping data remains readable without category or quantity', () async {
    SharedPreferences.setMockInitialValues({
      'shopping_list_items_v1': [
        '{"id":"old","name":"Salt","recipeSource":"Manuale","isBought":true}',
      ],
    });
    final prefs = await SharedPreferences.getInstance();
    final repository = SharedPreferencesShoppingRepository(prefs);
    final items = repository.loadItems();
    expect(items, hasLength(1));
    expect(items.single.category, 'other');
    expect(items.single.isBought, isTrue);
    expect(items.single.displayText, 'Salt');
    await repository.saveItems(items);
    expect(ShoppingItem.fromJson(items.single.toJson()).id, 'old');
  });
}
