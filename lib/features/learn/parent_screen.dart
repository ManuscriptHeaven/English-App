import 'dart:math';

import 'package:flutter/material.dart';

import 'child_screens.dart';
import 'content.dart';
import 'progress.dart';
import 'report_screen.dart';
import 'voice.dart';
import 'widgets.dart';

/// A small sum that keeps young children out of the parent page.
class ParentGate extends StatefulWidget {
  const ParentGate({super.key, this.random});
  final Random? random;

  @override
  State<ParentGate> createState() => _ParentGateState();
}

class _ParentGateState extends State<ParentGate> {
  late final Random _rng = widget.random ?? Random();
  late int _a, _b;
  late List<int> _options;

  @override
  void initState() {
    super.initState();
    _newSum();
  }

  void _newSum() {
    _a = 6 + _rng.nextInt(4);
    _b = 6 + _rng.nextInt(4);
    _options = [_a * _b, _a * _b + 3, _a * _b - 4, _a * _b + 10]..shuffle(_rng);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('For parents'),
    scrollable: true, // very short phones
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$_a × $_b = ?', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final n in _options)
              FilledButton.tonal(
                key: ValueKey('gate_$n'),
                style: FilledButton.styleFrom(minimumSize: const Size(84, 52)),
                onPressed: () => n == _a * _b ? Navigator.of(context).pop(true) : setState(_newSum),
                child: Text('$n', style: const TextStyle(fontSize: 22)),
              ),
          ],
        ),
      ],
    ),
    actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel'))],
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

class ParentScreen extends StatelessWidget {
  const ParentScreen({super.key, required this.content, required this.progress, required this.voice});
  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;

  Future<void> _confirmRemove(BuildContext context, Child child) async {
    if (await confirm(
      context,
      title: 'Remove ${child.name}?',
      text: 'This also removes the stars and progress of ${child.name}.',
      yes: 'Remove',
    )) {
      await progress.removeChild(child);
    }
  }

  static const _heading = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);

  Widget _childTile(BuildContext context, Child child) => ListTile(
    key: ValueKey('parent_child_${child.id}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    tileColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    leading: Picture(pictureAsset(child.picture), size: 40),
    title: Text(child.name, style: _heading),
    subtitle: const Text('See the report'),
    onTap: () {
      voice.stop();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportScreen(content: content, progress: progress, voice: voice, child: child),
        ),
      );
    },
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Change ${child.name}',
          onPressed: () => editChild(context, progress, voice, child),
          icon: const Icon(Icons.edit_rounded),
        ),
        if (progress.children.length > 1)
          IconButton(
            tooltip: 'Remove ${child.name}',
            onPressed: () => _confirmRemove(context, child),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('For parents'), backgroundColor: LearnColors.sky),
    body: ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                for (final c in progress.children)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: _childTile(context, c)),
                if (progress.children.length < LearnProgress.maxChildren)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: const Icon(Icons.person_add_alt_1_rounded, size: 32),
                    title: const Text('Add a child', style: TextStyle(fontSize: 18)),
                    onTap: () => editChild(context, progress, voice),
                  ),
                const Divider(height: 32),
                const Text(
                  'The Today button gives about 10 minutes a day: a talk, a review of older lessons, and '
                  'one more lesson such as a story. The rest of the app stays open for more.\n\n'
                  'Afterwards, use the same questions at home, such as "What do you want for breakfast?"',
                  style: TextStyle(fontSize: 17, height: 1.4),
                ),
                const SizedBox(height: 16),
                const Text(
                  'With Talk together, two children say a talk to each other. A grown-up can also take a part.',
                  style: TextStyle(fontSize: 17, height: 1.4),
                ),
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sound effects', style: TextStyle(fontSize: 18)),
                  subtitle: const Text("Pip's voice always stays on"),
                  value: progress.effectsOn,
                  onChanged: (on) => progress.effectsOn = on,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Privacy and credits', style: TextStyle(fontSize: 18)),
                  subtitle: const Text(
                    'The app works offline and collects nothing. The microphone is only used when your child '
                    'taps it. The recording is checked on this device and then deleted. It never '
                    'leaves this device. Pictures: Microsoft Fluent Emoji (MIT). Voice: Kokoro (Apache 2.0). '
                    'Speech check: Moonshine (MIT) with sherpa-onnx (Apache 2.0).',
                  ),
                  onTap: () => showLicensePage(context: context, applicationName: 'Kids English Adventure'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
