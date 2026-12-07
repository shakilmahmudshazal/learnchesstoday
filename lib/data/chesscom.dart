import 'dart:convert';

import 'package:http/http.dart' as http;

/// One standard game, seen from the imported player's side.
class ImportedGame {
  const ImportedGame({
    required this.url,
    required this.ended,
    required this.white,
    required this.score,
    required this.opponent,
    required this.rating,
    required this.opponentRating,
    required this.speed,
    required this.moves,
    this.accuracy,
  });

  final String url, opponent, speed;

  /// Seconds since the epoch.
  final int ended;
  final bool white;

  /// 1 for a win, 0.5 for a draw, 0 for a loss.
  final double score;
  final int rating, opponentRating;

  /// Space-separated SAN, without check marks.
  final String moves;

  /// Chess.com's accuracy, present only for games reviewed there.
  final double? accuracy;

  List<String> get sans => moves.split(' ');

  Map<String, Object?> toJson() => {
    'url': url,
    'ended': ended,
    'white': white,
    'score': score,
    'opponent': opponent,
    'rating': rating,
    'opponentRating': opponentRating,
    'speed': speed,
    'moves': moves,
    'accuracy': accuracy,
  };

  factory ImportedGame.fromJson(Map<String, dynamic> j) => ImportedGame(
    url: j['url'] as String,
    ended: (j['ended'] as num).toInt(),
    white: j['white'] as bool,
    score: (j['score'] as num).toDouble(),
    opponent: j['opponent'] as String,
    rating: (j['rating'] as num).toInt(),
    opponentRating: (j['opponentRating'] as num).toInt(),
    speed: j['speed'] as String,
    moves: j['moves'] as String,
    accuracy: (j['accuracy'] as num?)?.toDouble(),
  );
}

const maxGamePlies = 200;
const maxGames = 200;

/// The moves of a PGN game without numbers, clocks, comments or check marks.
String movesFromPgn(String pgn) {
  final body = pgn
      .split('\n')
      .where((l) => !l.startsWith('['))
      .join(' ')
      .replaceAll(RegExp(r'\{[^}]*\}'), ' ');
  const results = {'1-0', '0-1', '1/2-1/2', '*'};
  return body
      .split(RegExp(r'\s+'))
      .map(
        (t) => t
            .replaceFirst(RegExp(r'^\d+\.+'), '')
            .replaceAll(RegExp(r'[+#!?]+$'), ''),
      )
      .where((t) => t.isNotEmpty && !t.startsWith(r'$') && !results.contains(t))
      .take(maxGamePlies)
      .join(' ');
}

const _draws = {
  'agreed',
  'repetition',
  'stalemate',
  'insufficient',
  '50move',
  'timevsinsufficient',
};

/// Null for variants, unfinished data and games without [username].
ImportedGame? gameFromJson(Map<String, dynamic> j, String username) {
  if (j['rules'] != 'chess') return null;
  final pgn = j['pgn'];
  // A game from a set-up position has no opening to analyse.
  if (pgn is! String || pgn.contains('[SetUp "1"]')) return null;
  final white = j['white'], black = j['black'];
  if (white is! Map || black is! Map) return null;
  final name = username.toLowerCase();
  final isWhite = '${white['username']}'.toLowerCase() == name;
  if (!isWhite && '${black['username']}'.toLowerCase() != name) return null;
  final me = isWhite ? white : black;
  final them = isWhite ? black : white;
  final moves = movesFromPgn(pgn);
  if (moves.isEmpty) return null;
  final result = me['result'];
  final accuracies = j['accuracies'];
  return ImportedGame(
    url: '${j['url']}',
    ended: (j['end_time'] as num?)?.toInt() ?? 0,
    white: isWhite,
    score: result == 'win'
        ? 1
        : _draws.contains(result)
        ? 0.5
        : 0,
    opponent: '${them['username']}',
    rating: (me['rating'] as num?)?.toInt() ?? 0,
    opponentRating: (them['rating'] as num?)?.toInt() ?? 0,
    speed: '${j['time_class']}',
    moves: moves,
    accuracy: accuracies is Map
        ? (accuracies[isWhite ? 'white' : 'black'] as num?)?.toDouble()
        : null,
  );
}

class ImportFailure implements Exception {
  const ImportFailure(this.message);
  final String message;
}

final _handle = RegExp(r'^[A-Za-z0-9_-]{2,30}$');

bool isValidHandle(String handle) => _handle.hasMatch(handle);

/// Reads Chess.com's public API. No password or account access is involved.
class ChessComClient {
  ChessComClient(this._http);
  final http.Client _http;

  /// How many monthly archives to look back through.
  static const _months = 6;

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final http.Response response;
    try {
      response = await _http.get(uri).timeout(const Duration(seconds: 30));
    } on Object {
      throw const ImportFailure('Could not reach Chess.com. Try again.');
    }
    switch (response.statusCode) {
      case 200:
        break;
      case 404:
        throw const ImportFailure('Chess.com has no player with that name.');
      case 429:
        throw const ImportFailure(
          'Chess.com is limiting requests. Try again in a minute.',
        );
      default:
        throw ImportFailure(
          'Chess.com answered with an error (${response.statusCode}).',
        );
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on Object {
      throw const ImportFailure('Chess.com sent an unreadable answer.');
    }
  }

  /// The newest games, newest first, up to [maxGames]. Months are requested
  /// one at a time, as Chess.com asks.
  Future<List<ImportedGame>> recentGames(String username) async {
    if (!isValidHandle(username)) {
      throw const ImportFailure('That is not a valid username.');
    }
    final index = await _get(
      Uri.https(
        'api.chess.com',
        '/pub/player/${username.toLowerCase()}/games/archives',
      ),
    );
    final months = (index['archives'] as List? ?? [])
        .whereType<String>()
        .toList()
        .reversed
        .take(_months);
    final games = <ImportedGame>[];
    for (final month in months) {
      final uri = Uri.parse(month);
      // Only follow links back to the same API.
      if (uri.scheme != 'https' || uri.host != 'api.chess.com') continue;
      final data = await _get(uri);
      for (final raw in (data['games'] as List? ?? []).reversed) {
        if (raw is! Map<String, dynamic>) continue;
        final game = gameFromJson(raw, username);
        if (game != null) games.add(game);
        if (games.length >= maxGames) return games;
      }
    }
    return games;
  }
}
