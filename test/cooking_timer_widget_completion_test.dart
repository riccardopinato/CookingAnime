import 'package:animekitchen/features/recipes/presentation/widgets/cooking_timer_widget.dart';
import 'package:animekitchen/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Duration Function() elapsed, {bool reduceMotion = false, int minutes = 1}) =>
    MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: CookingTimerWidget(minutes: minutes, debugElapsed: elapsed),
        ),
      ),
    );

void main() {
  testWidgets('Pause at the expiry boundary still announces completion once',
      (tester) async {
    var elapsed = Duration.zero;
    await tester.pumpWidget(_app(() => elapsed));
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);

    // Pause refreshes elapsed time synchronously, before the next timer tick.
    await tester.tap(find.text('Pausa'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog), matching: find.byType(TextButton),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsNothing);
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('reduced motion during completion cancels only the animation',
      (tester) async {
    var elapsed = Duration.zero;
    Duration readElapsed() => elapsed;
    await tester.pumpWidget(_app(readElapsed));
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 250));

    // Rebuild the same timer while its completion animation is in progress.
    await tester.pumpWidget(_app(readElapsed, reduceMotion: true));
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reset while completing invalidates the old completion',
      (tester) async {
    var elapsed = Duration.zero;
    await tester.pumpWidget(_app(() => elapsed));
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('Reset'));
    elapsed = Duration.zero;
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsNothing);
    expect(find.text('01:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsOneWidget);
  });

  testWidgets('new duration invalidates the previous completion',
      (tester) async {
    var elapsed = Duration.zero;
    Duration readElapsed() => elapsed;
    await tester.pumpWidget(_app(readElapsed));
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(_app(readElapsed, minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsNothing);
    expect(find.text('02:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing a completing timer never opens a stale dialog',
      (tester) async {
    var elapsed = Duration.zero;
    await tester.pumpWidget(_app(() => elapsed));
    await tester.tap(find.text('Avvia'));
    await tester.pump();
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(find.text('Tempo scaduto!'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
