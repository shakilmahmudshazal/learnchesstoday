# Learn Chess Today

Chess opening trainer built with Flutter and Firebase.
Live at https://learnchesstoday.web.app

## Features
- One course per opening, each with a level: 11 have coach notes, and every
  named line in the open lichess-org/chess-openings data is covered.
- Learn, Practice, Drill, Time, Puzzles and Arena modes.
- Spaced repetition (FSRS) with a review queue, XP and daily streaks.
- Search by name or by moves.
- Filter by side and level; choose board colours.
- Import public Chess.com games by username: results by opening, and where a
  game left your learned lines or known theory.
- Game review of those games with Stockfish, run in the browser: evaluation
  bar, timeline, accuracy, move grades from brilliant to blunder and best-move
  arrows. The grading is this app's own, not Chess.com's.
- Create courses by pasting PGN or playing moves; publish them.
- Google and email sign-in, cross-device sync and an opt-in leaderboard.

## Android

[Download the APK](https://github.com/shakilmahmudshazal/learnchesstoday/releases/latest/download/learnchesstoday.apk).
It includes Google and email sign-in and Stockfish game review, and offers
newer releases from inside the app. It is signed with a debug key, so it is for
sideloading, not for an app store. Updates install only over a build signed with
the same key.

To release: raise `version` in `pubspec.yaml` and `appVersion` in
`lib/data/updates.dart`, then attach the APK, named `learnchesstoday.apk`, to a
GitHub release tagged `v<version>`.

Build it with `flutter build apk --release --obfuscate --split-debug-info=build/symbols`.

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
- Android and iOS apps are not registered in Firebase; there, the app keeps
  progress on the device only.

## Known limits
- Leaderboard scores are reported by the player's device and can be faked.
  Preventing that needs Cloud Functions (Blaze plan).
- Reported community courses are reviewed by hand in the `reports` collection.
- Security rules have not been tested with the Firebase emulator.
- Opening levels outside the annotated courses are rough estimates.
- No paid plans yet.

## Courses
Annotated courses are `assets/courses/<id>.pgn` plus an entry in
`assets/courses/index.json`. Variations become separate lines, and
`{[name: ...]}` in a comment names a branch. The notes are drafts and have not
been reviewed by a strong player.

## Licence
GNU General Public License version 3, see `LICENSE`. The bundled Stockfish
engine is described in `web/engine/SOURCE.md`.
