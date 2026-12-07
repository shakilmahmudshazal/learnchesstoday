import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/chesscom.dart';
import '../../engine/create.dart';
import '../../engine/engine.dart';
import '../../training/engine_review.dart';

/// Null where no engine is available.
final engineFactoryProvider = Provider<Engine? Function()>(
  (ref) => createEngine,
);

final engineAvailableProvider = Provider<bool>((ref) => engineSupported);

class ReviewState {
  const ReviewState({
    this.reviews = const {},
    this.running,
    this.done = 0,
    this.total = 0,
    this.queued = 0,
    this.error,
  });

  /// Finished reviews by game address.
  final Map<String, GameReview> reviews;

  /// The game being analysed now.
  final String? running;
  final int done, total;

  /// Games still waiting after this one.
  final int queued;
  final String? error;
}

final reviewProvider = NotifierProvider<ReviewController, ReviewState>(
  ReviewController.new,
);

/// Analyses games one at a time and remembers the results on this device.
class ReviewController extends Notifier<ReviewState> {
  static const _key = 'reviews2';
  static const _kept = 50;

  Engine? _engine;
  bool _cancel = false;

  @override
  ReviewState build() {
    // Also runs before a rebuild, which stops any analysis in progress.
    ref.onDispose(cancel);
    ref.watch(dataEpochProvider);
    final raw = ref.watch(prefsProvider).getString(_key);
    if (raw == null) return const ReviewState();
    try {
      return ReviewState(
        reviews: {
          for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
            e.key: GameReview([
              for (final s in e.value as List) Score.fromJson(s as List),
            ]),
        },
      );
    } on Object {
      return const ReviewState();
    }
  }

  void cancel() {
    _cancel = true;
    // Stops the current search at once.
    _engine?.dispose();
    _engine = null;
  }

  Future<void> _save(Map<String, GameReview> reviews) => ref
      .read(prefsProvider)
      .setString(
        _key,
        jsonEncode({
          for (final e in reviews.entries)
            e.key: [for (final s in e.value.scores) s.toJson()],
        }),
      );

  /// Analyses every game given that has no review yet.
  Future<void> analyse(List<ImportedGame> games) async {
    if (state.running != null) return;
    // Unmounted once the data has been cleared; nothing may be written then.
    final started = ref;
    final queue = [
      for (final g in games)
        if (!state.reviews.containsKey(g.url)) g,
    ];
    _cancel = false;
    var reviews = state.reviews;
    try {
      for (var i = 0; i < queue.length && !_cancel; i++) {
        final game = queue[i];
        final engine = _engine ??= ref.read(engineFactoryProvider)();
        if (engine == null) {
          throw const EngineFailure(
            'Engine analysis is not available on this device.',
          );
        }
        void progress(int done, int total) {
          if (!started.mounted) return;
          state = ReviewState(
            reviews: reviews,
            running: game.url,
            done: done,
            total: total,
            queued: queue.length - i - 1,
          );
        }

        progress(0, game.sans.length + 1);
        final review = await reviewGame(
          engine,
          game.sans,
          onProgress: progress,
          cancelled: () => _cancel || !started.mounted,
        );
        if (!started.mounted) return;
        final entries = [...reviews.entries, MapEntry(game.url, review)];
        reviews = Map.fromEntries(
          entries.skip(entries.length > _kept ? entries.length - _kept : 0),
        );
        await _save(reviews);
      }
      if (started.mounted) state = ReviewState(reviews: reviews);
    } on Object catch (e) {
      if (!started.mounted) return;
      _engine?.dispose();
      _engine = null;
      final message = _cancel
          ? null
          : e is EngineFailure
          ? e.message
          : 'Analysis failed. Try again.';
      if (!_cancel) debugPrint('Engine analysis failed: $e');
      state = ReviewState(reviews: reviews, error: message);
    }
  }
}
