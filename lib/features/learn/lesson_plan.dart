import 'dart:math';

import 'content.dart';

/// One screen of a lesson.
sealed class LessonStep {
  const LessonStep(this.word);
  final LearnWord word;
}

/// See the picture, hear the word, say it.
class LearnStep extends LessonStep {
  const LearnStep(super.word, {this.inviteToSpeak = false});
  final bool inviteToSpeak;
}

/// Hear a question and tap the right picture.
class ListenStep extends LessonStep {
  const ListenStep(super.word, this.choices);
  final List<LearnWord> choices;
}

/// See a picture and tap the right written word.
class ReadStep extends LessonStep {
  const ReadStep(super.word, this.choices);
  final List<LearnWord> choices;
}

/// Tap the words in order to make the sentence.
class SentenceStep extends LessonStep {
  const SentenceStep(super.word, this.answer, this.tiles);
  final List<String> answer;
  final List<String> tiles;
}

List<String> sentenceWords(String sentence) =>
    RegExp(r"[A-Za-z']+").allMatches(sentence).map((m) => m[0]!).toList();

/// Every lesson has the same rhythm: meet two words, find them, meet the rest,
/// find them, read, then make a sentence. [review] holds words from finished
/// lessons, each paired with the lesson it came from.
List<LessonStep> planLesson(LearnLesson lesson, {List<LearnLesson> finished = const [], Random? random}) {
  final rng = random ?? Random();
  List<T> shuffled<T>(Iterable<T> items) => items.toList()..shuffle(rng);

  // Wrong choices always come from the same lesson: the child has just met
  // them, and look-alike pictures (friend, brother) never compete.
  List<LearnWord> choices(LearnWord answer, List<LearnWord> from, int count) =>
      shuffled([answer, ...shuffled(from.where((w) => w != answer)).take(count - 1)]);

  final words = lesson.words;
  final first = words.take(2).toList();
  final rest = words.skip(2).toList();
  final steps = <LessonStep>[
    for (final w in first) LearnStep(w, inviteToSpeak: w == words.first),
    for (final w in shuffled(first)) ListenStep(w, choices(w, first, 2)),
    for (final w in rest) LearnStep(w, inviteToSpeak: w == rest.first),
    for (final w in shuffled(rest)) ListenStep(w, choices(w, words, 4)),
  ];

  // "Fox" ends with X, so X cannot be asked as a first letter.
  final readable = words.where((w) => !(w.isLetter && w.word == 'X'));
  for (final w in shuffled(readable).take(2)) {
    steps.add(ReadStep(w, choices(w, words, 3)));
  }

  final old = finished.where((l) => l.id != lesson.id).toList();
  for (final l in shuffled(old).take(2)) {
    final w = l.words[rng.nextInt(l.words.length)];
    steps.add(ListenStep(w, choices(w, l.words, 3)));
  }

  for (final w in shuffled(words.where((w) => !w.isLetter)).take(2)) {
    final answer = sentenceWords(w.sentence);
    var tiles = shuffled(answer);
    // Never hand over tiles that are already in the right order.
    if (tiles.join(' ') == answer.join(' ')) tiles = answer.reversed.toList();
    steps.add(SentenceStep(w, answer, tiles));
  }
  return steps;
}
