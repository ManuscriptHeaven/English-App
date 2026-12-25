import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english_adventure/features/learn/app.dart';
import 'package:kids_english_adventure/features/learn/content.dart';
import 'package:kids_english_adventure/features/learn/ear.dart';
import 'package:kids_english_adventure/features/learn/lesson_plan.dart';
import 'package:kids_english_adventure/features/learn/lesson_screen.dart';
import 'package:kids_english_adventure/features/learn/progress.dart';
import 'package:kids_english_adventure/features/learn/recorder.dart';
import 'package:kids_english_adventure/features/learn/report_screen.dart';
import 'package:kids_english_adventure/features/learn/script_views.dart';
import 'package:kids_english_adventure/features/learn/together_screens.dart';
import 'package:kids_english_adventure/features/learn/voice.dart';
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
      takes.isEmpty || takes.removeAt(0) ? 'voice.wav' : null;
  @override
  Future<void> finish() async {}
  @override
  Future<void> discard() async => discarded++;
}

/// Understands each recording as the next entry of [hears], then as [always].
/// Null means that this phone can not check speech.
class FakeEar implements LearnEar {
  FakeEar({this.always, List<String> hears = const []}) : hears = [...hears];
  final String? always;
  final List<String> hears;
  @override
  void wake() {}
  @override
  Future<String?> hear(String path) async => hears.isEmpty ? always : hears.removeAt(0);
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
    for (final d in content.together) {
      expect(d.parts.length, 2);
      expect(d.lines.length.isEven, isTrue, reason: 'both say the same number of lines');
      if (!File(pictureAsset(d.picture)).existsSync()) missing.add(d.picture);
      missing.addAll(d.lines.where((l) => !hasClip(l)));
    }
    if (!File(pictureAsset(TalkPlayer.grownUp.picture)).existsSync()) missing.add('grown-up');
    expect(missing, isEmpty);
    expect(words.map((w) => w.id).toSet().length, words.length);
    expect(words.where((w) => w.isLetter).map((w) => w.word).join(), 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  });

  test('plans always contain the answer, without repeats, and scramble sentences', () {
    for (var seed = 0; seed < 30; seed++) {
      for (final lesson in content.path(1)) {
        final steps = planLesson(lesson, finished: content.allLessons, random: Random(seed));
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
    await progress.addChild('Ali', 'lion');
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
    await reloaded.reset(reloaded.child);
    expect((await LearnProgress.load()).stars, 0);
  });

  test('damaged saved progress starts fresh instead of crashing', () async {
    for (final bad in ['oops', '[]', '{"children": 3}', '{"children": [{"id": 1}]}']) {
      SharedPreferences.setMockInitialValues({'learn_progress_v1': 'oops', 'learn_children_v1': bad});
      final progress = await LearnProgress.load();
      expect(progress.hasChildren, isFalse, reason: bad);
      await progress.addChild('Ali', 'lion');
      expect(progress.stars, 0);
    }
  });

  test('stars from the version without names go to the first child only', () async {
    SharedPreferences.setMockInitialValues({
      'learn_progress_v1': '{"animals_1":2,"talk_1":1}',
      'learn_level': 2,
    });
    final progress = await LearnProgress.load();
    expect(progress.hasChildren, isFalse);
    expect(progress.waitingStars, 3);
    await progress.addChild('Ali', 'lion');
    expect((progress.stars, progress.level), (3, 2));
    await progress.addChild('Sara', 'cat');
    expect((progress.stars, progress.level), (0, 1));
    final reloaded = await LearnProgress.load();
    expect([for (final c in reloaded.children) (c.name, c.stars)], [('Ali', 3), ('Sara', 0)]);
    expect(reloaded.child.name, 'Sara');
  });

  test('every child has their own stars, level, plan and speaking', () async {
    final progress = await LearnProgress.load();
    await progress.addChild('Ali', 'lion');
    await progress.addChild('Sara', 'cat');
    final [ali, sara] = progress.children;
    progress.level = 2;
    await progress.finish(progress.next(content.talks));
    await progress.spoke('Hello!', clear: false);
    await progress.choose(ali);
    expect((progress.stars, progress.level), (0, 1));
    expect(progress.linesToPractise, isEmpty);
    expect(progress.today(content).parts.first, content.talks.first.id);
    await progress.choose(sara);
    expect((progress.stars, progress.level), (1, 2));
    expect(progress.linesToPractise, ['Hello!']);
    expect(progress.today(content).parts.first, content.talks[1].id);
    await progress.removeChild(sara);
    expect(progress.child, ali);
    await progress.removeChild(ali);
    expect(progress.children, [ali], reason: 'the last child stays');
  });

  test('the report counts days and tries, and old saves still work', () async {
    SharedPreferences.setMockInitialValues({
      'learn_children_v1':
          '{"current":1,"children":[{"id":1,"name":"Ali","picture":"lion","level":2,"days":1,'
          '"plays":{"talk_1":1},"spoken":{"Hello!":false,"Yes, please.":true}}]}',
    });
    var now = DateTime(2026, 12, 25, 9);
    final progress = await LearnProgress.load(now: () => now);
    final ali = progress.child;
    expect((ali.stars, ali.clearLines), (1, 1));
    expect(progress.linesToPractise, ['Hello!']);
    expect(ali.log, isEmpty);

    await progress.spoke('Good night.', clear: false);
    await progress.spoke('Good night.', clear: false);
    expect(progress.linesToPractise, ['Good night.', 'Hello!'], reason: 'hardest first');
    await progress.spoke('Hello!', clear: true);
    await progress.finish(content.talks[1]);
    now = DateTime(2026, 12, 26, 9);
    await progress.finish(content.talks[1]);

    final saved = (await LearnProgress.load(now: () => now)).child;
    expect(saved.learnedLines, ['Hello!']);
    expect([for (final (line, s) in saved.hardLines) (line, s.tries, s.clear)], [('Good night.', 2, 0)]);
    expect([for (final (day, _) in saved.log) day], ['2026-12-26', '2026-12-25']);
    final first = saved.on(DateTime(2026, 12, 25))!;
    expect(first.finished, ['talk_2']);
    expect((first.said, first.clear), (3, 1));

    // Old days are dropped, so the save never grows without end.
    for (var i = 0; i < 100; i++) {
      now = now.add(const Duration(days: 1));
      await progress.finish(content.talks.first);
    }
    expect(ali.log.length, 60);
    expect(ali.log.first.$1, dayKey(now));
  });

  test('hard lines from talks for two come back in the review', () {
    final line = content.together[1].lines[2];
    final review = planReview(
      finished: content.path(2).take(5).toList(),
      todaysTalk: null,
      practise: [line],
      together: content.together,
      random: Random(1),
    );
    expect(review.whereType<SpeakStep>().first.script.text, line);
  });

  test('each day brings a new talk, a review and another lesson', () async {
    var now = DateTime(2026, 12, 30, 9);
    final progress = await LearnProgress.load(now: () => now);
    await progress.addChild('Ali', 'lion');
    final talks = <String>[], others = <String>[];
    for (var day = 0; day < content.talks.length; day++) {
      final plan = progress.today(content);
      expect(plan.parts[1], LearnContent.reviewId);
      talks.add(plan.parts.first);
      others.add(plan.parts.last);
      for (final part in plan.parts) {
        expect(progress.today(content).next, part);
        await progress.finish(content.lesson(part));
      }
      expect(progress.today(content), same(plan), reason: 'no second plan on the same day');
      expect((await LearnProgress.load(now: () => now)).today(content).complete, isTrue);
      expect(progress.child.days, day + 1);
      now = now.add(const Duration(days: 1));
    }
    expect(talks, [for (final t in content.talks) t.id]);
    expect(others.toSet().length, min(others.length, content.extras.length));

    // A day left half done starts again with a talk that is still new or least played.
    final half = progress.today(content);
    await progress.finish(content.lesson(half.parts.first));
    now = now.add(const Duration(days: 3));
    expect(progress.today(content).done, isEmpty);
    expect(progress.today(content).parts.first, isNot(half.parts.first));
  });

  test('the review only asks what the child has met, unclear lines first', () {
    final talk = content.talks.first;
    for (var seed = 0; seed < 50; seed++) {
      // First day ever: the talk just played is all there is.
      final first = planReview(finished: [talk], todaysTalk: talk.id, random: Random(seed));
      expect(first.whereType<AskStep>().length, 2);
      expect(first.whereType<SpeakStep>(), isNotEmpty);

      final finished = [...content.path(1).take(5), ...content.path(2).take(9)];
      final unclear = content.talks[1].script.firstWhere((s) => s.type == ScriptType.speak).text;
      final review = planReview(
        finished: finished,
        todaysTalk: talk.id,
        practise: [unclear],
        random: Random(seed),
      );
      expect(review.length, 8);
      final spoken = review.whereType<SpeakStep>().map((s) => s.script.text).toList();
      expect(spoken.first, unclear);
      expect(spoken.toSet().length, 4);
      for (final s in review.whereType<AskStep>()) {
        expect(talk.script, isNot(contains(s.script)), reason: 'older talks, not the one from today');
      }
    }
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<(LearnProgress, SilentVoice)> start(
    WidgetTester tester,
    Size size, {
    FakeRecorder? recorder,
    FakeEar? ear,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final progress = await LearnProgress.load();
    if (!progress.hasChildren) await progress.addChild('Ali', 'lion');
    final voice = SilentVoice();
    await tester.pumpWidget(
      KidsEnglishAdventureApp(
        content: content,
        progress: progress,
        voice: voice,
        recorder: recorder ?? FakeRecorder(),
        ear: ear ?? FakeEar(),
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
      // Nothing is understood, so every line takes the longest way: two tries.
      final (progress, voice) = await start(tester, size, ear: FakeEar(always: 'mm'));
      await tester.ensureVisible(find.byKey(const ValueKey('play')));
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
    await tester.tap(find.byKey(const ValueKey('parent_child_1')));
    await settle(tester);
    expect(find.byType(ReportScreen), findsOneWidget);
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

  testWidgets('two children: names first, then one tap each time', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'learn_progress_v1': '{"animals_1":2}'});
    Future<LearnProgress> open() async {
      final progress = await LearnProgress.load();
      await tester.pumpWidget(
        KidsEnglishAdventureApp(
          key: UniqueKey(),
          content: content,
          progress: progress,
          voice: SilentVoice(),
          recorder: FakeRecorder(),
          ear: FakeEar(),
        ),
      );
      await settle(tester);
      return progress;
    }

    Future<void> fill(String name) async {
      await tester.enterText(find.byKey(const ValueKey('name')), name);
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('save_child')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('save_child')));
      await settle(tester);
    }

    final progress = await open();
    await fill('  ');
    expect(progress.hasChildren, isFalse, reason: 'a name is needed');
    await fill('Ali');
    expect((progress.child.name, progress.stars), ('Ali', 2));

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add_child')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('add_child')));
    await settle(tester);
    final sum = tester.widget<Text>(find.textContaining('×')).data!;
    final n = RegExp(r'\d+').allMatches(sum).map((m) => int.parse(m[0]!)).toList();
    await tester.tap(find.byKey(ValueKey('gate_${n[0] * n[1]}')));
    await settle(tester);
    await fill('Maximilianusss');
    expect(progress.children.map((c) => c.picture).toSet().length, 2, reason: 'different pictures');

    await tester.tap(find.byKey(const ValueKey('child_2')));
    await settle(tester);
    expect(find.byKey(const ValueKey('today')), findsOneWidget);
    expect(progress.stars, 0);

    // Next visit: the question comes first, and the picture leads home.
    final later = await open();
    expect(find.byKey(const ValueKey('today')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('child_1')));
    await settle(tester);
    expect(later.stars, 2);
    await tester.tap(find.byKey(const ValueKey('switch_child')));
    await settle(tester);
    expect(find.byKey(const ValueKey('child_2')), findsOneWidget);
  });

  testWidgets('the Today button leads through the whole plan', (tester) async {
    final (progress, voice) = await start(tester, const Size(360, 760), ear: FakeEar(always: 'mm'));
    await tester.tap(find.byKey(const ValueKey('today')));
    await settle(tester);
    for (var part = 1; part <= 3; part++) {
      await playLesson(tester);
      expect(progress.today(content).done.length, part);
      expect(voice.said.contains(Say.dayDone), part == 3);
      await tester.tap(find.byKey(const ValueKey('play_next')));
      await settle(tester);
    }
    expect(find.text('All done today!'), findsOneWidget);
    expect(progress.child.days, 1);
    await tester.tap(find.byKey(const ValueKey('today')));
    await settle(tester);
    expect(find.byType(LessonScreen), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('play')));
    await tester.tap(find.byKey(const ValueKey('play')));
    await settle(tester);
    expect(find.byType(LessonScreen), findsOneWidget, reason: 'more is always allowed');
  });

  for (final size in const [Size(320, 568), Size(360, 760), Size(800, 1280)]) {
    testWidgets('two children play every talk for two at ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      final before = await LearnProgress.load();
      await before.addChild('Maximilianusss', 'lion');
      await before.addChild('Sara', 'cat');
      // Every talk mixes lines that are not understood with lines that are.
      final ear = FakeEar(always: 'mm');
      final (progress, voice) = await start(tester, size, ear: ear);
      final [ali, sara] = progress.children;
      await tester.tap(find.byKey(const ValueKey('child_1')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('together')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('together')));
      await settle(tester);
      for (final (i, talk) in content.together.indexed) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey(talk.id)),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await settle(tester);
        await tester.tap(find.byKey(ValueKey(talk.id)));
        await settle(tester);
        for (var guard = 0; guard < 80 && find.byKey(const ValueKey('done')).evaluate().isEmpty; guard++) {
          final next = find.byKey(const ValueKey('next'));
          if (next.evaluate().isNotEmpty) {
            await tester.tap(next);
          } else {
            final step = tester.widget<SpeakStepView>(find.byType(SpeakStepView)).step;
            if (guard.isOdd) ear.hears.add(step.script.text);
            await tester.tap(find.byKey(const ValueKey('mic')));
            await settle(tester); // the green words, then the next screen
          }
          await settle(tester);
        }
        expect(find.byKey(const ValueKey('done')), findsOneWidget, reason: talk.title);
        expect((ali.stars, sara.stars), (i + 1, i + 1));
        await tester.tap(find.byKey(const ValueKey('finish')));
        await settle(tester);
      }
      expect(voice.said, contains(Say.changeParts));
      expect(voice.said, isNot(contains(playedBack)));
      expect(voice.said.where((l) => !hasClip(l)), isEmpty);
      // Both said every line once in each talk, so both have a full record.
      expect(ali.on(DateTime.now())!.said, greaterThan(70));
      expect(sara.on(DateTime.now())!.said, greaterThan(70));
      expect(progress.child, ali, reason: 'the child who is playing stays the same');

      // The report shows it all without running off the screen.
      await tester.tap(find.byKey(const ValueKey('home')));
      await settle(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportScreen(content: content, progress: progress, voice: voice, child: sara),
        ),
      );
      await settle(tester);
      expect(find.text('Hard sentences'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Start again from the beginning'), 300);
      await settle(tester);
    });
  }

  testWidgets('a clear line goes straight to the other person, and grown-ups are not kept', (tester) async {
    final (progress, voice) = await start(tester, const Size(360, 760), ear: FakeEar());
    await tester.ensureVisible(find.byKey(const ValueKey('together')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('together')));
    await settle(tester);
    final talk = content.together.first;
    await tester.tap(find.byKey(ValueKey(talk.id)));
    await settle(tester);
    expect(voice.said.last, talk.lines.first, reason: 'Pip says the line first');
    expect(find.text('Ali'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    await settle(tester);
    expect(find.text('Grown-up'), findsOneWidget);
    for (var i = 1; i < talk.lines.length; i++) {
      await tester.tap(find.byKey(const ValueKey('mic')));
      await settle(tester);
      await settle(tester);
    }
    voice.said.clear();
    await tester.tap(find.byKey(const ValueKey('next')));
    await settle(tester);
    expect(find.text('Grown-up'), findsOneWidget, reason: 'the parts have changed');
    expect(voice.said, isEmpty, reason: 'the second time they manage without Pip');
    for (var i = 0; i < talk.lines.length; i++) {
      await tester.tap(find.byKey(const ValueKey('mic')));
      await settle(tester);
      await settle(tester);
    }
    expect(find.byKey(const ValueKey('done')), findsOneWidget);
    expect(progress.stars, 1);
  });

  Future<void> openFirstTalk(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('today')));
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

  testWidgets('a clear line turns green and the lesson goes on', (tester) async {
    final (progress, voice) = await start(
      tester,
      const Size(360, 760),
      ear: FakeEar(always: 'My name is Sara'),
    );
    await openFirstTalk(tester);
    voice.said.clear();
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(voice.said, [playedBack, Say.saidIt]);
    expect(find.byKey(const ValueKey('said_it')), findsOneWidget);
    expect(find.byKey(const ValueKey('next')), findsOneWidget);
    expect(progress.linesToPractise, isEmpty);
  });

  testWidgets('an unclear line gets help, a second try, and never blocks', (tester) async {
    final (progress, voice) = await start(tester, const Size(360, 760), ear: FakeEar(always: 'banana'));
    await openFirstTalk(tester);
    voice.said.clear();
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(voice.said, [playedBack, Say.almost, 'My name is Pip.', Say.sayAgain]);
    expect(find.byKey(const ValueKey('say_again')), findsOneWidget);
    expect(find.byKey(const ValueKey('next')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mic')));
    await settle(tester);
    expect(voice.said.last, Say.goodTrying);
    expect(find.byKey(const ValueKey('next')), findsOneWidget);
    expect(progress.linesToPractise, ['My name is Pip.']);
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
