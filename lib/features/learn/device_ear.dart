import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'ear.dart';

/// Understands speech on the phone itself with the bundled Moonshine model.
/// Nothing is sent anywhere, and it works without internet.
class DeviceEar implements LearnEar {
  static const files = ['encoder_model.ort', 'decoder_model_merged.ort', 'tokens.txt'];
  static const _patience = Duration(seconds: 12);

  /// Change this when the model files change, so phones unpack the new ones.
  static const _folder = 'speech_model_1';

  Future<SendPort?>? _worker;

  @override
  void wake() => _worker ??= _start();

  @override
  Future<String?> hear(String path) async {
    try {
      wake();
      final worker = await _worker!.timeout(_patience);
      if (worker == null) return null;
      final answer = ReceivePort();
      try {
        worker.send((path, answer.sendPort));
        return await answer.first.timeout(_patience) as String?;
      } finally {
        answer.close();
      }
    } catch (_) {
      // Too slow or not supported: the lesson goes on without the check.
      return null;
    }
  }

  static Future<SendPort?> _start() async {
    try {
      return await startEarWorker(await _unpack());
    } catch (_) {
      return null;
    }
  }

  /// The model has to be a real file, so it is copied out of the app once.
  static Future<String> _unpack() async {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/$_folder');
    await dir.create(recursive: true);
    for (final name in files) {
      final file = File('${dir.path}/$name');
      if (file.existsSync()) continue;
      final data = await rootBundle.load('assets/speech/$name');
      // Renamed only when complete, so a copy cut short is never used.
      final part = File('${file.path}.part');
      await part.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
      await part.rename(file.path);
    }
    return dir.path;
  }
}

/// Starts the recogniser on its own thread, so animations stay smooth. Send it
/// a recording's path with a port for the answer. Null if it can not start.
Future<SendPort?> startEarWorker(String modelDir, {String? libraryDir}) async {
  final ready = ReceivePort();
  try {
    await Isolate.spawn(_work, (modelDir, libraryDir, ready.sendPort));
    return await ready.first as SendPort?;
  } finally {
    ready.close();
  }
}

void _work((String, String?, SendPort) start) {
  final (dir, libraryDir, ready) = start;
  final sherpa.OfflineRecognizer recognizer;
  try {
    sherpa.initBindings(libraryDir);
    recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          moonshine: sherpa.OfflineMoonshineModelConfig(
            encoder: '$dir/${DeviceEar.files[0]}',
            mergedDecoder: '$dir/${DeviceEar.files[1]}',
          ),
          tokens: '$dir/${DeviceEar.files[2]}',
          numThreads: 2,
          debug: false,
        ),
      ),
    );
  } catch (_) {
    ready.send(null);
    return;
  }
  final jobs = ReceivePort();
  ready.send(jobs.sendPort);
  jobs.listen((job) {
    final (path, answer) = job as (String, SendPort);
    String? text;
    try {
      final wave = sherpa.readWave(path);
      if (wave.samples.isNotEmpty) {
        final stream = recognizer.createStream();
        try {
          stream.acceptWaveform(samples: _louder(wave.samples), sampleRate: wave.sampleRate);
          recognizer.decode(stream);
          text = recognizer.getResult(stream).text;
        } finally {
          stream.free();
        }
      }
    } catch (_) {
      // No answer means no check for this recording.
    }
    answer.send(text);
  });
}

/// Brings a quiet child up to a normal speaking level.
Float32List _louder(Float32List samples) {
  final peak = samples.fold(0.0, (p, s) => max(p, s.abs()));
  if (peak < 0.001) return samples;
  final gain = min(0.5 / peak, 20.0);
  return Float32List.fromList([for (final s in samples) s * gain]);
}
