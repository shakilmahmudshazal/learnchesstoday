# Learn Chess Today

Chess opening trainer built with Flutter. Code name in the package: `chesspro`.

## Run
    flutter pub get
    flutter run -d chrome

## Check
    flutter analyze
    flutter test
    dart run tool/validate_courses.dart

## Deploy (Firebase Hosting)
    flutter build web
    firebase deploy --only hosting

## Courses
Each course is `assets/courses/<id>.pgn` plus an entry in `assets/courses/index.json`.
Variations become separate lines. `{[name: ...]}` in a comment names a branch.
The explanations are drafts and have not been reviewed by a strong player.
