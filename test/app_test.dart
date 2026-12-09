import 'package:chesspro/features/games/eval_bar.dart';
import 'package:chesspro/features/games/eval_graph.dart';
import 'package:chesspro/features/games/review_panel.dart';
import 'package:chesspro/core/app.dart';
import 'package:chesspro/core/providers.dart';
import 'package:chesspro/features/catalog/catalog_screen.dart';
import 'package:chesspro/features/games/review_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
    await tester.scrollUntilVisible(
      find.text('Italian Game'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Italian Game'));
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
    await tester.scrollUntilVisible(
      find.text('Italian Game'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Italian Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Italian Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Essentials'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('square-h1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every screen opens on a phone', (tester) async {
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
    final router = GoRouter.of(tester.element(find.byType(CatalogScreen)));
    for (final path in [
      '/review',
      '/games',
      '/create',
      '/community',
      '/leaderboard',
      '/account',
      '/privacy',
      '/course/french',
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
    }
    await tester.tap(find.text('All lines'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('learning a whole line unlocks practice and review points', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'mine':
          '[{"id":"my-1","title":"Tiny","white":true,'
          '"pgn":"1. e4 e5 2. Nf3 *"}]',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: const ChessProApp(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(CatalogScreen))).go('/course/my-1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('All lines'));
    await tester.pumpAndSettle();

    Future<void> move(String from, String to) async {
      await tester.tap(find.byKey(ValueKey('square-$from')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('square-$to')));
      await tester.pump(const Duration(seconds: 1));
    }

    await move('e2', 'e4');
    await move('g1', 'f3');
    expect(
      find.textContaining('Line complete with no mistakes.'),
      findsOneWidget,
    );
    expect(prefs.getString('stats'), contains('"xp":10'));
    await tester.tap(find.text('Time'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(find.textContaining('Time is up.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('training from a game uses the side played', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'handle': 'me',
      'games':
          '{"handle":"me","syncedAt":$now,"games":[{"url":"u",'
          '"ended":1,"white":true,"score":1,"opponent":"Them","rating":900,'
          '"opponentRating":950,"speed":"blitz","moves":"e4 d5 exd5 Qxd5"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: const ChessProApp(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(CatalogScreen))).go('/games');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('vs Them (950)'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('vs Them (950)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('vs Them (950)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Train the Scandinavian'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Train the Scandinavian'));
    await tester.pumpAndSettle();
    expect(prefs.getString('progress.scandinavian'), contains('"white":true'));
    expect(find.text('How much do you want to learn?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the games page scrolls and opens a game with the engine on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final games = [
      for (var i = 0; i < 12; i++)
        '{"url":"u$i","ended":$i,"white":true,"score":1,"opponent":"P$i",'
            '"rating":900,"opponentRating":950,"speed":"blitz",'
            '"moves":"e4 e5 Nf3"}',
    ].join(',');
    SharedPreferences.setMockInitialValues({
      'handle': 'me',
      'games': '{"handle":"me","syncedAt":$now,"games":[$games]}',
      'reviews2':
          '{"u0":[${List.filled(4, '[20,null,null,null,null]').join(',')}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          engineAvailableProvider.overrideWithValue(true),
        ],
        child: const ChessProApp(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(CatalogScreen))).go('/games');
    await tester.pumpAndSettle();
    final list = find.byType(ListView).last;
    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    );
    await tester.drag(list, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(200));
    expect(tester.takeException(), isNull);
    expect(find.text('Analyse 9 recent games'), findsOneWidget);

    // A reviewed game shows the graph, the stats and the move list, on wide
    // and narrow screens.
    for (final size in const [Size(1200, 800), Size(380, 700)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('vs P0 (950)'),
        200,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('vs P0 (950)'));
      await tester.pumpAndSettle();
      expect(find.byType(EvalBar), findsOneWidget);
      expect(find.byType(EvalGraph), findsOneWidget);
      expect(find.byType(ReviewStats), findsOneWidget);
      expect(find.byType(MoveList), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }
  });
}
