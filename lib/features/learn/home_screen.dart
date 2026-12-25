import 'package:flutter/material.dart';

import 'content.dart';
import 'ear.dart';
import 'lesson_screen.dart';
import 'parent_screen.dart';
import 'child_screens.dart';
import 'progress.dart';
import 'together_screens.dart';
import 'recorder.dart';
import 'voice.dart';
import 'widgets.dart';

/// The only menu in the app: today's plan, a Play button for more, then a card
/// per topic. Every tap here starts a lesson straight away.
class LearnHomeScreen extends StatefulWidget {
  const LearnHomeScreen({
    super.key,
    required this.content,
    required this.progress,
    required this.voice,
    required this.recorder,
    required this.ear,
    required this.onSwitchChild,
  });

  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;
  final LearnRecorder recorder;
  final LearnEar ear;
  final VoidCallback onSwitchChild;

  @override
  State<LearnHomeScreen> createState() => _LearnHomeScreenState();
}

class _LearnHomeScreenState extends State<LearnHomeScreen> {
  @override
  void initState() {
    super.initState();
    widget.voice.say([Say.welcome]);
  }

  void _open(LearnLesson lesson, {bool daily = false}) {
    widget.voice.stop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(
          lesson: lesson,
          content: widget.content,
          progress: widget.progress,
          voice: widget.voice,
          recorder: widget.recorder,
          ear: widget.ear,
          daily: daily,
        ),
      ),
    );
  }

  void _playToday() {
    final next = widget.progress.today(widget.content).next;
    if (next == null) {
      widget.voice.say([Say.dayDone]);
    } else {
      _open(widget.content.lesson(next), daily: true);
    }
  }

  void _talkTogether() {
    widget.voice.stop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TogetherScreen(
          content: widget.content,
          progress: widget.progress,
          voice: widget.voice,
          recorder: widget.recorder,
          ear: widget.ear,
        ),
      ),
    );
  }

  void _showLevel(int level) {
    widget.progress.level = level;
    widget.voice.say([Say.levelNames[level - 1]]);
  }

  Future<void> _openParents() async {
    widget.voice.stop();
    final ok = await showDialog<bool>(context: context, builder: (_) => const ParentGate());
    if (ok == true && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ParentScreen(content: widget.content, progress: widget.progress, voice: widget.voice),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.progress,
    builder: (context, _) {
      final level = widget.progress.level;
      final next = widget.progress.next(widget.content.path(level));
      final today = widget.progress.today(widget.content);
      final topics = widget.content.topicsIn(level);
      return LearnPage(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ChildButton(child: widget.progress.child, onTap: widget.onSwitchChild),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Picture('assets/learn/pictures/star.webp', size: 36),
                      const SizedBox(width: 4),
                      Text(
                        '${widget.progress.stars}',
                        semanticsLabel: '${widget.progress.stars} stars',
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                      ),
                      TextButton(
                        onPressed: _openParents,
                        style: TextButton.styleFrom(
                          foregroundColor: LearnColors.softInk,
                          minimumSize: const Size(48, 48),
                        ),
                        child: const Text('Parents'),
                      ),
                    ],
                  ),
                  PipSays("Let's learn English!", size: 92, onTap: () => widget.voice.say([Say.welcome])),
                  const SizedBox(height: 12),
                  _TodayButton(day: today, content: widget.content, onTap: _playToday),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (final l in LearnContent.levels) ...[
                        if (l > 1) const SizedBox(width: 12),
                        Expanded(
                          child: _LevelTab(level: l, selected: l == level, onTap: () => _showLevel(l)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Pulse(
                    on: today.complete,
                    child: BigButton(
                      key: const ValueKey('play'),
                      color: const Color(0xFF3A86FF),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      semanticLabel: 'Play. ${next.title}',
                      onTap: () => _open(next),
                      child: Row(
                        children: [
                          const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 60),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Play',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  next.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    height: 1.1,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Picture(next.topic.pictureAsset, size: 60),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BigButton(
                    key: const ValueKey('together'),
                    semanticLabel: Say.together,
                    onTap: _talkTogether,
                    color: const Color(0xFFFF8A3D),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: const Row(
                      children: [
                        Icon(Icons.forum_rounded, color: Colors.white, size: 52),
                        SizedBox(width: 14),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              Say.together,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent: 172,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 14,
                ),
                itemCount: topics.length,
                itemBuilder: (_, i) {
                  final topic = topics[i];
                  return _TopicCard(
                    topic: topic,
                    done: widget.progress.doneIn(topic),
                    onTap: () => _open(widget.progress.next(topic.lessons)),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Starts the next part of today's plan. Once all parts are done it rests.
class _TodayButton extends StatelessWidget {
  const _TodayButton({required this.day, required this.content, required this.onTap});
  final DayPlan day;
  final LearnContent content;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final part = day.next;
    final next = part == null ? null : content.lesson(part);
    final ink = next == null ? LearnColors.ink : Colors.white;
    return Pulse(
      on: next != null,
      child: BigButton(
        key: const ValueKey('today'),
        semanticLabel: next == null ? 'All done today' : 'Today. ${next.title}',
        onTap: onTap,
        color: next == null ? Colors.white : LearnColors.go,
        edge: next == null ? LearnColors.star : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      next == null ? 'All done today!' : 'Today',
                      style: TextStyle(fontSize: 40, height: 1.1, fontWeight: FontWeight.w700, color: ink),
                    ),
                  ),
                  if (next != null)
                    Text(
                      next.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w600, color: ink),
                    ),
                  const SizedBox(height: 4),
                  DayStars(day, size: 40, emptyColor: Colors.white),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Picture(next?.topic.pictureAsset ?? pictureAsset('trophy'), size: 96),
          ],
        ),
      ),
    );
  }
}

class _LevelTab extends StatelessWidget {
  const _LevelTab({required this.level, required this.selected, required this.onTap});
  final int level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: BigButton(
      key: ValueKey('level_$level'),
      semanticLabel: 'Level $level. ${Say.levelNames[level - 1]}',
      onTap: onTap,
      color: selected ? LearnColors.star : Colors.white,
      edge: selected ? null : const Color(0xFFB9D7EA),
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$level  ${Say.levelNames[level - 1]}',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ),
  );
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic, required this.done, required this.onTap});
  final LearnTopic topic;
  final int done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BigButton(
    key: ValueKey('topic_${topic.id}'),
    semanticLabel: '${topic.title}. $done of ${topic.lessons.length} lessons done',
    onTap: onTap,
    color: Colors.white,
    edge: topic.color,
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
    child: Column(
      children: [
        Expanded(child: Picture(topic.pictureAsset)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(topic.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (topic.lessons.length > 7) ...[
                const Icon(Icons.star_rounded, size: 24, color: LearnColors.star),
                Text(' $done / ${topic.lessons.length}', style: const TextStyle(fontSize: 19)),
              ] else
                for (var i = 0; i < topic.lessons.length; i++)
                  Icon(
                    i < done ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 24,
                    color: i < done ? LearnColors.star : const Color(0xFFB4BDCB),
                  ),
            ],
          ),
        ),
      ],
    ),
  );
}
