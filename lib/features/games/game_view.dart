import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/position.dart';
import '../../training/engine_review.dart';
import '../../training/game_analysis.dart';
import '../../training/move_grades.dart';
import '../trainer/board.dart';
import '../trainer/layout.dart';
import 'eval_bar.dart';
import 'eval_graph.dart';
import 'games_providers.dart';
import 'quality_badge.dart';
import 'review_controller.dart';
import 'review_panel.dart';

const _qualityPhrases = {
  MoveQuality.brilliant: 'brilliant',
  MoveQuality.great: 'a great move',
  MoveQuality.best: 'the best move',
  MoveQuality.excellent: 'excellent',
  MoveQuality.good: 'a good move',
  MoveQuality.book: 'a book move',
  MoveQuality.inaccuracy: 'an inaccuracy',
  MoveQuality.mistake: 'a mistake',
  MoveQuality.miss: 'a missed chance',
  MoveQuality.blunder: 'a blunder',
};

/// Steps through one game, with opening theory and engine analysis.
class GameView extends ConsumerStatefulWidget {
  const GameView(this.report, {super.key});
  final GameReport report;

  @override
  ConsumerState<GameView> createState() => _GameViewState();
}

class _GameViewState extends ConsumerState<GameView> {
  late final List<String> _sans = widget.report.game.sans;

  // Opens just before the interesting moment.
  late int _ply =
      widget.report.deviation?.ply ??
      widget.report.bookPlies.clamp(0, _sans.length);

  void _go(int ply) => setState(() => _ply = ply.clamp(0, _sans.length));

  /// The position after [plies] moves and the squares of the last one.
  (Position, MoveSquares?, int) _replay(int plies) {
    final position = Position();
    MoveSquares? last;
    var shown = 0;
    for (final san in _sans.take(plies)) {
      final moved = position.play(san);
      if (moved == null) break;
      last = moved;
      shown++;
    }
    return (position, last, shown);
  }

  static String _number(int ply) => '${ply ~/ 2 + 1}${ply.isEven ? '.' : '…'}';

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final game = report.game;
    final (position, last, shown) = _replay(_ply);
    final state = ref.watch(reviewProvider);
    // A stored review of a different length belongs to other data.
    var review = state.reviews[game.url];
    if (review != null && review.plies != _sans.length) review = null;
    final running = state.running == game.url;
    final deviation = report.deviation;
    final atSlip = deviation != null && deviation.ply == shown;
    final text = Theme.of(context).textTheme;

    final theory = atSlip
        ? 'Your line plays ${deviation.expected} here. In the game you played '
              '${deviation.played}.'
        : shown == report.bookPlies && shown < _sans.length
        ? '${report.playerLeftBook ? 'Your' : "Your opponent's"} next '
              'move, ${_sans[shown]}, is outside the known lines.'
        : shown < report.bookPlies
        ? 'Still in known theory.'
        : shown == 0
        ? 'Start of the game.'
        : 'Out of theory.';

    // The arrow shows the best reply in this position.
    final best = review == null ? null : review.scores[shown].best;
    final arrow = best != null
        ? (from: best.substring(0, 2), to: best.substring(2, 4))
        : atSlip
        ? position.squaresFor(deviation.expected)
        : null;

    final moves = review == null
        ? const <MoveInfo>[]
        : gradeMoves(review, _sans, bookPlies: report.bookPlies);
    final info = shown > 0 && shown <= moves.length ? moves[shown - 1] : null;

    Widget player(bool mine) => Row(
      children: [
        Expanded(
          child: Text(
            mine
                ? 'You (${game.rating})'
                : '${game.opponent} (${game.opponentRating})',
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
        ),
        if (review != null)
          Text(
            'Accuracy ${review.accuracy(white: mine == game.white).toStringAsFixed(1)}',
            style: text.labelMedium,
          ),
      ],
    );

    final coach = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info != null) ...[
              QualityBadge(info.quality, size: 28),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (info != null) ...[
                    Text(
                      '${_number(shown - 1)} ${_sans[shown - 1]} is '
                      '${_qualityPhrases[info.quality]}.',
                      style: text.titleSmall,
                    ),
                    if (info.bestSan != null &&
                        info.quality.index >= MoveQuality.good.index &&
                        info.quality != MoveQuality.book)
                      Text('Best was ${info.bestSan}.'),
                  ],
                  Text(theory, style: text.bodyMedium),
                  if (best != null)
                    Text(
                      'The arrow is the best move now.',
                      style: text.labelSmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final controls = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Start',
          onPressed: () => _go(0),
          icon: const Icon(Icons.first_page),
        ),
        IconButton(
          tooltip: 'Back',
          onPressed: () => _go(_ply - 1),
          icon: const Icon(Icons.chevron_left),
        ),
        Text(shown == 0 ? '—' : '${_number(shown - 1)} ${_sans[shown - 1]}'),
        IconButton(
          tooltip: 'Forward',
          onPressed: () => _go(_ply + 1),
          icon: const Icon(Icons.chevron_right),
        ),
        IconButton(
          tooltip: 'End',
          onPressed: () => _go(_sans.length),
          icon: const Icon(Icons.last_page),
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _go(_ply - 1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _go(_ply + 1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _go(0),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _go(_sans.length),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(title: Text('vs ${game.opponent}')),
          body: BoardLayout(
            side: EvalBar(review?.scores[shown], whiteAtBottom: game.white),
            above: player(false),
            below: player(true),
            board: ChessBoard(
              position: position,
              lastMove: last,
              whiteAtBottom: game.white,
              arrow: arrow,
              badge: info == null
                  ? null
                  : (square: info.to, child: QualityBadge(info.quality)),
            ),
            panel: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(report.opening, style: text.titleMedium),
                coach,
                if (review != null)
                  EvalGraph(
                    review: review,
                    moves: moves,
                    ply: shown,
                    onSelect: _go,
                  ),
                controls,
                if (review == null && running) ...[
                  LinearProgressIndicator(
                    value: state.total == 0 ? null : state.done / state.total,
                  ),
                  Text('Analysing position ${state.done} of ${state.total}'),
                  TextButton(
                    onPressed: ref.read(reviewProvider.notifier).cancel,
                    child: const Text('Stop'),
                  ),
                ] else if (review == null && ref.watch(engineAvailableProvider))
                  FilledButton.icon(
                    onPressed: state.running != null
                        ? null
                        : () =>
                              ref.read(reviewProvider.notifier).analyse([game]),
                    icon: const Icon(Icons.memory),
                    label: Text(
                      state.running != null
                          ? 'Another game is being analysed'
                          : 'Game review with Stockfish',
                    ),
                  ),
                if (state.error != null)
                  Text(
                    state.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (review != null) ...[
                  const SizedBox(height: 8),
                  ReviewStats(
                    game: game,
                    review: review,
                    moves: moves,
                    ply: shown,
                    onSelect: _go,
                  ),
                ],
                const SizedBox(height: 12),
                MoveList(sans: _sans, moves: moves, ply: shown, onSelect: _go),
                const SizedBox(height: 12),
                if (report.course != null)
                  OutlinedButton(
                    onPressed: () {
                      final router = GoRouter.of(context);
                      trainFromSide(ref, report.course!.id, white: game.white);
                      Navigator.of(context).pop();
                      router.go('/course/${report.course!.id}');
                    },
                    child: Text('Train the ${report.course!.title}'),
                  ),
                const SizedBox(height: 8),
                SelectableText(game.url, style: text.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
