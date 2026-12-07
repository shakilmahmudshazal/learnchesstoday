import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/position.dart';
import '../../training/engine_review.dart';
import '../../training/game_analysis.dart';
import '../trainer/board.dart';
import '../trainer/layout.dart';
import 'eval_bar.dart';
import 'games_providers.dart';
import 'review_controller.dart';

const _qualityNames = {
  MoveQuality.best: 'the engine\'s first choice',
  MoveQuality.good: 'a good move',
  MoveQuality.inaccuracy: 'an inaccuracy',
  MoveQuality.mistake: 'a mistake',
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

  /// What the engine thought of the move that led to this position.
  String _verdict(GameReview review, int ply, MoveSquares played) {
    final (before, _, _) = _replay(ply);
    final san = _sans[ply];
    final promotion = RegExp(r'=([QRBN])').firstMatch(san)?[1]?.toLowerCase();
    final uci = '${played.from}${played.to}${promotion ?? ''}';
    final quality = review.quality(ply, uci);
    final best = review.scores[ply].best;
    var text = '${_number(ply)} $san is ${_qualityNames[quality]}.';
    if (best != null && quality.index >= MoveQuality.inaccuracy.index) {
      final bestSan = before.sanFor(
        best.substring(0, 2),
        best.substring(2, 4),
        promotion: best.length > 4 ? best[4] : 'q',
      );
      if (bestSan != null) text = '$text Better was $bestSan.';
    }
    return text;
  }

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

    return Scaffold(
      appBar: AppBar(title: Text('vs ${game.opponent}')),
      body: BoardLayout(
        board: ChessBoard(
          position: position,
          lastMove: last,
          whiteAtBottom: game.white,
          arrow: arrow,
        ),
        panel: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(report.opening, style: text.titleMedium),
            if (review != null) ...[
              const SizedBox(height: 8),
              EvalBar(review.scores[shown]),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  [
                    if (review != null && shown > 0 && last != null)
                      _verdict(review, shown - 1, last),
                    theory,
                    if (best != null) 'The arrow is the engine\'s choice.',
                  ].join('\n'),
                  style: text.bodyLarge,
                ),
              ),
            ),
            Row(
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
                Text(
                  shown == 0
                      ? '—'
                      : '${_number(shown - 1)} ${_sans[shown - 1]}',
                ),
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
            ),
            if (review != null)
              ..._summary(review, text)
            else if (running) ...[
              LinearProgressIndicator(
                value: state.total == 0 ? null : state.done / state.total,
              ),
              Text('Analysing position ${state.done} of ${state.total}'),
              TextButton(
                onPressed: ref.read(reviewProvider.notifier).cancel,
                child: const Text('Stop'),
              ),
            ] else if (ref.watch(engineAvailableProvider))
              FilledButton.icon(
                onPressed: state.running != null
                    ? null
                    : () => ref.read(reviewProvider.notifier).analyse([game]),
                icon: const Icon(Icons.memory),
                label: Text(
                  state.running != null
                      ? 'Another game is being analysed'
                      : 'Analyse with Stockfish',
                ),
              ),
            if (state.error != null)
              Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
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
    );
  }

  List<Widget> _summary(GameReview review, TextTheme text) {
    final white = widget.report.game.white;
    final slips = review.slips(white: white, threshold: 10);
    return [
      Text(
        'Estimated accuracy: you '
        '${review.accuracy(white: white).toStringAsFixed(0)}, opponent '
        '${review.accuracy(white: !white).toStringAsFixed(0)}',
        style: text.titleSmall,
      ),
      const SizedBox(height: 8),
      if (slips.isEmpty)
        const Text('No inaccuracies or worse in your moves.')
      else
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final ply in slips)
              ActionChip(
                label: Text(
                  '${_number(ply)} ${_sans[ply]}'
                  '${review.loss(ply) >= 30
                      ? ' ??'
                      : review.loss(ply) >= 20
                      ? ' ?'
                      : ' ?!'}',
                ),
                onPressed: () => _go(ply + 1),
              ),
          ],
        ),
      const SizedBox(height: 8),
    ];
  }
}
