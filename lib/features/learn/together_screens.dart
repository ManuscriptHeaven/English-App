import 'dart:async';

import 'package:flutter/material.dart';

import 'content.dart';
import 'ear.dart';
import 'lesson_plan.dart';
import 'progress.dart';
import 'recorder.dart';
import 'script_views.dart';
import 'voice.dart';
import 'widgets.dart';

/// Someone in a talk for two. [child] is null for a grown-up, whose lines and
/// stars are not kept.
class TalkPlayer {
  const TalkPlayer({required this.name, required this.picture, this.child});
  TalkPlayer.of(Child this.child) : name = child.name, picture = child.picture;

  static const grownUp = TalkPlayer(name: 'Grown-up', picture: 'man');

  final String name;
  final String picture;
  final Child? child;
}

/// Pick who talks with you, then pick a talk.
class TogetherScreen extends StatefulWidget {
  const TogetherScreen({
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
  State<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends State<TogetherScreen> {
  late final _partners = [
    for (final c in widget.progress.children)
      if (c != widget.progress.child) TalkPlayer.of(c),
    TalkPlayer.grownUp,
  ];

  // A brother or sister comes first; a grown-up can always step in.
  late TalkPlayer _partner = _partners.first;

  @override
  void initState() {
    super.initState();
    widget.voice.say([Say.whoWith]);
    widget.ear.wake();
  }

  void _open(LearnDuo talk) {
    widget.voice.stop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TogetherTalkScreen(
          talk: talk,
          players: [TalkPlayer.of(widget.progress.child), _partner],
          progress: widget.progress,
          voice: widget.voice,
          recorder: widget.recorder,
          ear: widget.ear,
        ),
      ),
    );
  }

  Widget _partnerCard(TalkPlayer p) => SizedBox(
    width: 116,
    child: Semantics(
      selected: p == _partner,
      child: BigButton(
        key: ValueKey('partner_${p.child?.id ?? 'grown_up'}'),
        semanticLabel: p.name,
        onTap: () => setState(() => _partner = p),
        color: p == _partner ? LearnColors.star : Colors.white,
        edge: p == _partner ? null : const Color(0xFFB9D7EA),
        radius: 22,
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Picture(pictureAsset(p.picture), size: 60),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _talkCard(LearnDuo talk) => BigButton(
    key: ValueKey(talk.id),
    semanticLabel: '${talk.title}. ${talk.parts.join(' and ')}',
    onTap: () => _open(talk),
    color: Colors.white,
    edge: const Color(0xFFFF8A3D),
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
    child: Column(
      children: [
        Expanded(child: Picture(pictureAsset(talk.picture))),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(talk.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        ),
        Icon(
          widget.progress.child.hasDone(talk.id) ? Icons.star_rounded : Icons.star_outline_rounded,
          size: 24,
          color: widget.progress.child.hasDone(talk.id) ? LearnColors.star : const Color(0xFFB4BDCB),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LearnPage(
    child: ListenableBuilder(
      listenable: widget.progress,
      builder: (context, _) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('home'),
                  tooltip: 'Home',
                  onPressed: () => Navigator.of(context).pop(),
                  iconSize: 38,
                  color: LearnColors.softInk,
                  icon: const Icon(Icons.home_rounded),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    Say.together,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      PipSays(Say.whoWith, onTap: () => widget.voice.say([Say.whoWith])),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [for (final p in _partners) _partnerCard(p)],
                      ),
                      const SizedBox(height: 18),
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
                    itemCount: widget.content.together.length,
                    itemBuilder: (_, i) => _talkCard(widget.content.together[i]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// One talk for two, said twice. The first time Pip says each line before the
/// player does. Then the parts change and the players manage on their own.
class TogetherTalkScreen extends StatefulWidget {
  const TogetherTalkScreen({
    super.key,
    required this.talk,
    required this.players,
    required this.progress,
    required this.voice,
    required this.recorder,
    required this.ear,
  });
  final LearnDuo talk;

  /// Two players. The first one starts.
  final List<TalkPlayer> players;
  final LearnProgress progress;
  final LearnVoice voice;
  final LearnRecorder recorder;
  final LearnEar ear;

  @override
  State<TogetherTalkScreen> createState() => _TogetherTalkScreenState();
}

class _TogetherTalkScreenState extends State<TogetherTalkScreen> {
  static const _colors = [Color(0xFFCFE1FF), Color(0xFFFFDDBF)];

  int _index = 0;
  bool _arriving = false;
  Timer? _arrival;

  int get _lines => widget.talk.lines.length;

  /// All lines, the page to change parts, and all lines again.
  int get _screens => 2 * _lines + 1;
  bool get _finished => _index >= _screens;

  @override
  void dispose() {
    _arrival?.cancel();
    widget.voice.stop();
    super.dispose();
  }

  /// Leaves screen [from]. A second tap while it fades out does nothing.
  void _next(int from) {
    if (!mounted || from != _index || _finished) return;
    setState(() {
      _index++;
      _arriving = true;
    });
    _arrival?.cancel();
    _arrival = Timer(const Duration(milliseconds: 400), () => setState(() => _arriving = false));
    if (_index == _lines) widget.voice.say([Say.changeParts]);
    if (_finished) {
      widget.progress.finishTogether(widget.talk, [for (final p in widget.players) ?p.child]);
      widget.voice.effect(Effect.star);
      widget.voice.say([Say.togetherDone]);
    }
  }

  void _again() {
    widget.voice.stop();
    setState(() => _index = 0);
  }

  /// Name, picture and part. Each player keeps their own color and side.
  Widget _player(int i, {required int part, VoidCallback? onTap}) {
    final p = widget.players[i];
    final picture = Picture(pictureAsset(p.picture), size: 68);
    return Semantics(
      button: onTap != null,
      label: '${p.name}, ${widget.talk.parts[part]}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: _colors[i], borderRadius: BorderRadius.circular(24)),
          child: Row(
            children: [
              if (i == 0) picture,
              if (i == 1 && onTap != null)
                const Icon(Icons.volume_up_rounded, size: 34, color: LearnColors.go),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: i == 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(p.name, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.talk.parts[part],
                        style: const TextStyle(fontSize: 20, color: LearnColors.softInk),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (i == 0 && onTap != null)
                const Icon(Icons.volume_up_rounded, size: 34, color: LearnColors.go),
              if (i == 1) picture,
            ],
          ),
        ),
      ),
    );
  }

  Widget _turn(int index) {
    final second = index > _lines;
    final line = second ? index - _lines - 1 : index;
    final part = line % 2;
    final who = second ? 1 - part : part;
    return SpeakStepView(
      SpeakStep(widget.talk.steps[line]),
      voice: widget.voice,
      recorder: widget.recorder,
      ear: widget.ear,
      conversation: true,
      sayFirst: !second,
      header: (sayLine) => _player(who, part: part, onTap: sayLine),
      onSpoken: (text, clear) {
        final child = widget.players[who].child;
        if (child != null) widget.progress.spoke(text, clear: clear, by: child);
      },
      onDone: () => _next(index),
    );
  }

  Widget _change() => Column(
    children: [
      PipSays(Say.changeParts, onTap: () => widget.voice.say([Say.changeParts])),
      const Spacer(),
      _player(0, part: 1),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Icon(Icons.swap_vert_rounded, size: 72, color: LearnColors.softInk),
      ),
      _player(1, part: 0),
      const Spacer(),
      NextArrow(onTap: () => _next(_lines)),
    ],
  );

  Widget _done() => Column(
    children: [
      const Expanded(child: Center(child: Picture('assets/learn/pictures/star.webp', size: 220))),
      const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          Say.togetherDone,
          key: ValueKey('done'),
          style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final p in widget.players) ...[
            Picture(pictureAsset(p.picture), size: 80),
            const SizedBox(width: 16),
          ],
        ],
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          BigButton(
            key: const ValueKey('again'),
            semanticLabel: 'Play this talk again',
            onTap: _again,
            color: Colors.white,
            edge: const Color(0xFFB9D7EA),
            child: const Icon(Icons.replay_rounded, size: 40, color: LearnColors.softInk),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Pulse(
              child: BigButton(
                key: const ValueKey('finish'),
                semanticLabel: 'Finish',
                onTap: () => Navigator.of(context).pop(),
                child: const Center(child: Icon(Icons.check_rounded, size: 40, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => LearnPage(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('home'),
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                iconSize: 38,
                color: LearnColors.softInk,
                icon: const Icon(Icons.close_rounded),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: LinearProgressIndicator(
                  value: _index / _screens,
                  minHeight: 18,
                  borderRadius: BorderRadius.circular(9),
                  backgroundColor: Colors.white,
                  color: LearnColors.star,
                  semanticsLabel: 'Talk progress',
                ),
              ),
              const SizedBox(width: 8),
              const Picture('assets/learn/pictures/star.webp', size: 40),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AbsorbPointer(
              absorbing: _arriving,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey(_index),
                  child: _finished
                      ? _done()
                      : _index == _lines
                      ? _change()
                      : _turn(_index),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
