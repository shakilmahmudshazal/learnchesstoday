import 'package:chesspro/core/app.dart';
import 'package:chesspro/core/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The asset cache would otherwise hand a finished test's futures to the next.
  setUp(rootBundle.clear);

  testWidgets('learn a first move from the catalog', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: const ChessProApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Italian Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Essentials'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Play e4.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('square-e2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('square-e4')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Play Nf3.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('catalog and trainer fit a phone screen', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: const ChessProApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Italian Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Essentials'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('square-h1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
