import 'dart:math';

import 'package:flutter/material.dart';

import 'content.dart';
import 'lesson_plan.dart';
import 'recorder.dart';
import 'voice.dart';
import 'widgets.dart';

String praise() => Say.praise[Random().nextInt(Say.praise.length)];

class NextArrow extends StatelessWidget {
  const NextArrow({super.key, required this.onTap, this.pulse = true});
  final VoidCallback onTap;
  final bool pulse;

  @override
  Widget build(BuildContext context) => Pulse(
    on: pulse,
    child: BigButton(
      key: const ValueKey('next'),
      semanticLabel: 'Next',
      onTap: onTap,
      child: const Center(child: Icon(Icons.arrow_forward_rounded, size: 48, color: Colors.white)),
    ),
  );
}

class _Scene extends StatelessWidget {
  const _Scene(this.picture, {this.size = 340});
  final String picture;
  final double size;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(child: Picture(pictureAsset(picture), size: size)),
    ),
  );
}

// ------------------------------------------------------------------- page

/// A sentence with its picture. Tapping a word says that word.
class PageStepView extends StatefulWidget {
  const PageStepView(this.step, this.voice, this.onDone, {super.key});
  final PageStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<PageStepView> createState() => _PageStepViewState();
}

class _PageStepViewState extends State<PageStepView> {
  bool _heard = false;

  String get _text => widget.step.script.text;

