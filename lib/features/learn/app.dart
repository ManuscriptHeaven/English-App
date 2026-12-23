import 'package:flutter/material.dart';

import 'child_screens.dart';
import 'content.dart';
import 'ear.dart';
import 'home_screen.dart';
import 'progress.dart';
import 'recorder.dart';
import 'voice.dart';
import 'widgets.dart';

class KidsEnglishAdventureApp extends StatefulWidget {
  const KidsEnglishAdventureApp({
    super.key,
    required this.content,
    required this.progress,
    required this.voice,
    required this.recorder,
    required this.ear,
  });

  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;
  final LearnRecorder recorder;
  final LearnEar ear;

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
    home: _Start(widget),
  );
}

/// Finds out who is playing, then shows that child's home screen.
class _Start extends StatefulWidget {
  const _Start(this.app);
  final KidsEnglishAdventureApp app;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  LearnProgress get _progress => widget.app.progress;

  // An only child is never asked.
  late bool _chosen = _progress.children.length == 1;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    if (!_progress.hasChildren) {
      return ChildFormScreen(
        progress: _progress,
        voice: app.voice,
        // On to the list, where brothers and sisters can be added.
        onSaved: () => setState(() => _chosen = false),
      );
    }
    if (!_chosen) {
      return WhoPlaysScreen(
        progress: _progress,
        voice: app.voice,
        onChosen: () => setState(() => _chosen = true),
      );
    }
    return LearnHomeScreen(
      content: app.content,
      progress: _progress,
      voice: app.voice,
      recorder: app.recorder,
      ear: app.ear,
      onSwitchChild: () => setState(() => _chosen = false),
    );
  }
}
