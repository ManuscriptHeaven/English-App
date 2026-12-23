import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english_adventure/features/learn/content.dart';
import 'package:kids_english_adventure/features/learn/lesson_plan.dart';
import 'package:kids_english_adventure/features/learn/lesson_screen.dart';
import 'package:kids_english_adventure/features/learn/progress.dart';
import 'package:kids_english_adventure/features/learn/recorder.dart';
import 'package:kids_english_adventure/features/learn/voice.dart';
import 'package:kids_english_adventure/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Finishes instantly and remembers every line, so tests can check that each
/// one has a recording.
class SilentVoice implements LearnVoice {
  final said = <String>[];
  @override
  Future<void> say(List<String> lines) async => said.addAll(lines);
  @override
  Future<void> playBack(String path) async => said.add(playedBack);
  @override
  void effect(Effect effect) {}
  @override
  Future<void> stop() async {}
}

const playedBack = '(the child)';

/// Answers each request to listen with the next entry of [takes]:
/// true for speech, false for silence. Speech once the list is used up.
class FakeRecorder implements LearnRecorder {
  FakeRecorder({this.allowed = true, List<bool> takes = const []}) : takes = [...takes];
  final bool allowed;
  final List<bool> takes;
  int discarded = 0;
  @override
  Future<bool> ready() async => allowed;
  @override
  Future<String?> listen({required void Function(double level) onLevel}) async =>
      takes.isEmpty || takes.removeAt(0) ? 'voice.m4a' : null;
  @override
  Future<void> finish() async {}
  @override
  Future<void> discard() async => discarded++;
}

bool hasClip(String line) =>
    line == playedBack || File('assets/learn/voice/${audioSlug(line)}.mp3').existsSync();

