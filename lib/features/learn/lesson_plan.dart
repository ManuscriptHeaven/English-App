import 'dart:math';

import 'content.dart';

/// One screen of a lesson.
sealed class LessonStep {
  const LessonStep();
}

/// See the picture, hear the word, say it.
class LearnStep extends LessonStep {
  const LearnStep(this.word, {this.inviteToSpeak = false});
  final LearnWord word;
  final bool inviteToSpeak;
}

/// Hear a question and tap the right picture.
class ListenStep extends LessonStep {
  const ListenStep(this.word, this.choices);
  final LearnWord word;
  final List<LearnWord> choices;
}

/// See a picture and tap the right written word.
class ReadStep extends LessonStep {
  const ReadStep(this.word, this.choices);
  final LearnWord word;
  final List<LearnWord> choices;
}

/// Tap the tiles in order: words that make a sentence, or letters that make a word.
class TilesStep extends LessonStep {
  const TilesStep({
    required this.text,
    required this.pictureAsset,
    required this.answer,
    required this.tiles,
    this.spelling = false,
  });
  final String text;
  final String pictureAsset;
  final List<String> answer;
  final List<String> tiles;
  final bool spelling;
}

/// A picture with a sentence to hear and read.
class PageStep extends LessonStep {
  const PageStep(this.script);
  final ScriptStep script;
}

/// A question with written or picture answers.
class AskStep extends LessonStep {
  const AskStep(this.script, this.choices);
  final ScriptStep script;
  final List<ScriptChoice> choices;
  ScriptChoice get answer => script.choices.first;
}

/// The child says a line out loud and hears it back.
class SpeakStep extends LessonStep {
  const SpeakStep(this.script);
  final ScriptStep script;
}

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

  if (lesson.script.isNotEmpty) return [for (final s in lesson.script) _scripted(s, rng)];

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
    steps.add(_sentence(w.sentence, w.pictureAsset, rng));
  }
  return steps;
}

LessonStep _scripted(ScriptStep s, Random rng) => switch (s.type) {
  ScriptType.page => PageStep(s),
  ScriptType.speak => SpeakStep(s),
  ScriptType.ask => AskStep(s, [...s.choices]..shuffle(rng)),
  ScriptType.build => _sentence(s.text, pictureAsset(s.picture!), rng),
  ScriptType.spell => TilesStep(
    text: s.text,
    pictureAsset: pictureAsset(s.picture!),
    answer: s.text.split(''),
    tiles: _spellingTiles(s.text, rng),
    spelling: true,
  ),
};

TilesStep _sentence(String sentence, String picture, Random rng) {
  final answer = sentenceWords(sentence);
  var tiles = [...answer]..shuffle(rng);
  // Never hand over tiles that are already in the right order.
  if (tiles.join(' ') == answer.join(' ')) tiles = answer.reversed.toList();
  return TilesStep(text: sentence, pictureAsset: picture, answer: answer, tiles: tiles);
}

/// The letters of the word plus two that do not belong.
List<String> _spellingTiles(String word, Random rng) {
  final extra = 'abcdefghijklmnoprstuw'.split('').where((l) => !word.contains(l)).toList()..shuffle(rng);
  return [...word.split(''), ...extra.take(2)]..shuffle(rng);
}
