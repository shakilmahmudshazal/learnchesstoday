import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/providers.dart';
import '../../data/chesscom.dart';
import '../../training/game_analysis.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

class Imported {
  const Imported({this.games = const [], this.syncedAt = 0});
  final List<ImportedGame> games;

  /// Milliseconds since the epoch; zero if never.
  final int syncedAt;
}

final importedProvider = NotifierProvider<ImportedNotifier, Imported>(
  ImportedNotifier.new,
);

/// The imported games, cached on this device and refreshed on request.
class ImportedNotifier extends Notifier<Imported> {
  @override
  Imported build() {
    final handle = ref.watch(handleProvider);
    final raw = ref.watch(prefsProvider).getString('games');
    if (handle == null || raw == null) return const Imported();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['handle'] != handle.toLowerCase()) return const Imported();
      return Imported(
        syncedAt: (j['syncedAt'] as num).toInt(),
        games: [
          for (final g in j['games'] as List)
            ImportedGame.fromJson(g as Map<String, dynamic>),
        ],
      );
    } on Object {
      return const Imported();
    }
  }

  /// Fetches recent games and adds them to those already stored.
  Future<int> sync() async {
    final handle = ref.read(handleProvider);
    if (handle == null) return 0;
    final fresh = await ChessComClient(ref.read(httpClientProvider))
        .recentGames(handle);
    // The username may have changed while waiting.
    if (ref.read(handleProvider) != handle) return 0;
    final known = {for (final g in state.games) g.url};
    final added = fresh.where((g) => !known.contains(g.url)).length;
    final byUrl = {
      for (final g in state.games) g.url: g,
      for (final g in fresh) g.url: g,
    };
    final games = (byUrl.values.toList()..sort((a, b) => b.ended - a.ended))
        .take(maxGames)
        .toList();
    state = Imported(
      games: games,
      syncedAt: ref.read(clockProvider)().millisecondsSinceEpoch,
    );
    await ref
        .read(prefsProvider)
        .setString(
          'games',
          jsonEncode({
            'handle': handle.toLowerCase(),
            'syncedAt': state.syncedAt,
            'games': [for (final g in games) g.toJson()],
          }),
        );
    return added;
  }
}

/// Null until the catalog has loaded.
final reportsProvider = Provider<List<GameReport>?>((ref) {
  final catalog = ref.watch(catalogProvider).value;
  final library = ref.watch(libraryProvider).value;
  if (catalog == null || library == null) return null;
  final analyzer = GameAnalyzer(
    catalog: catalog,
    names: library.names,
    progress: ref.watch(userDataProvider).courses,
  );
  return [
    for (final g in ref.watch(importedProvider).games) analyzer.analyze(g),
  ];
});

/// Sets a course not yet started to the side the player had in their games.
void trainFromSide(WidgetRef ref, String courseId, {required bool white}) {
  final progress = ref.read(userDataProvider).course(courseId);
  if (progress.lines.isEmpty) {
    ref
        .read(userDataProvider.notifier)
        .save(courseId, progress.copyWith(white: white));
  }
}
