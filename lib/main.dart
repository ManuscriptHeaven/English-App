import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/learn/app.dart';
import 'features/learn/content.dart';
import 'features/learn/device_ear.dart';
import 'features/learn/progress.dart';
import 'features/learn/recorder.dart';
import 'features/learn/voice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Microsoft Fluent Emoji',
    ], await rootBundle.loadString('assets/learn/LICENSE-pictures.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Moonshine speech model',
    ], await rootBundle.loadString('assets/speech/LICENSE.txt'));
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  final content = await LearnContent.load();
  final progress = await LearnProgress.load();
  runApp(
    KidsEnglishAdventureApp(
      content: content,
      progress: progress,
      voice: RecordedVoice(effectsOn: () => progress.effectsOn),
      recorder: DeviceRecorder(),
      ear: DeviceEar(),
    ),
  );
}
