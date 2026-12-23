import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/learn/content.dart';
import 'features/learn/home_screen.dart';
import 'features/learn/progress.dart';
import 'features/learn/recorder.dart';
import 'features/learn/voice.dart';
import 'features/learn/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Microsoft Fluent Emoji',
    ], await rootBundle.loadString('assets/learn/LICENSE-pictures.txt'));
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
    ),
  );
}

class KidsEnglishAdventureApp extends StatefulWidget {
  const KidsEnglishAdventureApp({
    super.key,
    required this.content,
    required this.progress,
    required this.voice,
    required this.recorder,
  });

  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;
  final LearnRecorder recorder;

  @override
  State<KidsEnglishAdventureApp> createState() => _KidsEnglishAdventureAppState();
}

class _KidsEnglishAdventureAppState extends State<KidsEnglishAdventureApp> {
  // Pip goes quiet and the microphone closes when the app is put away.
  late final _lifecycle = AppLifecycleListener(
    onHide: () {
      widget.voice.stop();
      widget.recorder.finish();
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kids English Adventure',
    debugShowCheckedModeBanner: false,
    theme: learnTheme(),
    // Cards are already large; cap extra system scaling so they still fit.
    builder: (_, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: child!),
    home: LearnHomeScreen(
      content: widget.content,
      progress: widget.progress,
      voice: widget.voice,
      recorder: widget.recorder,
    ),
  );
}
