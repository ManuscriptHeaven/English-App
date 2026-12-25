# Kids English Adventure

An offline app that teaches first English words to young children, with Pip the parrot.

## How it works

- **Each child has a name, a picture and their own progress.** With two or more, the app asks who is playing.
- **Today** is a daily plan of about 10 minutes: a new talk, a review of older lessons (unclear sentences first),
  and one more lesson such as a story. Play and the topic cards below stay open for more.
- **Talk together** is for two: a brother, sister or grown-up takes the other part (shopkeeper and customer, doctor
  and sick child). After one round they change parts. 10 talks, all offline.
- **Level 1, Words** (37 lessons): ABC, nice words, numbers, colors, animals, family and more.
  Look and listen, find the picture, read the word, make the sentence.
- **Level 2, Talking** (70 lessons, for children who can read short words): 30 daily talks (home, school,
  shop, doctor...), following instructions, stories with questions, Islamic manners, opposites, riddles and spelling.
- **Speaking check.** The child answers out loud and hears their own voice. The words the phone recognised turn green.
  An unclear sentence gets one more try with help, and the child can always go on. Recognition runs on the device
  (Moonshine tiny model through sherpa-onnx); the recording is deleted right after.
- **Recorded voices for every line,** bundled in the app. No internet needed. The microphone is the only permission.
- **Parents page** behind a sum: a report for each child (what they practised each day, hard sentences to say together,
  topics done), sound effects, add or remove a child.

## Project layout

```
lib/main.dart               starts the app
lib/features/learn/         the whole app: content, lesson plan, voice, screens
assets/learn/               lesson content, pictures, recorded voice
assets/speech/              speech recognition model
tool/build_learning_assets.py   Level 1 words; rebuilds assets/learn
tool/level2.py              Level 2 lessons
tool/together.py            talks for two
test/learn/                 plays every lesson on three screen sizes, checks the speech model
```

The other folders in `lib/` are the earlier version of the app. `main.dart` no longer uses them.

Built with Flutter **3.47.0**. Pictures: Microsoft Fluent Emoji (MIT). Voice: Kokoro-82M (Apache 2.0).
Speech model: Moonshine tiny (MIT).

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

- The app is aimed at children, so Google Play's **Families policy** applies. It collects no data; the microphone is used only for speaking practice, checked on the device.
- Android application ID: `com.kidsenglishadventure.app.kids_english_adventure`.
  It cannot be changed after the first Play Store upload.
