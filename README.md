# Kids English Adventure

An offline Flutter app that teaches English to children aged 3 to 11 through
short, age-adapted lessons with **Pip**, a friendly mascot who speaks and listens.

## What's inside

- **5 age tracks** (Little Listeners → Confident Communicators), about 150 lessons
  with vocabulary, phonics, grammar, sentence patterns, conversations and stories.
- **Interactive sessions and games:** animal/home/classroom hunts, word match,
  sentence builder, listen-and-do, drag-and-drop scenes, values challenges.
- **Speaking practice:** text-to-speech for Pip's voice (`flutter_tts`) and
  speech recognition for the child's answers (`speech_to_text`), always with a
  touch fallback.
- **Adaptive learning ("Adventure Brain"):** tracks mastery and recommends the next lesson.
- **Rewards, child profiles, and a parent area** behind a parent gate, with learning reports.
- Values and Islamic manners content woven into lessons.

Everything runs on-device. Login, sync and the AI tutor are local/mock
implementations; there is no backend server yet.

## Tech stack

- Flutter **3.47.0** (Dart 3.13). Newer Flutter versions (3.50+) currently break
  some widget tests and show deprecation warnings for `package:flutter/material.dart`.
- State: `flutter_riverpod` · Routing: `go_router` · Storage: `shared_preferences`
- Fonts (bundled in `google_fonts/`): Fredoka and Nunito

## Project layout

```
lib/
  core/        theme, routing, services (audio, speech, storage), experience engine
  features/    one folder per feature (curriculum, games, vocabulary, phonics,
               stories, rewards, parent, child_profile, ai_tutor, ...)
test/
  unit/ widget/ integration/ core_validation/   automated tests
  golden/      screenshot (golden) tests
  reports/     design, curriculum and QA audit reports
```

## Running

```bash
flutter pub get
flutter run
```

## Tests

```bash
flutter analyze
flutter test
```

Golden (screenshot) tests compare pixels against images in `test/golden/goldens/`.
Fonts and emoji render slightly differently on each operating system, so they
only pass on the OS the goldens were created on. After an intended UI change,
regenerate them with `flutter test --update-goldens test/golden`.

## Release build (Google Play)

1. Create an upload keystore once and keep it safe (losing it means you can't update the app):
   ```bash
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties` (it is git-ignored, never commit it):
   ```properties
   storePassword=<password>
   keyPassword=<password>
   keyAlias=upload
   storeFile=/full/path/to/upload-keystore.jks
   ```
3. Bump `version:` in `pubspec.yaml` for every upload, then build:
   ```bash
   flutter build appbundle --release
   ```
   Upload `build/app/outputs/bundle/release/app-release.aab` to the Play Console.

Without `key.properties` the release build is signed with the debug key, which
works for local testing but is rejected by Google Play.

## Store notes

- The app is aimed at children, so Google Play's **Families policy** applies, and the
  Data safety form must say that microphone audio is used for speech recognition.
- Android application ID: `com.kidsenglishadventure.app.kids_english_adventure`.
  It cannot be changed after the first Play Store upload.
