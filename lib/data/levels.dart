/// A rough difficulty guide for library openings. These are editorial
/// estimates; anything not listed is Intermediate.
String levelFor(String family) => _beginner.contains(family)
    ? 'Beginner'
    : _advanced.contains(family)
    ? 'Advanced'
    : 'Intermediate';

const _beginner = {
  "Bishop's Opening",
  'Center Game',
  'Colle System',
  'Danish Gambit',
  'Four Knights Game',
  "King's Knight Opening",
  "King's Pawn Game",
  'Italian Game',
  'London System',
  'Philidor Defense',
  'Ponziani Opening',
  "Queen's Pawn Game",
  'Scandinavian Defense',
  'Scotch Game',
  'Three Knights Opening',
  'Vienna Game',
};

const _advanced = {
  'Alekhine Defense',
  'Benko Gambit',
  'Benoni Defense',
  'Blumenfeld Countergambit',
  'Catalan Opening',
  'Dutch Defense',
  'Grünfeld Defense',
  "King's Indian Defense",
  'Latvian Gambit',
  'Modern Defense',
  'Neo-Grünfeld Defense',
  'Nimzo-Indian Defense',
  'Pirc Defense',
  'Semi-Slav Defense',
  'Sicilian Defense',
};
