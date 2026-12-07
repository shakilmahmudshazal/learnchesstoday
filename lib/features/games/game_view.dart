import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/position.dart';
import '../../training/game_analysis.dart';
import '../trainer/board.dart';
import '../trainer/layout.dart';
import 'games_providers.dart';

/// Steps through one game, marking where theory and your lines ended.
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

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final position = Position();
    MoveSquares? last;
    var shown = 0;
    for (final san in _sans.take(_ply)) {
      final moved = position.play(san);
      if (moved == null) break;
      last = moved;
      shown++;
    }
    final deviation = report.deviation;
    final atSlip = deviation != null && deviation.ply == shown;
    final text = Theme.of(context).textTheme;

    final note = atSlip
        ? 'Your line plays ${deviation.expected} here (arrow). In the game '
              'you played ${deviation.played}.'
        : shown == report.bookPlies && shown < _sans.length
        ? '${report.playerLeftBook ? 'Your' : "Your opponent's"} next '
              'move, ${_sans[shown]}, is outside the known lines.'
        : shown < report.bookPlies
        ? 'Still in known theory.'
        : shown == 0
        ? 'Start of the game.'
        : 'Out of theory.';

    return Scaffold(
      appBar: AppBar(title: Text('vs ${report.game.opponent}')),
      body: BoardLayout(
        board: ChessBoard(
          position: position,
          lastMove: last,
          whiteAtBottom: report.game.white,
          arrow: atSlip ? position.squaresFor(deviation.expected) : null,
        ),
        panel: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(report.opening, style: text.titleMedium),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(note, style: text.bodyLarge),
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
                      : '${(shown + 1) ~/ 2}${shown.isOdd ? '.' : '…'} '
                            '${_sans[shown - 1]}',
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
            if (report.course != null)
              FilledButton(
                onPressed: () {
                  final router = GoRouter.of(context);
                  trainFromSide(
                    ref,
                    report.course!.id,
                    white: report.game.white,
                  );
                  Navigator.of(context).pop();
                  router.go('/course/${report.course!.id}');
                },
                child: Text('Train the ${report.course!.title}'),
              ),
            const SizedBox(height: 8),
            SelectableText(report.game.url, style: text.labelSmall),
          ],
        ),
      ),
    );
  }
}
