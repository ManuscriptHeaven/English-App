import 'package:flutter/material.dart';

import 'content.dart';
import 'lesson_screen.dart';
import 'parent_screen.dart';
import 'progress.dart';
import 'voice.dart';
import 'widgets.dart';

/// The only menu in the app: one big Play button, then a card per topic.
/// Every tap here starts a lesson straight away.
class LearnHomeScreen extends StatefulWidget {
  const LearnHomeScreen({super.key, required this.content, required this.progress, required this.voice});

  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;

  @override
  State<LearnHomeScreen> createState() => _LearnHomeScreenState();
}

class _LearnHomeScreenState extends State<LearnHomeScreen> {
  @override
  void initState() {
    super.initState();
    widget.voice.say([Say.welcome]);
  }

  void _open(LearnLesson lesson) {
    widget.voice.stop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(
          lesson: lesson,
          content: widget.content,
          progress: widget.progress,
          voice: widget.voice,
        ),
      ),
    );
  }

  Future<void> _openParents() async {
    widget.voice.stop();
    final ok = await showDialog<bool>(context: context, builder: (_) => const ParentGate());
    if (ok == true && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ParentScreen(content: widget.content, progress: widget.progress),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.progress,
    builder: (context, _) {
      final next = widget.progress.next(widget.content.path);
      return LearnPage(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      const Picture('assets/learn/pictures/star.webp', size: 40),
                      const SizedBox(width: 6),
                      Text(
                        '${widget.progress.stars}',
                        semanticsLabel: '${widget.progress.stars} stars',
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _openParents,
                        icon: const Icon(Icons.lock_outline_rounded, size: 20),
                        label: const Text('Parents'),
                        style: TextButton.styleFrom(
                          foregroundColor: LearnColors.softInk,
                          minimumSize: const Size(48, 48),
                        ),
                      ),
                    ],
                  ),
                  PipSays("Let's learn English!", size: 92, onTap: () => widget.voice.say([Say.welcome])),
                  const SizedBox(height: 14),
                  Pulse(
                    child: BigButton(
                      key: const ValueKey('play'),
                      semanticLabel: 'Play. ${next.topic.title}',
                      onTap: () => _open(next),
                      child: Row(
                        children: [
                          const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 76),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Play',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 40,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  next.topic.title,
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
                          Picture(next.topic.pictureAsset, size: 72),
                        ],
                      ),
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
                itemCount: widget.content.topics.length,
                itemBuilder: (_, i) {
                  final topic = widget.content.topics[i];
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
