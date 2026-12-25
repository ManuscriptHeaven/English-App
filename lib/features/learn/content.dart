import 'dart:convert';

import 'package:flutter/services.dart';

/// One thing a child learns: a word (or letter), its picture and its sentence.
class LearnWord {
  const LearnWord({
    required this.id,
    required this.word,
    required this.picture,
    required this.sentence,
    required this.ask,
    this.example,
  });

  factory LearnWord.fromJson(Map<String, dynamic> json) => LearnWord(
    id: json['id'] as String,
    word: json['word'] as String,
    picture: json['picture'] as String,
    sentence: json['sentence'] as String,
    ask: json['ask'] as String,
    example: json['example'] as String?,
  );

  final String id;
  final String word;
  final String picture;
  final String sentence;

  /// The listening question, such as "Where is the cat?".
  final String ask;

  /// Letters only: the word the letter stands for, such as "apple".
  final String? example;

  bool get isLetter => example != null;

  /// What a card shows: "Aa" for letters, the word itself otherwise.
  String get label => isLetter ? '$word${word.toLowerCase()}' : word;

  String get pictureAsset => 'assets/learn/pictures/$picture.webp';
}

/// One answer to a [ScriptStep] question.
class ScriptChoice {
  const ScriptChoice({required this.text, this.picture});

  final String text;
  final String? picture;
}

enum ScriptType { page, ask, speak, build, spell }

/// One written-out step of a Level 2 lesson.
class ScriptStep {
  const ScriptStep({
    required this.type,
    required this.text,
    this.picture,
    this.choices = const [],
    this.then,
    this.cue,
    this.by,
    this.who,
    this.tip,
    this.recall = false,
  });

  factory ScriptStep.fromJson(Map<String, dynamic> json) => ScriptStep(
    type: ScriptType.values.byName(json['type'] as String),
    text: (json['text'] ?? json['ask'] ?? json['sentence'] ?? json['word']) as String,
    picture: json['picture'] as String?,
    choices: [
      for (final c in json['choices'] as List? ?? const [])
        ScriptChoice(text: c['text'] as String, picture: c['picture'] as String?),
    ],
    then: json['then'] as String?,
    cue: json['cue'] as String?,
    by: json['by'] as String?,
    who: json['who'] as String?,
    tip: json['tip'] as String?,
    recall: json['recall'] as bool? ?? false,
  );

  final ScriptType type;

  /// The sentence, question or word this step is about.
  final String text;
  final String? picture;

  /// Questions only. The first choice is the right one.
  final List<ScriptChoice> choices;

  /// Said after a right answer.
  final String? then;

  /// What another person says before the child speaks.
  final String? cue;

  /// Whose voice says the question or [cue]: man, woman or friend. Pip if null.
  final String? by;

  /// Picture of that person.
  final String? who;

  /// Extra instruction, such as "Say your own name."
  final String? tip;

  /// The child answers from memory; the line shows only when asked for.
  final bool recall;

  /// The recording of [line] in the voice of [by].
  String voiced(String line) => by == null ? line : '$by $line';

  /// Every line this step can say, used to check that all are recorded.
  Iterable<String> get lines => [
    if (type == ScriptType.ask) voiced(text) else text,
    for (final c in choices) c.text,
    ?then,
    if (cue != null) voiced(cue!),
    ?tip,
    if (type == ScriptType.page || type == ScriptType.build) ...sentenceWords(text),
    if (type == ScriptType.spell) ...text.toUpperCase().split(''),
  ];
}

List<String> sentenceWords(String sentence) =>
    RegExp(r"[A-Za-z']+").allMatches(sentence).map((m) => m[0]!).toList();

String pictureAsset(String picture) => 'assets/learn/pictures/$picture.webp';

class LearnLesson {
  const LearnLesson({
    required this.id,
    required this.title,
    required this.topic,
    this.words = const [],
    this.script = const [],
  });

  final String id;
  final String title;
  final LearnTopic topic;

  /// Level 1: the words to learn.
  final List<LearnWord> words;

  /// Level 2: the steps, in order.
  final List<ScriptStep> script;
}

class LearnTopic {
  LearnTopic.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      title = json['title'] as String,
      picture = json['picture'] as String,
      level = json['level'] as int? ?? 1,
      color = Color(0xFF000000 | int.parse(json['color'] as String, radix: 16)) {
    final raw = json['lessons'] as List;
    lessons = [
      for (var i = 0; i < raw.length; i++)
        if (raw[i] case final List<dynamic> words)
          LearnLesson(
            id: '${id}_${i + 1}',
            title: title,
            topic: this,
            words: [for (final w in words) LearnWord.fromJson(w as Map<String, dynamic>)],
          )
        else
          LearnLesson(
            id: '${id}_${i + 1}',
            title: raw[i]['title'] as String,
            topic: this,
            script: [for (final s in raw[i]['steps'] as List) ScriptStep.fromJson(s as Map<String, dynamic>)],
          ),
    ];
  }

  final String id;
  final String title;
  final String picture;
  final int level;
  final Color color;
  late final List<LearnLesson> lessons;

  String get pictureAsset => 'assets/learn/pictures/$picture.webp';
}

/// A talk for two people, who take a part each and then change.
class LearnDuo {
  LearnDuo.fromJson(int number, Map<String, dynamic> json)
    : id = 'together_$number',
      title = json['title'] as String,
      picture = json['picture'] as String,
      parts = List<String>.from(json['parts'] as List),
      lines = List<String>.from(json['lines'] as List);

