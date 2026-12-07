# Learn Chess Today

Chess opening trainer built with Flutter and Firebase.
Live at https://learnchesstoday.web.app

## Features
- Annotated courses, plus a library of every named line in the open
  lichess-org/chess-openings data.
- Learn, Practice, Drill, Time, Puzzles and Arena modes.
- Spaced repetition (FSRS) with a review queue, XP and daily streaks.
- Search by name or by moves.
- Create courses by pasting PGN or playing moves; publish them.
- Google sign-in, cross-device sync and an opt-in leaderboard.

## Run and check
    flutter pub get
    flutter run -d chrome
    flutter analyze
    flutter test
    dart run tool/validate_courses.dart

## Deploy
    flutter build web
    firebase deploy --only hosting,firestore:rules

## Setup still needed
- Enable Google sign-in: Firebase console, Authentication, Sign-in method.
- Android and iOS apps are not registered in Firebase; there, the app keeps
  progress on the device only.

## Known limits
- Leaderboard scores are reported by the player's device and can be faked.
  Preventing that needs Cloud Functions (Blaze plan).
- Reported community courses are reviewed by hand in the `reports` collection.
- Security rules have not been tested with the Firebase emulator.
- Courses you create are stored on one device unless published.
- No paid plans yet.

## Courses
Annotated courses are `assets/courses/<id>.pgn` plus an entry in
`assets/courses/index.json`. Variations become separate lines, and
`{[name: ...]}` in a comment names a branch. The notes are drafts and have not
been reviewed by a strong player.
