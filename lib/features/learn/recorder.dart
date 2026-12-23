import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records the child for speaking practice. The recording never leaves the
/// device and [discard] deletes it.
abstract class LearnRecorder {
  /// Asks for the microphone if needed. False when it cannot be used.
  Future<bool> ready();

  /// Listens until the child stops talking, [finish] is called, or time is up.
  /// Returns the file, or null if nobody spoke. [onLevel] gets 0 to 1.
  Future<String?> listen({required void Function(double level) onLevel});
  Future<void> finish();
  Future<void> discard();
}

/// Decides from loudness (in decibels) whether someone spoke and has finished.
///
/// Rooms and phones differ, so speech means clearly louder than the quietest
/// moment heard so far, not louder than a fixed level.
class SpeechWatcher {
  static const _aboveQuiet = 12.0;
  static const _faintest = -45.0;
  static const _pause = Duration(milliseconds: 1300);

  final _levels = <(Duration, double)>[];

  void add(Duration time, double decibels) {
    if (decibels.isFinite) _levels.add((time, decibels));
  }

  Iterable<Duration> get _loud {
    final quiet = _levels.fold(0.0, (q, l) => min(q, l.$2));
    return _levels.where((l) => l.$2 > quiet + _aboveQuiet && l.$2 > _faintest).map((l) => l.$1);
  }

  /// At least three loud moments: a tap or a bump is not talking.
  bool get spoke => _loud.length >= 3;

  bool get finished => spoke && _levels.last.$1 - _loud.last >= _pause;
}

class DeviceRecorder implements LearnRecorder {
  static const _longest = Duration(seconds: 9);

  /// Plain sound at the rate the speech check needs.
  static const _format = RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1);

  final _recorder = AudioRecorder();
  Completer<void>? _done;
  String? _path;

  @override
  Future<bool> ready() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> listen({required void Function(double level) onLevel}) async {
    final done = _done = Completer<void>();
    final watcher = SpeechWatcher();
    final clock = Stopwatch()..start();
    StreamSubscription<Amplitude>? levels;
    String? file;
    try {
      _path ??= '${(await getTemporaryDirectory()).path}/my_voice.wav';
      await _recorder.start(_format, path: _path!);
      levels = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
        watcher.add(clock.elapsed, a.current);
        onLevel(((a.current + 50) / 50).clamp(0.0, 1.0));
        if (watcher.finished && !done.isCompleted) done.complete();
      });
      await done.future.timeout(_longest, onTimeout: () {});
    } finally {
      await levels?.cancel();
      file = await _recorder.stop();
    }
    return watcher.spoke ? file : null;
  }

  @override
  Future<void> finish() async {
    if (!(_done?.isCompleted ?? true)) _done!.complete();
  }

  @override
  Future<void> discard() async {
    await finish();
    try {
      if (_path != null) {
        final file = File(_path!);
        if (file.existsSync()) await file.delete();
      }
    } catch (_) {}
  }
}
