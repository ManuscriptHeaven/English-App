import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english_adventure/features/learn/content.dart';
import 'package:kids_english_adventure/features/learn/lesson_plan.dart';
import 'package:kids_english_adventure/features/learn/lesson_screen.dart';
import 'package:kids_english_adventure/features/learn/progress.dart';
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
  void effect(Effect effect) {}
  @override
  Future<void> stop() async {}
}

bool hasClip(String line) => File('assets/learn/voice/${audioSlug(line)}.mp3').existsSync();

void main() {
  final content = LearnContent.fromJson(
    jsonDecode(File('assets/learn/content.json').readAsStringSync()) as Map<String, dynamic>,
  );
  final words = [for (final l in content.path) ...l.words];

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
    expect(missing, isEmpty);
    expect(words.map((w) => w.id).toSet().length, words.length);
    expect(words.where((w) => w.isLetter).map((w) => w.word).join(), 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  });

  test('plans always contain the answer, without repeats, and scramble sentences', () {
    for (var seed = 0; seed < 30; seed++) {
      for (final lesson in content.path) {
        final steps = planLesson(lesson, finished: content.path, random: Random(seed));
        expect(steps.whereType<LearnStep>().map((s) => s.word), lesson.words);
        for (final s in steps) {
          final choices = switch (s) {
            ListenStep s => s.choices,
            ReadStep s => s.choices,
            _ => null,
          };
          if (choices != null) {
            expect(choices.where((c) => c == s.word).length, 1);
            expect(choices.map((c) => c.picture).toSet().length, choices.length);
            expect(choices.length, greaterThan(1));
          }
          if (s is SentenceStep) {
            expect(s.tiles, isNot(s.answer));
            expect([...s.tiles]..sort(), [...s.answer]..sort());
          }
        }
      }
    }
  });

  test('next goes through every lesson before repeating, and progress is saved', () async {
    final progress = await LearnProgress.load();
    final seen = <String>{};
    for (var i = 0; i < content.path.length; i++) {
      final next = progress.next(content.path);
      expect(seen.add(next.id), isTrue);
      await progress.finish(next);
    }
    expect(progress.next(content.path), content.path.first);
    final reloaded = await LearnProgress.load();
    expect(reloaded.stars, content.path.length);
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

  Future<(LearnProgress, SilentVoice)> start(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final progress = await LearnProgress.load();
    final voice = SilentVoice();
    await tester.pumpWidget(KidsEnglishAdventureApp(content: content, progress: progress, voice: voice));
    await settle(tester);
    return (progress, voice);
  }

  /// Plays the lesson on screen like a child would, with wrong taps along the way.
  Future<void> playLesson(WidgetTester tester) async {
    final lesson = tester.widget<LessonScreen>(find.byType(LessonScreen)).lesson;
    for (var guard = 0; guard < 40 && find.byKey(const ValueKey('done')).evaluate().isEmpty; guard++) {
      if (find.byKey(const ValueKey('next')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('next')));
      } else if (find.byKey(const ValueKey('tile_0')).evaluate().isNotEmpty) {
        // Trying every tile again and again must always finish the sentence.
        for (var round = 0; round < 5; round++) {
          for (var i = 0; i < 5; i++) {
            final tile = find.byKey(ValueKey('tile_$i'));
            if (tile.evaluate().length == 1) await tester.tap(tile, warnIfMissed: false);
            await tester.pump();
          }
        }
      } else {
        final answers = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('answer_'),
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
      for (var i = 0; i < content.path.length; i++) {
        await playLesson(tester);
        expect(progress.stars, i + 1);
        await tester.tap(find.byKey(const ValueKey('play_next')));
        await settle(tester);
      }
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
    await progress.finish(content.path.first);
    await tester.tap(find.text('Parents'));
    await settle(tester);
    final sum = tester.widget<Text>(find.textContaining('×')).data!;
    final n = RegExp(r'\d+').allMatches(sum).map((m) => int.parse(m[0]!)).toList();
    await tester.tap(find.byKey(ValueKey('gate_${n[0] * n[1]}')));
    await settle(tester);
    expect(find.textContaining('1 of ${content.path.length} lessons done'), findsOneWidget);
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
}
