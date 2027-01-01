import 'dart:convert';

import 'package:animekitchen/features/recipes/domain/recipe.dart';
import 'package:animekitchen/features/recipes/presentation/screens/cooking_mode_screen.dart';
import 'package:animekitchen/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _recipe = Recipe(
  id: 'recipe_ui_resume',
  contentVersion: 1,
  contentOrigin: RecipeContentOrigin.original,
  title: 'Riso di prova',
  animeSource: 'Test',
  prepMinutes: 5,
  cookMinutes: 10,
  servings: 2,
  difficulty: RecipeDifficulty.easy,
  ingredients: [
    RecipeIngredient(id: 'rice', name: 'Riso', quantity: 150, unit: 'g'),
  ],
  steps: [
    RecipeStep(id: 'wash', text: 'Lava il riso.'),
    RecipeStep(id: 'cook', text: 'Cuoci il riso.', timerSeconds: 60),
  ],
);

const _timerRecipe = Recipe(
  id: 'recipe_ui_resume',
  contentVersion: 1,
  contentOrigin: RecipeContentOrigin.original,
  title: 'Riso di prova',
  animeSource: 'Test',
  prepMinutes: 5,
  cookMinutes: 10,
  servings: 2,
  difficulty: RecipeDifficulty.easy,
  ingredients: [
    RecipeIngredient(id: 'rice', name: 'Riso', quantity: 150, unit: 'g'),
  ],
  steps: [RecipeStep(id: 'cook', text: 'Cuoci il riso.', timerSeconds: 30)],
);

