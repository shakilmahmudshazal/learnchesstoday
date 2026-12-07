import 'position.dart';

/// A piece travelling from one square to another.
class Slide {
  const Slide(this.from, this.to, this.piece, [this.captured]);
  final String from, to;
  final BoardPiece piece;

  /// What stands on [to] until the piece arrives.
  final BoardPiece? captured;
}

/// The movements that turn [before] into [after]. Empty when the change is not
/// a move or two, such as a jump far through a game.
List<Slide> slidesBetween(
  Map<String, BoardPiece> before,
  Map<String, BoardPiece> after,
) {
  final left = [
    for (final e in before.entries)
      if (after[e.key] != e.value) e.key,
  ];
  final arrived = [
    for (final e in after.entries)
      if (before[e.key] != e.value) e.key,
  ];
  if (arrived.isEmpty || arrived.length > 2 || left.length > 3) return const [];

  int distance(String a, String b) {
    final files = (a.codeUnitAt(0) - b.codeUnitAt(0)).abs();
    final ranks = (a.codeUnitAt(1) - b.codeUnitAt(1)).abs();
    return files * files + ranks * ranks;
  }

  final slides = <Slide>[];
  for (final to in arrived) {
    final piece = after[to]!;
    var sources = [
      for (final s in left)
        if (before[s] == piece) s,
    ];
    // A promotion, or one being taken back, changes the kind of piece.
    if (sources.isEmpty) {
      sources = [
        for (final s in left)
          if (before[s]!.white == piece.white &&
              (before[s]!.type == 'p' || piece.type == 'p'))
            s,
      ];
    }
    if (sources.isEmpty) continue;
    sources.sort((a, b) => distance(a, to) - distance(b, to));
    final from = sources.first;
    left.remove(from);
    final standing = before[to];
    slides.add(
      Slide(
        from,
        to,
        piece,
        standing != null && standing.white != piece.white ? standing : null,
      ),
    );
  }
  return slides;
}
