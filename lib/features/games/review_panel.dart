import 'package:flutter/material.dart';

import '../../data/chesscom.dart';
import '../../training/engine_review.dart';
import '../../training/move_grades.dart';
import 'quality_badge.dart';

/// Accuracy, the count of each kind of move, and accuracy by phase.
class ReviewStats extends StatelessWidget {
  const ReviewStats({
    super.key,
    required this.game,
    required this.review,
    required this.moves,
    required this.onSelect,
    required this.ply,
  });

  final ImportedGame game;
  final GameReview review;
  final List<MoveInfo> moves;
  final int ply;
  final ValueChanged<int> onSelect;

  /// Goes to the next move of this kind by this side, wrapping around.
  void _next(MoveQuality quality, bool white) {
    final found = [
      for (var i = white ? 0 : 1; i < moves.length; i += 2)
        if (moves[i].quality == quality) i + 1,
    ];
    if (found.isEmpty) return;
    onSelect(found.firstWhere((p) => p > ply, orElse: () => found.first));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final white = countQualities(moves, white: true);
    final black = countQualities(moves, white: false);
    final phases = phaseStarts(moves);
    final names = [
      game.white ? 'You' : game.opponent,
      game.white ? game.opponent : 'You',
    ];
    final ratings = [
      game.white ? game.rating : game.opponentRating,
      game.white ? game.opponentRating : game.rating,
    ];

    Widget row(Widget label, Widget left, Widget right) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(flex: 4, child: label),
          Expanded(flex: 3, child: Center(child: left)),
          Expanded(flex: 3, child: Center(child: right)),
        ],
      ),
    );

    Widget accuracy(bool side) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: side ? const Color(0xFFF2F0EC) : const Color(0xFF3A3735),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        review.accuracy(white: side).toStringAsFixed(1),
        style: text.titleMedium?.copyWith(
          color: side ? Colors.black : Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    String phase(bool side, int from, int to) {
      // No moves of this side fall in the phase.
      if (![for (var i = from; i < to; i++) i].any((i) => i.isEven == side)) {
        return '–';
      }
      return review
          .accuracy(white: side, from: from, to: to)
          .toStringAsFixed(0);
    }

    Widget count(MoveQuality q, bool side) {
      final value = (side ? white : black)[q]!;
      return InkWell(
        onTap: value == 0 ? null : () => _next(q, side),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Text(
            '$value',
            style: TextStyle(
              color: value == 0 ? Theme.of(context).disabledColor : q.color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    Widget name(int i) => Text(
      '${names[i]}\n${ratings[i]}',
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: text.labelMedium,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(const Text('Players'), name(0), name(1)),
        row(const Text('Accuracy'), accuracy(true), accuracy(false)),
        const Divider(),
        for (final q in MoveQuality.values)
          row(
            Row(
              children: [
                QualityBadge(q),
                const SizedBox(width: 8),
                Flexible(child: Text(q.label)),
              ],
            ),
            count(q, true),
            count(q, false),
          ),
        const Divider(),
        for (final (label, from, to) in [
          ('Opening', 0, phases.middlegame),
          ('Middlegame', phases.middlegame, phases.endgame),
          ('Endgame', phases.endgame, moves.length),
        ])
          row(
            Text(label),
            Text(phase(true, from, to)),
            Text(phase(false, from, to)),
          ),
        const SizedBox(height: 4),
        Text(
          "Estimated by this app; Chess.com's figures will differ.",
          style: text.labelSmall,
        ),
      ],
    );
  }
}

/// The moves in two columns, each with its grade once analysed.
class MoveList extends StatelessWidget {
  const MoveList({
    super.key,
    required this.sans,
    required this.moves,
    required this.ply,
    required this.onSelect,
  });

  final List<String> sans;

  /// Empty until the game has been analysed.
  final List<MoveInfo> moves;
  final int ply;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget cell(int i) => Expanded(
      child: i >= sans.length
          ? const SizedBox.shrink()
          : InkWell(
              onTap: () => onSelect(i + 1),
              child: Container(
                color: ply == i + 1 ? scheme.secondaryContainer : null,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: i < moves.length
                          ? QualityBadge(moves[i].quality, size: 16)
                          : null,
                    ),
                    Text(sans[i]),
                  ],
                ),
              ),
            ),
    );

    return Column(
      children: [
        for (var i = 0; i < sans.length; i += 2)
          Row(
            children: [
              SizedBox(width: 36, child: Text('${i ~/ 2 + 1}.')),
              cell(i),
              cell(i + 1),
            ],
          ),
      ],
    );
  }
}