Widget _app([Recipe recipe = _recipe]) => MaterialApp(
  locale: const Locale('it'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: CookingModeScreen(recipe: recipe, servings: 4),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('reset confirmation preserves progress and timer until approved',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    final stored = jsonEncode({
      'stepId': 'cook',
      'completedStepIds': ['wash'],
      'timerStepId': 'cook',
      'remainingSeconds': 30,
    });
    SharedPreferences.setMockInitialValues({key: stored});
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final reset = find.byTooltip('Ricomincia la preparazione');

    void expectPreserved() {
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Passaggio 2 / 2'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('00:30'), findsOneWidget);
      expect(prefs.getString(key), stored);
    }

    expectPreserved();
    final request = tester.widget<IconButton>(reset).onPressed!;
    request();
    request(); // A second queued invocation must not stack another dialog.
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Annulla'), findsOneWidget);
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expectPreserved();

    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expectPreserved();

    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expectPreserved();

    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(prefs.getString(key), stored);
    await tester.tap(find.widgetWithText(
      FilledButton, 'Ricomincia la preparazione',
    ));
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(find.text('0 / 2'), findsOneWidget);
    expect(find.text('00:30'), findsNothing);
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['completedStepIds'], isEmpty);
    expect(saved.containsKey('timerStepId'), isFalse);
    expect(saved.containsKey('remainingSeconds'), isFalse);
    expect(saved.containsKey('deadlineEpochMs'), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    request(); // Previously captured callback after disposal.
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('running deadline continues while reset confirmation is open',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    final deadline = DateTime.now().millisecondsSinceEpoch + 25000;
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'completedStepIds': ['wash'],
        'timerStepId': 'cook',
        'remainingSeconds': 25,
        'deadlineEpochMs': deadline,
      }),
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final timer = find.byWidgetPredicate(
      (widget) => widget is Text &&
          RegExp(r'^\d\d:\d\d
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(find.text('Porzioni da preparare: 4'), findsOneWidget);

    await tester.tap(find.text('Segna come completato'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('Successivo'));
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);

    // The ingredients accordion is below the fold on a phone viewport.
    await tester.scrollUntilVisible(
      find.text('Ingredienti'), 240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Ingredienti'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('300 g Riso'), 150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('300 g Riso'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Start after an expired restored timer begins a new countdown',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"cook","timerStepId":"cook","remainingSeconds":30,'
          '"deadlineEpochMs":1}',
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    expect(find.text('00:00'), findsOneWidget);
    final prefsAfterExpiry = await SharedPreferences.getInstance();
    final completed = jsonDecode(prefsAfterExpiry.getString(
      'cooking_progress_v1_recipe_ui_resume',
    )!) as Map<String, dynamic>;
    expect(completed['remainingSeconds'], 0);
    expect(completed.containsKey('deadlineEpochMs'), isFalse);
    final start = find.text('Avvia');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pump();
    expect(find.text('00:30'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cooking_progress_v1_recipe_ui_resume'),
        contains('"remainingSeconds":30'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('restored completed timer does not announce again on resume',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'timerStepId': 'cook',
        'remainingSeconds': 0,
      }),
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final notice = AppLocalizations.of(
      tester.element(find.byType(CookingModeScreen)),
    )!.timerDoneBody;
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text(notice), findsNothing);

    // Flutter lifecycle notifications must include the intermediate states.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text(notice), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['remainingSeconds'], 0);
    expect(saved.containsKey('deadlineEpochMs'), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Start cannot extend a running restored countdown',
      (tester) async {
    final deadline = DateTime.now().add(const Duration(minutes: 1))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"cook","timerStepId":"cook","remainingSeconds":30,'
          '"deadlineEpochMs":$deadline}',
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final startButton = find.ancestor(
      of: find.text('Avvia'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(startButton).onPressed, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cooking_progress_v1_recipe_ui_resume'),
        contains('"deadlineEpochMs":$deadline'));
  });

  testWidgets('wrong preference type opens and is preserved until an edit',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({key: true});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(key), isTrue);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Segna come completato'));
    await tester.pumpAndSettle();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['completedStepIds'], ['wash']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('malformed timer does not erase otherwise valid progress',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'completedStepIds': ['wash'],
        'timerStepId': 'cook',
        'remainingSeconds': 30,
        'deadlineEpochMs': 'invalid',
      }),
    });
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['stepId'], 'cook');
    expect(saved['completedStepIds'], ['wash']);
    expect(saved.containsKey('timerStepId'), isFalse);
    expect(saved.containsKey('deadlineEpochMs'), isFalse);
  });

  testWidgets('stale step ids do not corrupt restored cooking session',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"deleted","completedStepIds":["wash","unknown"]}',
    });
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('running timer ignores repeated and stale Start callbacks',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final deadline = DateTime.now().millisecondsSinceEpoch + 20000;
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'timerStepId': 'cook',
        'remainingSeconds': 20,
        'deadlineEpochMs': deadline,
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() =>
        jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;

    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final start = find.ancestor(
      of: find.text('Avvia'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    await tester.tap(start);
    await tester.pump();
    expect(saved()['deadlineEpochMs'], deadline);

    await tester.tap(find.text('Pausa'));
    await tester.pumpAndSettle();
    expect(saved().containsKey('deadlineEpochMs'), isFalse);
    final remaining = saved()['remainingSeconds'] as int;
    expect(remaining, greaterThan(0));
    expect(remaining, lessThanOrEqualTo(20));

    final resume = tester.widget<FilledButton>(start).onPressed!;
    resume();
    await tester.pumpAndSettle();
    final resumedDeadline = saved()['deadlineEpochMs'];
    expect(resumedDeadline, isA<int>());
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    // A rapid event may already have captured the previous callback.
    // Wait a little in real time; DateTime.now is not the widget fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    resume();
    await tester.pump();
    expect(saved()['deadlineEpochMs'], resumedDeadline);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
).hasMatch(widget.data ?? ''),
    );
    int displayedSeconds() {
      final values = tester.widget<Text>(timer).data!.split(':');
      return int.parse(values[0]) * 60 + int.parse(values[1]);
    }

    final before = displayedSeconds();
    await tester.tap(find.byTooltip('Ricomincia la preparazione'));
    await tester.pumpAndSettle();
    // The timer's absolute deadline uses wall time, not Flutter fake time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(displayedSeconds(), lessThan(before));
    expect(displayedSeconds(), greaterThan(0));
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['deadlineEpochMs'], deadline);
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(displayedSeconds(), lessThan(before));
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('cooking step and completion survive route recreation',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(find.text('Porzioni da preparare: 4'), findsOneWidget);

    await tester.tap(find.text('Segna come completato'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('Successivo'));
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);

    // The ingredients accordion is below the fold on a phone viewport.
    await tester.scrollUntilVisible(
      find.text('Ingredienti'), 240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Ingredienti'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('300 g Riso'), 150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('300 g Riso'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Start after an expired restored timer begins a new countdown',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"cook","timerStepId":"cook","remainingSeconds":30,'
          '"deadlineEpochMs":1}',
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    expect(find.text('00:00'), findsOneWidget);
    final prefsAfterExpiry = await SharedPreferences.getInstance();
    final completed = jsonDecode(prefsAfterExpiry.getString(
      'cooking_progress_v1_recipe_ui_resume',
    )!) as Map<String, dynamic>;
    expect(completed['remainingSeconds'], 0);
    expect(completed.containsKey('deadlineEpochMs'), isFalse);
    final start = find.text('Avvia');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pump();
    expect(find.text('00:30'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cooking_progress_v1_recipe_ui_resume'),
        contains('"remainingSeconds":30'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('restored completed timer does not announce again on resume',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'timerStepId': 'cook',
        'remainingSeconds': 0,
      }),
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final notice = AppLocalizations.of(
      tester.element(find.byType(CookingModeScreen)),
    )!.timerDoneBody;
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text(notice), findsNothing);

    // Flutter lifecycle notifications must include the intermediate states.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text(notice), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['remainingSeconds'], 0);
    expect(saved.containsKey('deadlineEpochMs'), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Start cannot extend a running restored countdown',
      (tester) async {
    final deadline = DateTime.now().add(const Duration(minutes: 1))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"cook","timerStepId":"cook","remainingSeconds":30,'
          '"deadlineEpochMs":$deadline}',
    });
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final startButton = find.ancestor(
      of: find.text('Avvia'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(startButton).onPressed, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cooking_progress_v1_recipe_ui_resume'),
        contains('"deadlineEpochMs":$deadline'));
  });

  testWidgets('wrong preference type opens and is preserved until an edit',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({key: true});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(key), isTrue);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Segna come completato'));
    await tester.pumpAndSettle();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['completedStepIds'], ['wash']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('malformed timer does not erase otherwise valid progress',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'completedStepIds': ['wash'],
        'timerStepId': 'cook',
        'remainingSeconds': 30,
        'deadlineEpochMs': 'invalid',
      }),
    });
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 2 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(saved['stepId'], 'cook');
    expect(saved['completedStepIds'], ['wash']);
    expect(saved.containsKey('timerStepId'), isFalse);
    expect(saved.containsKey('deadlineEpochMs'), isFalse);
  });

  testWidgets('stale step ids do not corrupt restored cooking session',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'cooking_progress_v1_recipe_ui_resume':
          '{"stepId":"deleted","completedStepIds":["wash","unknown"]}',
    });
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Passaggio 1 / 2'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('running timer ignores repeated and stale Start callbacks',
      (tester) async {
    const key = 'cooking_progress_v1_recipe_ui_resume';
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final deadline = DateTime.now().millisecondsSinceEpoch + 20000;
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'stepId': 'cook',
        'timerStepId': 'cook',
        'remainingSeconds': 20,
        'deadlineEpochMs': deadline,
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() =>
        jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;

    await tester.pumpWidget(_app(_timerRecipe));
    await tester.pumpAndSettle();
    final start = find.ancestor(
      of: find.text('Avvia'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    await tester.tap(start);
    await tester.pump();
    expect(saved()['deadlineEpochMs'], deadline);

    await tester.tap(find.text('Pausa'));
    await tester.pumpAndSettle();
    expect(saved().containsKey('deadlineEpochMs'), isFalse);
    final remaining = saved()['remainingSeconds'] as int;
    expect(remaining, greaterThan(0));
    expect(remaining, lessThanOrEqualTo(20));

    final resume = tester.widget<FilledButton>(start).onPressed!;
    resume();
    await tester.pumpAndSettle();
    final resumedDeadline = saved()['deadlineEpochMs'];
    expect(resumedDeadline, isA<int>());
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    // A rapid event may already have captured the previous callback.
    // Wait a little in real time; DateTime.now is not the widget fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    resume();
    await tester.pump();
    expect(saved()['deadlineEpochMs'], resumedDeadline);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
