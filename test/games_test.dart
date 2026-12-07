import 'dart:convert';

import 'package:chesspro/chess/course.dart';
import 'package:chesspro/chess/pgn.dart';
import 'package:chesspro/core/providers.dart';
import 'package:chesspro/data/chesscom.dart';
import 'package:chesspro/data/progress.dart';
import 'package:chesspro/features/games/games_providers.dart';
import 'package:chesspro/training/game_analysis.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> raw(
  String url,
  String moves, {
  String rules = 'chess',
  String white = 'Me',
  int end = 1,
}) => {
  'url': url,
  'rules': rules,
  'end_time': end,
  'time_class': 'blitz',
  'pgn': '[Event "Live"]\n\n$moves 1-0',
  'white': {'username': white, 'result': 'win', 'rating': 900},
  'black': {'username': 'Them', 'result': 'resigned', 'rating': 950},
  'accuracies': {'white': 81.5, 'black': 60},
};

const italian = '1. e4 {[%clk 0:02:59]} 1... e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 h5';

Course course(String id, String title, String pgn) => Course(
  id: id,
  title: title,
  playsWhite: true,
  level: 'Beginner',
  summary: '',
  intro: '',
  essentialCount: 1,
  lines: parseLines(pgn),
);

CourseProgress learned(List<CourseLine> lines) {
  var p = const CourseProgress();
  for (final l in lines) {
    p = p.completed(
      l.id,
      learning: true,
      success: true,
      mistakes: 0,
      now: DateTime.utc(2026),
    );
  }
  return p;
}

void main() {
  group('reading games', () {
    test('strips clocks, numbers and check marks', () {
      expect(
        movesFromPgn('[A "b"]\n\n1. e4 {[%clk 1]} 1... f6 2. Qh5+ 1-0'),
        'e4 f6 Qh5',
      );
    });

    test('takes the player\'s side and result', () {
      final g = gameFromJson(raw('u', italian, white: 'ME'), 'me')!;
      expect((g.white, g.score, g.accuracy), (true, 1.0, 81.5));
      final other = gameFromJson(raw('u', italian), 'them')!;
      expect((other.white, other.score), (false, 0.0));
    });

    test('skips variants, set-up positions and strangers', () {
      expect(gameFromJson(raw('u', italian, rules: 'chess960'), 'me'), isNull);
      expect(gameFromJson(raw('u', '[SetUp "1"]\n1. e4'), 'me'), isNull);
      expect(gameFromJson(raw('u', italian), 'nobody'), isNull);
    });
  });

  group('client', () {
    test('reads months newest first and ignores foreign links', () async {
      final asked = <String>[];
      final client = ChessComClient(
        MockClient((request) async {
          asked.add('${request.url}');
          if (request.url.path.endsWith('archives')) {
            return http.Response(
              jsonEncode({
                'archives': [
                  'https://api.chess.com/pub/player/me/games/2026/01',
                  'https://evil.example/2026/02',
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'games': [raw('old', italian), raw('new', italian)],
            }),
            200,
          );
        }),
      );
      final games = await client.recentGames('Me');
      expect(games.map((g) => g.url), ['new', 'old']);
      expect(asked.where((u) => u.contains('evil')), isEmpty);
    });

    test('explains a missing player and refuses odd names', () async {
      var calls = 0;
      final client = ChessComClient(
        MockClient((_) async {
          calls++;
          return http.Response('', 404);
        }),
      );
      await expectLater(
        client.recentGames('ghost'),
        throwsA(isA<ImportFailure>()),
      );
      await expectLater(
        client.recentGames('../x'),
        throwsA(isA<ImportFailure>()),
      );
      expect(calls, 1);
    });
  });

  group('analysis', () {
    final catalog = [
      course('it', 'Italian Game', '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 *'),
    ];
    GameAnalyzer analyzer(Map<String, CourseProgress> progress) => GameAnalyzer(
      catalog: catalog,
      names: const {'e4 e5 Nf3 Nc6 Bc4': 'Italian Game'},
      progress: progress,
    );
    final game = gameFromJson(raw('u', italian), 'me')!;

    test('names the opening and finds where theory ended', () {
      final r = analyzer({}).analyze(game);
      expect((r.opening, r.course?.id, r.bookPlies), ('Italian Game', 'it', 6));
      expect(r.playerLeftBook, isTrue);
      expect(r.deviation, isNull);
    });

    test('reports leaving a learned line', () {
      final r = analyzer({'it': learned(catalog.single.lines)}).analyze(game);
      expect(
        (r.deviation!.ply, r.deviation!.played, r.deviation!.expected),
        (6, 'd3', 'c3'),
      );
    });

    test('is quiet when another learned line covers the move', () {
      final both = course(
        'it',
        'Italian Game',
        '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 (4. d3) *',
      );
      final r = GameAnalyzer(
        catalog: [both],
        names: const {},
        progress: {'it': learned(both.lines)},
      ).analyze(game);
      expect(r.deviation, isNull);
    });

    test('totals results by opening', () {
      final a = analyzer({});
      final records = GameAnalyzer.records([a.analyze(game), a.analyze(game)]);
      expect((records.single.games, records.single.score), (2, 1.0));
    });
  });

  test(
    'syncing keeps old games, adds new ones and survives a restart',
    () async {
      SharedPreferences.setMockInitialValues({'handle': 'me'});
      final prefs = await SharedPreferences.getInstance();
      var games = [raw('a', italian, end: 1)];
      ProviderContainer make() => ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          httpClientProvider.overrideWithValue(
            MockClient(
              (request) async => http.Response(
                jsonEncode(
                  request.url.path.endsWith('archives')
                      ? {
                          'archives': [
                            'https://api.chess.com/pub/player/me/games/2026/01',
                          ],
                        }
                      : {'games': games},
                ),
                200,
              ),
            ),
          ),
        ],
      );
      final first = make();
      addTearDown(first.dispose);
      first.listen(importedProvider, (_, _) {});
      expect(await first.read(importedProvider.notifier).sync(), 1);
      games = [raw('b', italian, end: 2)];
      expect(await first.read(importedProvider.notifier).sync(), 1);

      final second = make();
      addTearDown(second.dispose);
      expect(second.read(importedProvider).games.map((g) => g.url), ['b', 'a']);
    },
  );
}
