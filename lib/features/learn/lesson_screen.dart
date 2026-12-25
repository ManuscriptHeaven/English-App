import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'content.dart';
import 'ear.dart';
import 'lesson_plan.dart';
import 'progress.dart';
import 'recorder.dart';
import 'script_views.dart';
import 'voice.dart';
import 'widgets.dart';

/// Runs one lesson, one step per screen, and ends with a star.
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.lesson,
    required this.content,
    required this.progress,
    required this.voice,
    required this.recorder,
    required this.ear,
    this.daily = false,
    this.random,
  });

  final LearnLesson lesson;
  final LearnContent content;
  final LearnProgress progress;
  final LearnVoice voice;
  final LearnRecorder recorder;
  final LearnEar ear;

  /// Part of today's plan: the next button leads to the next part.
  final bool daily;
  final Random? random;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late final _steps = _plan();
  int _index = 0;

  // Each new step ignores taps for a moment, so an excited double tap never
  // answers or closes a screen the child has not seen yet.
  bool _arriving = false;
  Timer? _arrival;

  bool get _finished => _index >= _steps.length;

  List<LessonStep> _plan() {
    final progress = widget.progress;
    final finished = progress.finished(widget.content);
    if (widget.lesson.id != LearnContent.reviewId) {
      return planLesson(widget.lesson, finished: finished, random: widget.random);
    }
    return planReview(
      finished: finished,
      todaysTalk: progress.today(widget.content).parts.first,
      practise: progress.linesToPractise,
      together: widget.content.together,
      random: widget.random,
    );
  }

  @override
  void initState() {
    super.initState();
    if (_steps.any((s) => s is SpeakStep)) widget.ear.wake();
  }

  /// Leaves step [from]. A second tap while that step fades out does nothing.
  void _next(int from) {
    if (!mounted || from != _index || _finished) return;
    setState(() {
      _index++;
      _arriving = true;
    });
    _arrival?.cancel();
    _arrival = Timer(const Duration(milliseconds: 400), () => setState(() => _arriving = false));
    if (_finished) {
      widget.progress.finish(widget.lesson);
      widget.voice.effect(Effect.star);
      widget.voice.say([Say.lessonDone, if (_dayComplete) Say.dayDone]);
    }
  }

  @override
  void dispose() {
    _arrival?.cancel();
    widget.voice.stop();
    super.dispose();
  }

  bool get _dayComplete => widget.daily && widget.progress.today(widget.content).complete;

  void _open(LearnLesson lesson) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(
          lesson: lesson,
          content: widget.content,
          progress: widget.progress,
          voice: widget.voice,
          recorder: widget.recorder,
          ear: widget.ear,
          daily: widget.daily,
        ),
      ),
    );
  }

  void _playNext() {
    final progress = widget.progress;
    if (widget.daily) {
      final next = progress.today(widget.content).next;
      return next == null ? Navigator.of(context).pop() : _open(widget.content.lesson(next));
    }
    var level = widget.lesson.topic.level;
    // Finishing all of Level 1 leads straight into Level 2.
    if (level == 1 && widget.content.path(1).every(progress.isDone)) level = 2;
    progress.level = level;
    _open(progress.next(widget.content.path(level)));
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    void next() => _next(index);
    return LearnPage(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          children: [
            Row(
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
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _index / _steps.length),
                    duration: const Duration(milliseconds: 400),
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 18,
                      borderRadius: BorderRadius.circular(9),
                      backgroundColor: Colors.white,
                      color: LearnColors.star,
                      semanticsLabel: 'Lesson progress',
                    ),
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
                        ? _Done(
                            lesson: widget.lesson,
                            day: widget.daily ? widget.progress.today(widget.content) : null,
                            voice: widget.voice,
                            onNext: _playNext,
                            onAgain: () => _open(widget.lesson),
                            onHome: () => Navigator.of(context).pop(),
                          )
                        : switch (_steps[_index]) {
                            final LearnStep s => _LearnView(s, widget.voice, next),
                            final ListenStep s => _ListenView(s, widget.voice, next),
                            final ReadStep s => _ReadView(s, widget.voice, next),
                            final TilesStep s => _TilesView(s, widget.voice, next),
                            final PageStep s => PageStepView(s, widget.voice, next),
                            final AskStep s => AskStepView(s, widget.voice, next),
                            final SpeakStep s => SpeakStepView(
                              s,
                              voice: widget.voice,
                              recorder: widget.recorder,
                              ear: widget.ear,
                              onSpoken: (line, clear) => widget.progress.spoke(line, clear: clear),
                              onDone: next,
                            ),
                          },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ learn

class _LearnView extends StatefulWidget {
  const _LearnView(this.step, this.voice, this.onDone);
  final LearnStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<_LearnView> createState() => _LearnViewState();
}

class _LearnViewState extends State<_LearnView> {
  bool _heard = false;

  LearnWord get _word => widget.step.word;

  @override
  void initState() {
    super.initState();
    _introduce();
  }

  Future<void> _introduce() async {
    await widget.voice.say([
      _word.word,
      _word.sentence,
      if (widget.step.inviteToSpeak) Say.nowYou,
      _word.word,
    ]);
    if (mounted) setState(() => _heard = true);
  }

  @override
  Widget build(BuildContext context) {
    final again = widget.step.inviteToSpeak ? Say.nowYou : _word.sentence;
    return Column(
      children: [
        Expanded(
          child: BigButton(
            key: const ValueKey('learn_card'),
            onTap: () => widget.voice.say([_word.word]),
            color: Colors.white,
            edge: const Color(0xFFB9D7EA),
            semanticLabel: '${_word.label}. Tap to hear it.',
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Expanded(child: Center(child: Picture(_word.pictureAsset, size: 300))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _word.label,
                    style: TextStyle(
                      fontSize: _word.isLetter ? 84 : 60,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_word.isLetter)
                  Text(_word.example!, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600)),
                const Icon(Icons.volume_up_rounded, size: 40, color: LearnColors.go),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        PipSays(
          again,
          onTap: () => widget.voice.say(widget.step.inviteToSpeak ? [Say.nowYou, _word.word] : [again]),
        ),
        const SizedBox(height: 12),
        Pulse(
          on: _heard,
          child: BigButton(
            key: const ValueKey('next'),
            semanticLabel: 'Next',
            onTap: widget.onDone,
            child: const Center(child: Icon(Icons.arrow_forward_rounded, size: 48, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------- shared answer logic

/// Choosing one answer. A wrong tap fades that choice and asks again, so a
/// child always reaches the right one and is never marked as failing.
mixin _Choosing<T extends StatefulWidget> on State<T> {
  final _tried = <LearnWord>{};
  bool _right = false;

  LearnWord get answer;
  LearnVoice get voice;
  VoidCallback get onDone;
  List<String> get question;

  Future<void> choose(LearnWord word) async {
    if (_right) return;
    if (word == answer) {
      setState(() => _right = true);
      voice.effect(Effect.correct);
      await voice.say([answer.word, praise()]);
      onDone();
    } else {
      setState(() => _tried.add(word));
      voice.effect(Effect.tryAgain);
      await voice.say([Say.tryAgain, ...question]);
    }
  }

  ChoiceCard card(LearnWord w, {required bool picture}) => ChoiceCard(
    key: ValueKey('answer_${w.id}'),
    label: w.label,
    pictureAsset: picture ? w.pictureAsset : null,
    fontSize: w.isLetter ? 64 : 36,
    right: _right && w == answer,
    tried: _tried.contains(w),
    onTap: () => choose(w),
  );
}

// ----------------------------------------------------------------- listen

class _ListenView extends StatefulWidget {
  const _ListenView(this.step, this.voice, this.onDone);
  final ListenStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<_ListenView> createState() => _ListenViewState();
}

class _ListenViewState extends State<_ListenView> with _Choosing {
  @override
  LearnWord get answer => widget.step.word;
  @override
  LearnVoice get voice => widget.voice;
  @override
  VoidCallback get onDone => widget.onDone;
  @override
  List<String> get question => [answer.ask];

  @override
  void initState() {
    super.initState();
    voice.say(question);
  }

  @override
  Widget build(BuildContext context) {
    final choices = widget.step.choices;
    Widget cell(LearnWord w) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: card(w, picture: !w.isLetter),
      ),
    );
    return Column(
      children: [
        // Showing "Find the letter A" would give the answer away.
        PipSays(answer.isLetter ? Say.listenAndTap : answer.ask, onTap: () => voice.say(question)),
        const SizedBox(height: 12),
        if (choices.length <= 3)
          for (final w in choices) cell(w)
        else
          for (var i = 0; i < choices.length; i += 2)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final w in choices.skip(i).take(2)) cell(w)],
              ),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------- read

class _ReadView extends StatefulWidget {
  const _ReadView(this.step, this.voice, this.onDone);
  final ReadStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<_ReadView> createState() => _ReadViewState();
}

class _ReadViewState extends State<_ReadView> with _Choosing {
  @override
  LearnWord get answer => widget.step.word;
  @override
  LearnVoice get voice => widget.voice;
  @override
  VoidCallback get onDone => widget.onDone;
  @override
  List<String> get question => answer.isLetter ? [answer.example!, Say.whatLetter] : [Say.readAndTap];

  @override
  void initState() {
    super.initState();
    voice.say(question);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PipSays(question.last, onTap: () => voice.say(question)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Center(child: Picture(answer.pictureAsset, size: 280)),
        ),
      ),
      if (answer.isLetter)
        SizedBox(
          height: 120,
          child: Row(
            children: [
              for (final w in widget.step.choices)
                Expanded(
                  child: Padding(padding: const EdgeInsets.all(6), child: card(w, picture: false)),
                ),
            ],
          ),
        )
      else
        for (final w in widget.step.choices)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: SizedBox(height: 74, child: card(w, picture: false)),
          ),
    ],
  );
}

// --------------------------------------------------------------- sentence

class _TilesView extends StatefulWidget {
  const _TilesView(this.step, this.voice, this.onDone);
  final TilesStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<_TilesView> createState() => _TilesViewState();
}

class _TilesViewState extends State<_TilesView> {
  final _used = <int>[]; // tile positions, in the order they were placed
  int? _wrongTile;
  int _wrongCount = 0;

  TilesStep get _step => widget.step;
  String get _title => _step.spelling ? Say.spell : Say.makeSentence;
  bool get _complete => _used.length == _step.answer.length;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  Future<void> _ask() => widget.voice.say([_title, _step.text]);

  Future<void> _tap(int i) async {
    if (_complete || _used.contains(i)) return;
    if (_step.tiles[i] != _step.answer[_used.length]) {
      setState(() {
        _wrongTile = i;
        _wrongCount++;
      });
      widget.voice.effect(Effect.tryAgain);
      await widget.voice.say([Say.tryAgain, _step.text]);
      return;
    }
    setState(() {
      _used.add(i);
      _wrongTile = null;
      _wrongCount = 0;
    });
    if (!_complete) {
      await widget.voice.say([_step.tiles[i]]);
      return;
    }
    widget.voice.effect(Effect.correct);
    await widget.voice.say([_step.text, praise()]);
    widget.onDone();
  }

  Widget _tileText(String text) => Text(
    text,
    style: TextStyle(fontSize: _step.spelling ? 38 : 28, height: 1.1, fontWeight: FontWeight.w600),
  );

  @override
  Widget build(BuildContext context) {
    // After a wrong tap the right tile pulses, so nobody gets stuck.
    final hint = _wrongCount > 0 && !_complete
        ? [for (var i = 0; i < _step.tiles.length; i++) i]
              .firstWhere((i) => !_used.contains(i) && _step.tiles[i] == _step.answer[_used.length])
        : null;
    return Column(
      children: [
        PipSays(_title, onTap: _ask),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(child: Picture(_step.pictureAsset, size: 240)),
          ),
        ),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _complete ? const Color(0xFFB9F2C5) : Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: _complete
              ? Text(
                  _step.text,
                  key: const ValueKey('sentence_done'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w700),
                )
              : Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < _step.answer.length; i++)
                      i < _used.length
                          ? _tileText(_step.tiles[_used[i]])
                          : Container(
                              width: 56,
                              height: 36,
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    width: 4,
                                    color: i == _used.length ? LearnColors.go : const Color(0xFFB4BDCB),
                                  ),
                                ),
                              ),
                            ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        // Long sentences have many tiles; they shrink a little rather than run off
        // the screen.
        Flexible(
          child: LayoutBuilder(
            builder: (_, box) => FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: box.maxWidth,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < _step.tiles.length; i++)
                      Visibility.maintain(
                        visible: !_used.contains(i),
                        child: Pulse(
                          on: hint == i,
                          child: Shake(
                            count: _wrongTile == i ? _wrongCount : 0,
                            child: BigButton(
                              key: ValueKey('tile_$i'),
                              onTap: () => _tap(i),
                              semanticLabel: _step.tiles[i],
                              color: hint == i ? const Color(0xFFFFE9A8) : Colors.white,
                              edge: hint == i ? LearnColors.star : const Color(0xFFB9D7EA),
                              radius: 20,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              child: _tileText(_step.tiles[i]),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

// ------------------------------------------------------------------- done

class _Done extends StatelessWidget {
  const _Done({
    required this.lesson,
    required this.day,
    required this.voice,
    required this.onNext,
    required this.onAgain,
    required this.onHome,
  });
  final LearnLesson lesson;

  /// Today's plan, when this lesson was part of it.
  final DayPlan? day;
  final LearnVoice voice;
  final VoidCallback onNext;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: const Picture('assets/learn/pictures/star.webp', size: 240),
          ),
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          day?.complete ?? false ? 'All done today!' : 'You did it!',
          key: const ValueKey('done'),
          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w700),
        ),
      ),
      if (day != null) ...[const SizedBox(height: 8), DayStars(day!, size: 48)],
      const SizedBox(height: 12),
      Row(
        children: [
          for (final w in lesson.words)
            Expanded(
              child: Semantics(
                button: true,
                label: w.label,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => voice.say([w.word]),
                  child: Column(
                    children: [
                      Picture(w.pictureAsset, size: 64),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          w.label,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          BigButton(
            semanticLabel: 'Home',
            onTap: onHome,
            color: Colors.white,
            edge: const Color(0xFFB9D7EA),
            child: const Icon(Icons.home_rounded, size: 40, color: LearnColors.softInk),
          ),
          const SizedBox(width: 12),
          BigButton(
            key: const ValueKey('again'),
            semanticLabel: 'Play this lesson again',
            onTap: onAgain,
            color: Colors.white,
            edge: const Color(0xFFB9D7EA),
            child: const Icon(Icons.replay_rounded, size: 40, color: LearnColors.softInk),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Pulse(
              child: BigButton(
                key: const ValueKey('play_next'),
                semanticLabel: day?.complete ?? false ? 'Finish' : 'Play the next lesson',
                onTap: onNext,
                child: Center(
                  child: Icon(
                    day?.complete ?? false ? Icons.check_rounded : Icons.play_arrow_rounded,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
