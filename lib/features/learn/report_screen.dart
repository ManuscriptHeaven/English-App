import 'package:flutter/material.dart';

import 'content.dart';
import 'parent_screen.dart';
import 'progress.dart';
import 'voice.dart';
import 'widgets.dart';

/// For parents: what one child did, and which sentences need help.
class ReportScreen extends StatelessWidget {
  const ReportScreen({
    super.key,
    required this.content,
    required this.progress,
    required this.voice,
    required this.child,
  });
  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;
  final Child child;

  static const _heading = TextStyle(fontSize: 21, fontWeight: FontWeight.w700);
  static const _text = TextStyle(fontSize: 17, height: 1.4);
  static const _soft = TextStyle(fontSize: 15, height: 1.4, color: LearnColors.softInk);
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  DateTime _daysAgo(int days) {
    final now = progress.now;
    return DateTime(now.year, now.month, now.day - days);
  }

  String _dayName(String key) {
    if (key == dayKey(_daysAgo(0))) return 'Today';
    if (key == dayKey(_daysAgo(1))) return 'Yesterday';
    final d = DateTime.parse(key);
    return '${_weekdays[d.weekday - 1]} ${d.day}/${d.month}';
  }

  /// "At School, The Race (2 times)", in the order they were first played.
  String _titles(DayLog log) {
    final counts = <String, int>{};
    for (final id in log.finished) {
      final title = content.titleOf(id);
      if (title != null) counts[title] = (counts[title] ?? 0) + 1;
    }
    return [for (final e in counts.entries) e.value == 1 ? e.key : '${e.key} (${e.value} times)'].join(', ');
  }

  Widget _box(String title, List<Widget> children) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _heading),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );

  /// One circle for each of the last seven days, with the lessons finished.
  Widget _week() => Row(
    children: [
      for (var ago = 6; ago >= 0; ago--)
        Expanded(
          child: Builder(
            builder: (_) {
              final day = _daysAgo(ago);
              final count = child.on(day)?.finished.length ?? 0;
              return Semantics(
                label: '${_dayName(dayKey(day))}, $count lessons',
                excludeSemantics: true,
                child: Column(
                  children: [
                    FittedBox(
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: count > 0 ? LearnColors.star : const Color(0xFFEDF1F5),
                        ),
                        child: Text(
                          count > 0 ? '$count' : '',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_weekdays[day.weekday - 1], style: const TextStyle(fontSize: 14)),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
    ],
  );

  Widget _hardLine(String line, SpokenLine s) => InkWell(
    onTap: () => voice.say([line]),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                Text('Tried ${s.tries}, clear ${s.clear}', style: _soft),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.volume_up_rounded, size: 30, color: LearnColors.go),
        ],
      ),
    ),
  );

  Widget _topic(LearnTopic t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Picture(t.pictureAsset, size: 32),
        const SizedBox(width: 10),
        Expanded(child: Text(t.title, style: _text)),
        Text('${t.lessons.where((l) => child.hasDone(l.id)).length} of ${t.lessons.length}', style: _text),
      ],
    ),
  );

  Future<void> _reset(BuildContext context) async {
    if (await confirm(
      context,
      title: 'Start again from the beginning?',
      text: 'This removes all stars and finished lessons of ${child.name}.',
      yes: 'Start again',
    )) {
      await progress.reset(child);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(child.name), backgroundColor: LearnColors.sky),
    body: ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final hard = child.hardLines;
        final learned = child.learnedLines;
        final days = child.log;
        final lessons = content.allLessons;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _box('This week', [
                  _week(),
                  const SizedBox(height: 10),
                  Text('${child.stars} stars so far. Daily plans finished: ${child.days}.', style: _text),
                ]),
                _box('Hard sentences', [
                  if (hard.isEmpty)
                    const Text('None right now.', style: _text)
                  else ...[
                    const Text('Say these together. Tap one to hear it.', style: _text),
                    for (final (line, s) in hard.take(10)) _hardLine(line, s),
                    if (hard.length > 10) Text('And ${hard.length - 10} more.', style: _text),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'They come back in the daily review. The phone can mishear young voices, so take this '
                    'as a hint, not a mark.',
                    style: _soft,
                  ),
                ]),
                _box('Said clearly', [
                  Text('Different sentences: ${child.clearLines}', style: _text),
                  if (learned.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Text('Hard before, clear now:', style: _text),
                    for (final line in learned.take(5)) Text('•  $line', style: _text),
                  ],
                ]),
                _box('What ${child.name} practised', [
                  if (days.isEmpty)
                    const Text('Days show up here from the next lesson on.', style: _text)
                  else
                    for (final (day, log) in days.take(7))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_dayName(day), style: _text.copyWith(fontWeight: FontWeight.w700)),
                            if (log.finished.isNotEmpty) Text(_titles(log), style: _text),
                            if (log.said > 0)
                              Text('Speaking tries: ${log.said}, clear: ${log.clear}', style: _soft),
                          ],
                        ),
                      ),
                ]),
                _box(
                  'Lessons done: ${lessons.where((l) => child.hasDone(l.id)).length} of ${lessons.length}',
                  [
                    for (final level in LearnContent.levels) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Level $level: ${Say.levelNames[level - 1]}',
                          style: _text.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      for (final t in content.topicsIn(level)) _topic(t),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Talks for two: ${content.together.where((d) => child.hasDone(d.id)).length} '
                      'of ${content.together.length}',
                      style: _text,
                    ),
                  ],
                ),
                ListTile(
                  title: const Text('Start again from the beginning', style: TextStyle(fontSize: 18)),
                  trailing: const Icon(Icons.restart_alt_rounded),
                  onTap: () => _reset(context),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
