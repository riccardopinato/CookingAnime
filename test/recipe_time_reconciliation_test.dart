import 'package:animekitchen/features/recipes/data/recipe_catalog_source.dart';
import 'package:animekitchen/features/recipes/data/versioned_recipe_catalog_repository.dart';
import 'package:animekitchen/features/recipes/domain/recipe.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _locales = ['it', 'en', 'es', 'fr', 'de', 'pt'];
const _selectedPortions = {
  'it': 'porzioni selezionate',
  'en': 'selected number of servings',
  'es': 'porciones seleccionadas',
  'fr': 'nombre de portions choisi',
  'de': 'gewählte Portionszahl',
  'pt': 'número de porções selecionado',
};

Future<Map<String, Recipe>> _load(String locale) async {
  final recipes = await VersionedRecipeCatalogRepository(
    source: AssetRecipeCatalogSource(rootBundle),
    localeCode: locale,
  ).loadPublishedRecipes();
  return {for (final recipe in recipes) recipe.id: recipe};
}

RecipeStep _step(Recipe recipe, String id) {
  return recipe.steps.singleWhere((step) => step.id == id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('oven timer and separate resting timers reach all six runtime packs',
      () async {
    for (final locale in _locales) {
      final rows = await _load(locale);
      final cheesecake = rows['recipe_000069']!;
      expect(cheesecake.cookMinutes, 50, reason: locale);
      expect(cheesecake.prepMinutes, 20, reason: locale);
      expect(_step(cheesecake, 'step_7').timerSeconds, 3000, reason: locale);
      expect(_step(cheesecake, 'step_8').timerSeconds, 14400, reason: locale);
      final eggs = cheesecake.ingredients.singleWhere((item) => item.id == 'uovo');
      expect(eggs.quantity, 2, reason: locale);
      expect(eggs.displayTextScaled(0.5), startsWith('1 '), reason: locale);
      expect(eggs.displayTextScaled(2), startsWith('4 '), reason: locale);
      expect(_step(cheesecake, 'step_4').text,
          contains(_selectedPortions[locale]!), reason: locale);
      expect(eggs.note?.trim(), isNot(isNull), reason: locale);
      expect(eggs.note!.trim(), isNotEmpty, reason: locale);

      final potatoes = rows['recipe_000106']!;
      expect(potatoes.cookMinutes, 75, reason: locale);
      expect(potatoes.prepMinutes, 15, reason: locale);
      expect(_step(potatoes, 'step_4').timerSeconds, 4500, reason: locale);
      expect(_step(potatoes, 'step_6').timerSeconds, 600, reason: locale);
    }
  });

  test('stock preparation remains explicit in the packaged tonkotsu recipe',
      () async {
    for (final locale in _locales) {
      final tonkotsu = (await _load(locale))['recipe_000108']!;
      expect(tonkotsu.description, matches(RegExp(r'5\s*(?:[–-]|à)\s*6')),
          reason: locale);
      expect(tonkotsu.prepMinutes, 40, reason: locale);
      expect(tonkotsu.cookMinutes, 372, reason: locale);
      expect(_step(tonkotsu, 'step_1').timerSeconds, 1800, reason: locale);
      expect(_step(tonkotsu, 'step_2').timerSeconds, 600, reason: locale);
      expect(_step(tonkotsu, 'step_4').timerSeconds, 21600, reason: locale);
      expect(_step(tonkotsu, 'step_6').timerSeconds, 120, reason: locale);
    }
  });

  test('fallback safety instructions reach the relevant runtime stages',
      () async {
    for (final locale in ['es', 'de', 'pt']) {
      final rows = await _load(locale);
      final korokke = rows['recipe_000104']!;
      expect(_step(korokke, 'step_4').text, contains('71,1'), reason: locale);
      final mackerel = rows['recipe_000111']!;
      final check = locale == 'pt' ? 'step_5' : 'step_7';
      expect(_step(mackerel, check).text, contains('63'), reason: locale);
    }
  });

  test('Final49 egg safety reaches the operative steps in the four packs',
      () async {
    for (final locale in ['de', 'es']) {
      final katsudon = (await _load(locale))['recipe_000093']!;
      final finish = _step(katsudon, 'step_5');
      expect(finish.timerSeconds, 90, reason: locale);
      expect(finish.text, contains('71,1 °C'), reason: locale);
      expect(finish.text, contains(locale == 'de' ? 'ohne Garen' : 'sin cocción'),
          reason: locale);
    }
    for (final locale in ['es', 'pt']) {
      final ramen = (await _load(locale))['recipe_000095']!;
      final setup = _step(ramen, 'step_1').text;
      expect(setup, contains(locale == 'es' ? 'yema firmes' : 'gema firmes'),
          reason: locale);
      expect(setup, contains('pasteurizado'), reason: locale);
      expect(setup, isNot(contains('mal cozido')), reason: locale);
    }
  });
}
