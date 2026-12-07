import 'package:fsrs/fsrs.dart';

/// Lines are reviewed on a scale of days, so the minute-long flashcard
/// learning steps are switched off.
final _scheduler = Scheduler(
  learningSteps: const [],
  relearningSteps: const [],
  enableFuzzing: false,
);

Rating ratingFor({
  required bool success,
  required int mistakes,
  int hints = 0,
}) {
  if (!success || mistakes > 2) return Rating.again;
  if (mistakes > 0 || hints > 0) return Rating.hard;
  return Rating.good;
}

Map<String, dynamic> review(
  Map<String, dynamic>? card,
  Rating rating,
  DateTime now,
) {
  final current = card == null
      ? Card(cardId: 0, due: now.toUtc())
      : Card.fromMap(card);
  return _scheduler
      .reviewCard(current, rating, reviewDateTime: now.toUtc())
      .card
      .toMap();
}