  final String id;
  final String title;
  final String picture;

  /// Who the two are, such as Shopkeeper and Customer. The first one starts.
  final List<String> parts;
  final List<String> lines;

  late final List<ScriptStep> steps = [
    for (final line in lines) ScriptStep(type: ScriptType.speak, text: line, picture: picture),
  ];
}

/// All topics, read from `assets/learn/content.json`
/// (written by `tool/build_learning_assets.py`).
class LearnContent {
  LearnContent.fromJson(Map<String, dynamic> json)
    : topics = [for (final t in json['topics'] as List) LearnTopic.fromJson(t as Map<String, dynamic>)],
      together = [
        for (final (i, d) in (json['together'] as List).indexed)
          LearnDuo.fromJson(i + 1, d as Map<String, dynamic>),
      ];

  static Future<LearnContent> load() async => LearnContent.fromJson(
    jsonDecode(await rootBundle.loadString('assets/learn/content.json')) as Map<String, dynamic>,
  );

  static const levels = [1, 2];

  final List<LearnTopic> topics;

  /// Talks for two children.
  final List<LearnDuo> together;

  List<LearnTopic> topicsIn(int level) => topics.where((t) => t.level == level).toList();

  /// The order the Play button follows in each level.
  late final Map<int, List<LearnLesson>> _paths = {
    1: _roundRobin(topicsIn(1)),
    // Every second lesson is a conversation, the heart of Level 2.
    2: _alternate(talks, extras),
  };

  List<LearnLesson> path(int level) => _paths[level]!;

  /// Level 2 conversations, one new one for each day.
  List<LearnLesson> get talks => topicsIn(2).first.lessons;

  /// The other Level 2 lessons: stories, opposites, riddles and so on.
  late final List<LearnLesson> extras = _roundRobin(topicsIn(2).skip(1).toList());

  /// Stands for the daily review. Its steps are put together when it starts.
  static const reviewId = 'daily_review';
  late final review = LearnLesson(id: reviewId, title: 'Remember', topic: topicsIn(2).first);

  late final Map<String, LearnLesson> _byId = {for (final l in allLessons) l.id: l, reviewId: review};
  bool has(String lessonId) => _byId.containsKey(lessonId);
  LearnLesson lesson(String id) => _byId[id]!;

  /// What to call anything a child can finish. Null if it is no longer there.
  String? titleOf(String id) =>
      _byId[id]?.title ?? together.where((d) => d.id == id).map((d) => 'Together: ${d.title}').firstOrNull;

  late final List<LearnLesson> allLessons = [for (final l in levels) ...path(l)];

  /// The first lesson of every topic, then the second of every topic, and so
  /// on, so children meet something new each time.
  static List<LearnLesson> _roundRobin(List<LearnTopic> topics) {
    final longest = topics.fold(0, (n, t) => t.lessons.length > n ? t.lessons.length : n);
    return [
      for (var i = 0; i < longest; i++)
        for (final topic in topics)
          if (i < topic.lessons.length) topic.lessons[i],
    ];
  }

  static List<LearnLesson> _alternate(List<LearnLesson> a, List<LearnLesson> b) => [
    for (var i = 0; i < a.length || i < b.length; i++) ...[if (i < a.length) a[i], if (i < b.length) b[i]],
  ];
}

/// File name of a recorded clip. Must match `slug()` in the asset builder.
String audioSlug(String text) =>
    text.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');

/// Fixed lines Pip says.
abstract final class Say {
  static const welcome = "I am Pip. Let's learn English!";
  static const nowYou = 'Now you say it!';
  static const makeSentence = 'Make the sentence.';
  static const listenAndTap = 'Listen and tap.';
  static const readAndTap = 'Read and tap.';
  static const whatLetter = 'What letter does it start with?';
  static const tryAgain = 'Try again.';
  static const yourTurn = 'Now it is your turn.';
  static const goodTalking = 'Good talking!';
  static const cannotHear = 'I can not hear you. Try again.';
  static const spell = 'Spell the word.';
  static const lessonDone = 'You got a star!';
  static const whoPlays = 'Who is playing today?';
  static const yourName = 'What is your name?';
  static const saidIt = 'I heard you! You said it!';
  static const almost = 'So close! Listen to me.';
  static const sayAgain = 'Now you say it again.';
  static const goodTrying = 'Good trying!';
  static const dayDone = 'You finished today! See you tomorrow!';
  static const together = 'Talk together';
  static const whoWith = 'Who will talk with you?';
  static const changeParts = 'Now change parts!';
  static const togetherDone = 'You did it together!';
  static const praise = ['Yes!', 'Great job!', 'Well done!'];

  static const levelNames = ['Words', 'Talking'];

  static const all = [
    welcome,
    nowYou,
    makeSentence,
    listenAndTap,
    readAndTap,
    whatLetter,
    tryAgain,
    yourTurn,
    goodTalking,
    cannotHear,
    spell,
    lessonDone,
    whoPlays,
    yourName,
    saidIt,
    almost,
    sayAgain,
    goodTrying,
    dayDone,
    together,
    whoWith,
    changeParts,
    togetherDone,
    ...praise,
    ...levelNames, //
  ];
}
