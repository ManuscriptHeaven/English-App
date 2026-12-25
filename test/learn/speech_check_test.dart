import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english_adventure/features/learn/content.dart';
import 'package:kids_english_adventure/features/learn/device_ear.dart';
import 'package:kids_english_adventure/features/learn/speech_check.dart';

void main() {
  bool good(String line, String said, {bool own = false}) => checkSpeech(line, said, ownWords: own)!.good;

  test('a good try counts, also with an accent or when the phone mishears a little', () {
    // What the speech model really understood from test voices.
    for (final (line, said) in [
      ('A banana is yellow.', 'The Biennah is yellow.'),
      ('The cat is under the chair.', 'The tart is under the chair.'),
      ('She is playing with a ball.', 'And she is playing with a bar.'),
      ('There are three mice.', "They're a free mice."),
      ('I want an egg, please.', 'I want an egg please'),
      ('Yes, please.', 'And yes please'),
      ('I have 2 cats.', 'I have two cats'),
      ("It's a ball.", 'It is a ball'),
      ('She is a doctor.', "She's a doctor"),
    ]) {
      expect(good(line, said), isTrue, reason: '$line / $said');
    }
  });

  test('silence, another sentence or one word of many is not enough', () {
    for (final (line, said) in [
      ('I want an egg, please.', ''),
      ('I want an egg, please.', '...'),
      ('I want an egg, please.', 'please'),
      ('Good morning, teacher.', 'The cat is black'),
      ('My name is Pip.', 'banana'),
      ('She is playing with a ball.', 'Yes, I am ready'),
    ]) {
      expect(good(line, said), isFalse, reason: '$line / $said');
    }
  });

  test('a missed word is pointed out', () {
    expect(checkSpeech('I want an egg, please.', 'I want please')!.heard, [true, true, false, false, true]);
  });

  test('children use their own name and age', () {
    expect(good('My name is Pip.', 'My name is Muhammad Ali', own: true), isTrue);
    expect(good('My name is Pip.', 'My name is', own: true), isTrue);
    expect(good('I am six years old.', "I'm 5.", own: true), isTrue);
    expect(good('I am six years old.', 'I am five years old', own: true), isTrue);
    expect(good('My name is Pip.', 'banana', own: true), isFalse);
  });

  test('every line in the app passes when said exactly', () {
    final content = LearnContent.fromJson(
      jsonDecode(File('assets/learn/content.json').readAsStringSync()) as Map<String, dynamic>,
    );
    final lines = [
      for (final l in content.path(2))
        for (final s in l.script)
          if (s.type == ScriptType.speak) (s.text, s.tip != null),
      for (final d in content.together)
        for (final line in d.lines) (line, false),
    ];
    for (final (line, own) in lines) {
      final result = checkSpeech(line, line, ownWords: own);
      if (result == null) continue; // only Arabic words
      expect(result.heard, everyElement(isTrue), reason: line);
      expect(result.good, isTrue, reason: line);
      expect(result.heard.length, line.split(' ').length);
    }
  });

  test('Arabic words are never marked as wrong', () {
    expect(checkSpeech('Assalamu alaikum!', 'a salad'), isNull);
    expect(checkSpeech('Eid Mubarak, my friend!', 'eat a barrack my friend')!.heard, everyElement(isTrue));
    expect(good('I say Bismillah before I eat.', 'I say this mail before I eat'), isTrue);
    expect(good('I say Bismillah before I eat.', 'banana'), isFalse);
    // Every Arabic word the voice knows is known here too.
    final builder = File('tool/build_learning_assets.py').readAsStringSync();
    final list = builder.substring(builder.indexOf('ARABIC = dict('), builder.indexOf('def sounds'));
    final words = RegExp(r'(\w+)="').allMatches(list).map((m) => m[1]!).toList();
    expect(words.length, greaterThan(10));
    expect(words.where((w) => checkSpeech(w, '') != null), isEmpty);
  });

  test('the bundled speech model understands child-like voices', () async {
    // The same worker as on the phone, with the desktop library from its package.
    final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
    final package = (config['packages'] as List).firstWhere((p) => p['name'] == 'sherpa_onnx_linux') as Map;
    final libraryDir = '${Uri.parse(package['rootUri'] as String).toFilePath()}/linux/x64';
    final worker = await startEarWorker('assets/speech', libraryDir: libraryDir);
    expect(worker, isNotNull);
    const lines = {
      'good_morning_teacher': 'Good morning, teacher.',
      'i_want_an_egg_please': 'I want an egg, please.',
      'yes_i_am_ready': 'Yes, I am ready.',
      'my_name_is_pip': 'My name is Pip.',
    };
    for (final MapEntry(key: file, value: line) in lines.entries) {
      final answer = ReceivePort();
      worker!.send(('test/learn/voices/$file.wav', answer.sendPort));
      final said = await answer.first as String;
      expect(good(line, said), isTrue, reason: '$line / $said');
      const other = 'She is playing with a ball.';
      expect(good(other, said), isFalse, reason: '$other / $said');
    }
    final missing = ReceivePort();
    worker!.send(('no_such_file.wav', missing.sendPort));
    expect(await missing.first, isNull, reason: 'no recording, no verdict');
  }, skip: !Platform.isLinux);
}
