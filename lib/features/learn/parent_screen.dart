import 'dart:math';

import 'package:flutter/material.dart';

import 'content.dart';
import 'progress.dart';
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

class ParentScreen extends StatelessWidget {
  const ParentScreen({super.key, required this.content, required this.progress});
  final LearnContent content;
  final LearnProgress progress;

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start again from the beginning?'),
        content: const Text('This removes all stars and finished lessons on this device.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep progress')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Start again')),
        ],
      ),
    );
    if (ok == true) await progress.reset();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('For parents'), backgroundColor: LearnColors.sky),
    body: ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final done = progress.finished(content);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Text(
                  '${done.length} of ${content.allLessons.length} lessons done',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Level 1 teaches first words. Level 2 is for children who can read short words: '
                  'they listen to daily talks, answer out loud and hear themselves back.\n\n'
                  'One lesson takes 3 to 5 minutes. Afterwards, use the same questions at home, '
                  'such as "What do you want for breakfast?"',
                  style: TextStyle(fontSize: 17, height: 1.4),
                ),
                const SizedBox(height: 16),
                for (final level in LearnContent.levels) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      'Level $level: ${Say.levelNames[level - 1]}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                    ),
                  ),
                  for (final t in content.topicsIn(level))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Picture(t.pictureAsset, size: 34),
                          const SizedBox(width: 10),
                          Expanded(child: Text(t.title, style: const TextStyle(fontSize: 18))),
                          Text(
                            '${progress.doneIn(t)} of ${t.lessons.length}',
                            style: const TextStyle(fontSize: 18),
                          ),
                        ],
                      ),
                    ),
                ],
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
                  title: const Text('Start again from the beginning', style: TextStyle(fontSize: 18)),
                  trailing: const Icon(Icons.restart_alt_rounded),
                  onTap: () => _confirmReset(context),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Privacy and credits', style: TextStyle(fontSize: 18)),
                  subtitle: const Text(
                    'The app works offline and collects nothing. The microphone is only used when your child '
                    'taps it. The recording is played back, then deleted, and never leaves this device. '
                    'Pictures: Microsoft Fluent Emoji (MIT). Voice: Kokoro (Apache 2.0).',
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
