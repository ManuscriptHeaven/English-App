# Kids English Adventure

An offline app that teaches first English words to young children, with Pip the parrot.

## How it works

- **One menu.** A big Play button always opens the next lesson; topic cards below open any topic. No sign-up or profiles.
- **Level 1, Words** (37 lessons): ABC, nice words, numbers, colors, animals, family and more.
  Look and listen, find the picture, read the word, make the sentence.
- **Level 2, Talking** (41 lessons, for children who can read short words): 12 daily talks (home, school,
  shop, doctor...), following instructions, stories with questions, opposites, riddles and spelling.
- **Speaking practice.** The child answers out loud, hears their own voice, then hears Pip say it.
  Pronunciation is not graded. The recording stays on the device and is deleted right after.
- **Recorded voices for every line,** bundled in the app. No internet needed. The microphone is the only permission.
- **Parents page** behind a sum: progress, sound effects, start again.

## Project layout

```
lib/main.dart               starts the app
lib/features/learn/         the whole app: content, lesson plan, voice, screens
assets/learn/               lesson content, pictures, recorded voice
tool/build_learning_assets.py   Level 1 words; rebuilds assets/learn
tool/level2.py              Level 2 lessons
test/learn/                 plays every lesson on three screen sizes
```

The other folders in `lib/` are the earlier version of the app. `main.dart` no longer uses them.

Built with Flutter **3.47.0**. Pictures: Microsoft Fluent Emoji (MIT). Voice: Kokoro-82M (Apache 2.0).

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

- The app is aimed at children, so Google Play's **Families policy** applies. It collects no data; the microphone is used only for speaking practice on the device.
- Android application ID: `com.kidsenglishadventure.app.kids_english_adventure`.
  It cannot be changed after the first Play Store upload.
