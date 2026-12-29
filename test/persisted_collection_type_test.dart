import 'package:animekitchen/features/favorites/data/shared_preferences_favorites_repository.dart';
import 'package:animekitchen/features/shopping/data/shared_preferences_shopping_repository.dart';
import 'package:animekitchen/features/shopping/domain/shopping_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shoppingKey = 'shopping_list_items_v1';
  const favoritesKey = 'favorite_recipe_ids_v1';

  for (final raw in <Object>[true, 42, 2.5, 'legacy']) {
    test(
      'wrong persisted collection type $raw is recoverable on explicit edit',
      () async {
        SharedPreferences.setMockInitialValues({
          shoppingKey: raw,
          favoritesKey: raw,
        });
        final prefs = await SharedPreferences.getInstance();
        final shopping = SharedPreferencesShoppingRepository(prefs);
        final favorites = SharedPreferencesFavoritesRepository(prefs);
        expect(shopping.loadItems(), isEmpty);
        expect(favorites.loadFavoriteIds(), isEmpty);
        expect(prefs.get(shoppingKey), raw);
        expect(prefs.get(favoritesKey), raw);
        await shopping.saveItems([
          ShoppingItem(id: 'new', name: 'Tea', recipeSource: 'Manual'),
        ]);
        await favorites.saveFavoriteIds({'recipe'});
        expect(shopping.loadItems().map((item) => item.id), ['new']);
        expect(favorites.loadFavoriteIds(), {'recipe'});
      },
    );
  }

  test('valid and rejected shopping rows plus favorites survive view and edit',
      () async {
    const valid = '{"id":"first","name":"Rice","recipeSource":"Manual"}';
    const rejected = '{invalid json';
    SharedPreferences.setMockInitialValues({
      shoppingKey: [valid, rejected, rejected],
      favoritesKey: ['b', 'a', 'b'],
    });
    final prefs = await SharedPreferences.getInstance();
    final shopping = SharedPreferencesShoppingRepository(prefs);
    final favorites = SharedPreferencesFavoritesRepository(prefs);
    expect(shopping.loadItems().map((item) => item.id), ['first']);
    expect(favorites.loadFavoriteIds(), {'a', 'b'});
    expect(prefs.getStringList(shoppingKey), [valid, rejected, rejected]);
    expect(prefs.getStringList(favoritesKey), ['b', 'a', 'b']);
    await shopping.saveItems(shopping.loadItems());
    expect(
      prefs.getStringList(shoppingKey)!.where((row) => row == rejected),
      [rejected, rejected],
    );
    await favorites.saveFavoriteIds(favorites.loadFavoriteIds());
    expect(prefs.getStringList(favoritesKey), ['a', 'b']);
  });
}
