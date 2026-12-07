/// Moves as written on a scoresheet: `1. e4 e5 2. Nf3`.
String scoresheet(Iterable<String> sans) {
  final out = <String>[];
  for (final (i, san) in sans.indexed) {
    if (i.isEven) out.add('${i ~/ 2 + 1}.');
    out.add(san);
  }
  return out.join(' ');
}
