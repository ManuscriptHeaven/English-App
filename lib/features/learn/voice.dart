import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'content.dart';

enum Effect { correct, tryAgain, star }

/// Plays Pip's recorded voice. Everything is bundled, so it works offline and
/// sounds the same on every phone.
abstract class LearnVoice {
  /// Says each line in turn. Starting a new call stops the one before it.
  /// Completes when the last line ends or when it is interrupted.
  Future<void> say(List<String> lines);

  /// Plays a recording the child just made. Behaves like [say].
  Future<void> playBack(String path);
  void effect(Effect effect);
  Future<void> stop();
}

class RecordedVoice implements LearnVoice {
  RecordedVoice({required this.effectsOn}) {
    AudioPlayer.global
        .setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build())
        .ignore();
    _voice.setReleaseMode(ReleaseMode.stop).ignore();
  }

  final bool Function() effectsOn;
  final _voice = AudioPlayer(playerId: 'pip');
  final _effects = AudioPlayer(playerId: 'effects');
  int _turn = 0;
  Completer<void>? _interrupted;

  @override
  Future<void> say(List<String> lines) =>
      _play([for (final line in lines) AssetSource('learn/voice/${audioSlug(line)}.mp3')]);

  @override
  Future<void> playBack(String path) => _play([DeviceFileSource(path)]);

  Future<void> _play(List<Source> sources) async {
    final turn = ++_turn;
    if (!(_interrupted?.isCompleted ?? true)) _interrupted!.complete();
    final interrupted = _interrupted = Completer<void>();
    for (final source in sources) {
      if (turn != _turn) return;
      try {
        final ended = _voice.onPlayerComplete.first;
        await _voice.play(source);
        // The time limit keeps a lesson moving if a phone never reports the end.
        await Future.any([ended, interrupted.future]).timeout(const Duration(seconds: 12));
        if (turn == _turn) await Future<void>.delayed(const Duration(milliseconds: 250));
      } catch (_) {
        // A sound problem must never block the lesson.
      }
    }
  }

  @override
  void effect(Effect effect) {
    if (!effectsOn()) return;
    final file = switch (effect) {
      Effect.correct => 'correct',
      Effect.tryAgain => 'try_again',
      Effect.star => 'star',
    };
    _effects.play(AssetSource('learn/effects/$file.mp3'), volume: 0.5).ignore();
  }

  @override
  Future<void> stop() async {
    _turn++;
    if (!(_interrupted?.isCompleted ?? true)) _interrupted!.complete();
    _interrupted = null;
    try {
      await _voice.stop();
    } catch (_) {}
  }
}