void main() {
  final content = LearnContent.fromJson(
    jsonDecode(File('assets/learn/content.json').readAsStringSync()) as Map<String, dynamic>,
  );
  final words = [for (final l in content.path(1)) ...l.words];

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every word has its picture and all its recordings', () {
    final missing = <String>[];
    for (final line in Say.all) {
      if (!hasClip(line)) missing.add(line);
    }
    for (final t in content.topics) {
      if (!File(t.pictureAsset).existsSync()) missing.add(t.pictureAsset);
    }
    for (final w in words) {
      if (!File(w.pictureAsset).existsSync()) missing.add(w.pictureAsset);
      for (final line in [
        w.word,
        w.sentence,
        w.ask,
        ?w.example,
        if (!w.isLetter) ...sentenceWords(w.sentence),
      ]) {
        if (!hasClip(line)) missing.add(line);
      }
    }
    for (final lesson in content.path(2)) {
      for (final s in lesson.script) {
        for (final p in [s.picture, s.who, for (final c in s.choices) c.picture]) {
          if (p != null && !File(pictureAsset(p)).existsSync()) missing.add(p);
        }
        missing.addAll(s.lines.where((l) => !hasClip(l)));
      }
    }
    expect(missing, isEmpty);
    expect(words.map((w) => w.id).toSet().length, words.length);
    expect(words.where((w) => w.isLetter).map((w) => w.word).join(), 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  });

  test('plans always contain the answer, without repeats, and scramble sentences', () {
    for (var seed = 0; seed < 30; seed++) {
      for (final lesson in content.path(1)) {
        final steps = planLesson(lesson, finished: content.path(1), random: Random(seed));
        expect(steps.whereType<LearnStep>().map((s) => s.word), lesson.words);
        for (final s in steps) {
          final (word, choices) = switch (s) {
            ListenStep s => (s.word, s.choices),
            ReadStep s => (s.word, s.choices),
            _ => (null, null),
          };
          if (choices != null) {
            expect(choices.where((c) => c == word).length, 1);
            expect(choices.map((c) => c.picture).toSet().length, choices.length);
            expect(choices.length, greaterThan(1));
          }
          if (s is TilesStep) {
            expect(s.tiles, isNot(s.answer));
            expect([...s.tiles]..sort(), [...s.answer]..sort());
          }
        }
      }
    }
  });

  test('level 2 plans keep every step and can always be answered', () {
    expect(content.path(2).toSet().length, content.topicsIn(2).expand((t) => t.lessons).length);
    for (var seed = 0; seed < 30; seed++) {
      for (final lesson in content.path(2)) {
        final steps = planLesson(lesson, random: Random(seed));
        expect(steps.length, lesson.script.length);
        expect(
          steps.whereType<SpeakStep>(),
          lesson.topic.id == 'riddles' || lesson.topic.id == 'spell' ? isEmpty : isNotEmpty,
        );
        for (final s in steps) {
          if (s is AskStep) {
            expect(s.choices, contains(s.answer));
            expect(s.choices.map((c) => c.text).toSet().length, s.choices.length, reason: s.script.text);
            expect(s.choices.map((c) => c.picture ?? c.text).toSet().length, s.choices.length);
          }
          if (s is TilesStep) {
            final left = [...s.tiles];
            expect(s.answer.every(left.remove), isTrue);
          }
        }
      }
    }
  });

  group('speech watcher', () {
    SpeechWatcher hear(List<double> levels) {
      final w = SpeechWatcher();
      for (var i = 0; i < levels.length; i++) {
        w.add(Duration(milliseconds: 100 * i), levels[i]);
      }
      return w;
    }

    List<double> of(double level, int count) => List.filled(count, level);

    test('waits for the pause after talking, also when the child starts at once', () {
      expect(hear([...of(-55, 5), ...of(-20, 8), ...of(-55, 5)]).finished, isFalse);
      expect(hear([...of(-55, 5), ...of(-20, 8), ...of(-55, 14)]).finished, isTrue);
      expect(hear([...of(-20, 8), ...of(-55, 14)]).finished, isTrue);
    });
    test('works in a noisy room', () {
      expect(hear([...of(-38, 5), ...of(-15, 8), ...of(-38, 14)]).finished, isTrue);
    });
    test('silence, steady noise and a single bump are not talking', () {
      expect(hear(of(-60, 90)).spoke, isFalse);
      expect(hear(of(-25, 90)).spoke, isFalse);
      expect(hear([...of(-60, 20), -10, ...of(-60, 20)]).spoke, isFalse);
      expect(hear([double.negativeInfinity, ...of(-60, 9)]).spoke, isFalse);
    });
  });

  test('next goes through every lesson before repeating, and progress is saved', () async {
    final progress = await LearnProgress.load();
    final seen = <String>{};
    for (var i = 0; i < content.path(1).length; i++) {
      final next = progress.next(content.path(1));
      expect(seen.add(next.id), isTrue);
      await progress.finish(next);
    }
    expect(progress.next(content.path(1)), content.path(1).first);
    progress.level = 2;
    final reloaded = await LearnProgress.load();
    expect(reloaded.stars, content.path(1).length);
    expect(reloaded.level, 2);
    await reloaded.reset();
    expect((await LearnProgress.load()).stars, 0);
  });

  test('damaged saved progress starts fresh instead of crashing', () async {
    SharedPreferences.setMockInitialValues({'learn_progress_v1': 'oops'});
    expect((await LearnProgress.load()).stars, 0);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<(LearnProgress, SilentVoice)> start(WidgetTester tester, Size size, {FakeRecorder? recorder}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final progress = await LearnProgress.load();
    final voice = SilentVoice();
    await tester.pumpWidget(
      KidsEnglishAdventureApp(
        content: content,
        progress: progress,
        voice: voice,
        recorder: recorder ?? FakeRecorder(),
      ),
    );
    await settle(tester);
    return (progress, voice);
  }

  /// Plays the lesson on screen like a child would, with wrong taps along the way.
  Future<void> playLesson(WidgetTester tester) async {
    final lesson = tester.widget<LessonScreen>(find.byType(LessonScreen)).lesson;
    for (var guard = 0; guard < 60 && find.byKey(const ValueKey('done')).evaluate().isEmpty; guard++) {
      if (find.byKey(const ValueKey('next')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('next')));
      } else if (find.byKey(const ValueKey('mic')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('mic')));
      } else if (find.byKey(const ValueKey('tile_0')).evaluate().isNotEmpty) {
        // Trying every tile again and again must always finish the sentence.
        for (var round = 0; round < 8; round++) {
          for (var i = 0; i < 9; i++) {
            final tile = find.byKey(ValueKey('tile_$i'));
            if (tile.evaluate().length == 1) await tester.tap(tile, warnIfMissed: false);
            await tester.pump();
          }
        }
      } else {
        final answers = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(RegExp('answer_|choice_')),
        );
        for (final key in answers.evaluate().map((e) => e.widget.key!).toList().reversed) {
          // Two or none: the right answer was tapped and the next step is coming in.
          if (find.byKey(key).evaluate().length != 1) break;
          await tester.tap(find.byKey(key), warnIfMissed: false);
          await tester.pump();
        }
      }
      await settle(tester);
    }
    expect(find.byKey(const ValueKey('done')), findsOneWidget, reason: lesson.id);
  }

  // The smallest phone, a common phone, and a tablet. Any overflow fails the test.
  for (final size in const [Size(320, 568), Size(360, 760), Size(800, 1280)]) {
    testWidgets('a child can play every lesson at ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      final (progress, voice) = await start(tester, size);
      await tester.tap(find.byKey(const ValueKey('play')));
      await settle(tester);
      for (var i = 0; i < content.allLessons.length; i++) {
        await playLesson(tester);
        expect(progress.stars, i + 1);
        await tester.tap(find.byKey(const ValueKey('play_next')));
        await settle(tester);
      }
      expect(progress.finished(content).length, content.allLessons.length);
      expect(progress.level, 2);
      expect(voice.said.where((l) => !hasClip(l)), isEmpty);
      await tester.tap(find.byKey(const ValueKey('home')));
      await settle(tester);
      expect(find.byKey(const ValueKey('play')), findsOneWidget);
    });
  }

  testWidgets('a topic card opens a lesson of that topic', (tester) async {
    await start(tester, const Size(360, 760));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('topic_animals')), 200);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('topic_animals')));
    await settle(tester);
    expect(tester.widget<LessonScreen>(find.byType(LessonScreen)).lesson.topic.id, 'animals');
  });

  testWidgets('parents page needs the sum and can reset progress', (tester) async {
    final (progress, _) = await start(tester, const Size(360, 760));
    await progress.finish(content.path(1).first);
    await tester.tap(find.text('Parents'));
    await settle(tester);
    final sum = tester.widget<Text>(find.textContaining('×')).data!;
    final n = RegExp(r'\d+').allMatches(sum).map((m) => int.parse(m[0]!)).toList();
    await tester.tap(find.byKey(ValueKey('gate_${n[0] * n[1]}')));
    await settle(tester);
    expect(find.textContaining('1 of ${content.allLessons.length} lessons done'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Start again from the beginning'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    await tester.tap(find.text('Start again from the beginning'));
    await settle(tester);
    await tester.tap(find.text('Start again'));
    await settle(tester);
    expect(progress.stars, 0);
  });

  Future<void> openFirstTalk(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('level_2')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('play')));
    await settle(tester);
    final step = tester.widget<LessonScreen>(find.byType(LessonScreen)).lesson.script.first;
    await tester.tap(find.text(step.choices.first.text));
    await settle(tester);
  }

  testWidgets('the child hears themselves, then Pip, and the recording is deleted', (tester) async {
    final recorder = FakeRecorder();
    final (_, voice) = await start(tester, const Size(360, 760), recorder: recorder);
    await openFirstTalk(tester);
    expect(find.byKey(const ValueKey('next')), findsNothing);
    voice.said.clear();
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(voice.said, [playedBack, 'My name is Pip.', Say.goodTalking]);
    expect(recorder.discarded, 0);
    await tester.tap(find.byKey(const ValueKey('next')));
    await settle(tester);
    expect(recorder.discarded, 1);
  });

  testWidgets('a quiet child is asked again and is never stuck', (tester) async {
    final (_, voice) = await start(
      tester,
      const Size(360, 760),
      recorder: FakeRecorder(takes: [false, false]),
    );
    await openFirstTalk(tester);
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(voice.said.last, Say.cannotHear);
    expect(find.byKey(const ValueKey('next')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(find.byKey(const ValueKey('next')), findsOneWidget);
  });

  testWidgets('without a microphone the lesson still goes on', (tester) async {
    await start(tester, const Size(360, 760), recorder: FakeRecorder(allowed: false));
    await openFirstTalk(tester);
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(find.byKey(const ValueKey('no_mic')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('next')));
    await settle(tester);
    expect(find.byKey(const ValueKey('no_mic')), findsNothing);
  });
}
