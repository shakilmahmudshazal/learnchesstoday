import 'package:chesspro/chess/position.dart';
import 'package:chesspro/features/trainer/board.dart';
import 'package:chesspro/features/trainer/pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a moved piece travels to its new square', (tester) async {
    final position = Position();
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 400,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ChessBoard(position: position);
              },
            ),
          ),
        ),
      ),
    );

    // The only white pawn in the e-file.
    double pawnY() {
      final board = tester.getTopLeft(find.byType(ChessBoard));
      final file = board.dx + 4.5 * 50;
      final pawns = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is PiecePainter &&
            (w.painter! as PiecePainter).type == 'p' &&
            (w.painter! as PiecePainter).white,
      );
      final found = [
        for (var i = 0; i < pawns.evaluate().length; i++)
          if ((tester.getCenter(pawns.at(i)).dx - file).abs() < 1)
            tester.getCenter(pawns.at(i)).dy - board.dy,
      ];
      return found.single;
    }

    expect(pawnY(), closeTo(325, 1)); // e2
    rebuild(() => position.play('e4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    expect(pawnY(), inExclusiveRange(230, 320), reason: 'part way');
    await tester.pumpAndSettle();
    expect(pawnY(), closeTo(225, 1)); // e4
  });
}