  @override
  void initState() {
    super.initState();
    widget.voice.say([_text]).then((_) {
      if (mounted) setState(() => _heard = true);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Scene(widget.step.script.picture!, size: 460),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final word in _text.split(' '))
                    GestureDetector(
                      onTap: () => widget.voice.say(sentenceWords(word)),
                      child: Text(
                        word,
                        style: const TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hear it again',
              iconSize: 38,
              color: LearnColors.go,
              onPressed: () => widget.voice.say([_text]),
              icon: const Icon(Icons.volume_up_rounded),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      NextArrow(onTap: widget.onDone, pulse: _heard),
    ],
  );
}

// -------------------------------------------------------------------- ask

class AskStepView extends StatefulWidget {
  const AskStepView(this.step, this.voice, this.onDone, {super.key});
  final AskStep step;
  final LearnVoice voice;
  final VoidCallback onDone;

  @override
  State<AskStepView> createState() => _AskStepViewState();
}

class _AskStepViewState extends State<AskStepView> {
  final _tried = <ScriptChoice>{};
  bool _right = false;
  ScriptChoice? _reading;
  int _turn = 0;

  ScriptStep get _script => widget.step.script;
  String get _question => _script.voiced(_script.text);

  @override
  void initState() {
    super.initState();
    _ask();
  }

  /// Says the question. In a talk, the replies are read out too, so a child
  /// who can not read long sentences yet can still answer by listening.
  Future<void> _ask() async {
    final turn = ++_turn;
    await widget.voice.say([_question]);
    if (_script.by == null) return;
    for (final c in widget.step.choices) {
      if (!mounted || turn != _turn) return;
      if (_tried.contains(c)) continue;
      setState(() => _reading = c);
      await widget.voice.say([c.text]);
    }
    if (mounted && turn == _turn) setState(() => _reading = null);
  }

  Future<void> _choose(ScriptChoice c) async {
    if (_right) return;
    _turn++;
    _reading = null;
    if (c == widget.step.answer) {
      setState(() => _right = true);
      widget.voice.effect(Effect.correct);
      await widget.voice.say([_script.then ?? c.text, praise()]);
      widget.onDone();
    } else {
      setState(() => _tried.add(c));
      widget.voice.effect(Effect.tryAgain);
      await widget.voice.say([c.text, Say.tryAgain, _question]);
    }
  }

  Widget _card(ScriptChoice c) => ChoiceCard(
    key: ValueKey('choice_${widget.step.choices.indexOf(c)}'),
    label: c.text,
    pictureAsset: c.picture == null ? null : pictureAsset(c.picture!),
    right: _right && c == widget.step.answer,
    tried: _tried.contains(c),
    active: c == _reading,
    fontSize: widget.step.choices.any((c) => c.text.length > 14) ? 26 : 34,
    onTap: () => _choose(c),
  );

  @override
  Widget build(BuildContext context) {
    final choices = widget.step.choices;
    return Column(
      children: [
        PipSays(_script.text, who: _script.who, onTap: _ask),
        if (_script.picture != null) _Scene(_script.picture!) else const SizedBox(height: 10),
        if (choices.first.picture != null)
          for (final c in choices)
            Expanded(
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _card(c)),
            )
        else if (choices.length == 2)
          SizedBox(
            height: 110,
            child: Row(
              children: [
                for (final c in choices)
                  Expanded(
                    child: Padding(padding: const EdgeInsets.all(6), child: _card(c)),
                  ),
              ],
            ),
          )
        else
          for (final c in choices)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: SizedBox(height: 72, child: _card(c)),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------ speak

enum _Mic { waiting, listening, playing, done, unavailable }

/// The child says a line and hears it back, followed by Pip saying it.
/// Nothing is marked right or wrong: trying out loud is the goal.
class SpeakStepView extends StatefulWidget {
  const SpeakStepView(this.step, this.voice, this.recorder, this.onDone, {super.key});
  final SpeakStep step;
  final LearnVoice voice;
  final LearnRecorder recorder;
  final VoidCallback onDone;

  @override
  State<SpeakStepView> createState() => _SpeakStepViewState();
}

class _SpeakStepViewState extends State<SpeakStepView> {
  _Mic _mic = _Mic.waiting;
  double _level = 0;
  int _silent = 0;
  late bool _showLine = !_script.recall;

  ScriptStep get _script => widget.step.script;

  @override
  void initState() {
    super.initState();
    _prompt();
  }

  @override
  void dispose() {
    widget.recorder.discard();
    super.dispose();
  }

  Future<void> _prompt() => widget.voice.say([
    if (_script.cue != null) _script.voiced(_script.cue!),
    if (_showLine) _script.text,
    _script.tip ?? Say.yourTurn,
  ]);

  Future<void> _tapMic() async {
    if (_mic == _Mic.listening) return widget.recorder.finish();
    if (_mic == _Mic.playing) return;
    setState(() => _mic = _Mic.playing);
    await widget.voice.stop();
    if (!await widget.recorder.ready()) {
      if (mounted) setState(() => _mic = _Mic.unavailable);
      return;
    }
    if (!mounted) return;
    setState(() => _mic = _Mic.listening);
    String? file;
    try {
      file = await widget.recorder.listen(
        onLevel: (v) {
          if (mounted) setState(() => _level = v);
        },
      );
    } catch (_) {
      if (mounted) setState(() => _mic = _Mic.unavailable);
      return;
    }
    if (!mounted) return;
    if (file == null) {
      setState(() {
        _mic = _Mic.waiting;
        _silent++;
      });
      await widget.voice.say([Say.cannotHear]);
      return;
    }
    setState(() => _mic = _Mic.playing);
    await widget.voice.playBack(file);
    if (!mounted) return;
    setState(() {
      _mic = _Mic.done;
      _showLine = true;
    });
    // With a tip the child says something of their own, so there is no model.
    await widget.voice.say([if (_script.tip == null) _script.text, Say.goodTalking]);
  }

  @override
  Widget build(BuildContext context) {
    final listening = _mic == _Mic.listening;
    // Always a way on: after talking, after two quiet tries, or with no microphone.
    final canGoOn = _mic == _Mic.done || _mic == _Mic.unavailable || (_silent >= 2 && _mic == _Mic.waiting);
    return Column(
      children: [
        PipSays(_script.cue ?? _script.tip ?? Say.yourTurn, who: _script.who, onTap: _prompt),
        _Scene(_script.picture!),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 84),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
          child: _showLine
              ? Column(
                  children: [
                    Text(
                      _script.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w700),
                    ),
                    if (_script.tip != null)
                      Text(_script.tip!, style: const TextStyle(fontSize: 20, color: LearnColors.softInk)),
                  ],
                )
              : TextButton.icon(
                  key: const ValueKey('help'),
                  onPressed: () {
                    setState(() => _showLine = true);
                    widget.voice.say([_script.text]);
                  },
                  icon: const Icon(Icons.lightbulb_rounded, size: 34, color: LearnColors.star),
                  label: Text(
                    _script.tip ?? 'Help me',
                    style: const TextStyle(fontSize: 26, color: LearnColors.ink, fontWeight: FontWeight.w600),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        if (_mic == _Mic.unavailable)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Say it out loud!',
              key: ValueKey('no_mic'),
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
            ),
          ),
        Row(
          children: [
            if (_mic != _Mic.unavailable)
              Expanded(
                child: Pulse(
                  on: _mic == _Mic.waiting,
                  child: BigButton(
                    key: const ValueKey('mic'),
                    semanticLabel: listening ? 'Stop talking' : 'Tap and talk',
                    onTap: _tapMic,
                    color: listening ? const Color(0xFFE5383B) : const Color(0xFF3A86FF),
                    child: SizedBox(
                      height: 56,
                      child: listening
                          ? _LevelBars(_level)
                          : Icon(
                              _mic == _Mic.playing ? Icons.hearing_rounded : Icons.mic_rounded,
                              size: 52,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ),
              ),
            if (canGoOn) ...[
              if (_mic != _Mic.unavailable) const SizedBox(width: 12),
              Expanded(child: NextArrow(onTap: widget.onDone)),
            ],
          ],
        ),
      ],
    );
  }
}

/// Moves with the child's voice, so they can see that they are heard.
class _LevelBars extends StatelessWidget {
  const _LevelBars(this.level);
  final double level;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final share in const [.5, .8, 1.0, .8, .5])
        AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: 10,
          height: 10 + 44 * level * share,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5)),
        ),
    ],
  );
}
