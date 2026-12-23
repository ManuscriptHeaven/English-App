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

class LearnLesson {
  const LearnLesson({required this.id, required this.topic, required this.words});

  final String id;
  final LearnTopic topic;
  final List<LearnWord> words;
}

class LearnTopic {
  LearnTopic({
    required this.id,
    required this.title,
    required this.picture,
    required this.color,
    required List<List<LearnWord>> words,
  }) {
    lessons = [
      for (var i = 0; i < words.length; i++) LearnLesson(id: '${id}_${i + 1}', topic: this, words: words[i]),
    ];
  }

  final String id;
  final String title;
  final String picture;
  final Color color;
  late final List<LearnLesson> lessons;

  String get pictureAsset => 'assets/learn/pictures/$picture.webp';
}

/// All topics, read from `assets/learn/content.json`
/// (written by `tool/build_learning_assets.py`).
class LearnContent {
  LearnContent(this.topics) {
    final longest = topics.fold(0, (n, t) => t.lessons.length > n ? t.lessons.length : n);
    path = [
      for (var i = 0; i < longest; i++)
        for (final topic in topics)
          if (i < topic.lessons.length) topic.lessons[i],
    ];
  }

  factory LearnContent.fromJson(Map<String, dynamic> json) => LearnContent([
    for (final t in json['topics'] as List)
      LearnTopic(
        id: t['id'] as String,
        title: t['title'] as String,
        picture: t['picture'] as String,
        color: Color(0xFF000000 | int.parse(t['color'] as String, radix: 16)),
        words: [
          for (final lesson in t['lessons'] as List)
            [for (final w in lesson as List) LearnWord.fromJson(w as Map<String, dynamic>)],
        ],
      ),
  ]);

  static Future<LearnContent> load() async => LearnContent.fromJson(
    jsonDecode(await rootBundle.loadString('assets/learn/content.json')) as Map<String, dynamic>,
  );

  final List<LearnTopic> topics;

  /// The order the Play button follows: the first lesson of every topic, then
  /// the second of every topic, so children meet something new each time.
  late final List<LearnLesson> path;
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
  static const lessonDone = 'You got a star!';
  static const praise = ['Yes!', 'Great job!', 'Well done!'];

  static const all = [
    welcome, nowYou, makeSentence, listenAndTap, readAndTap, whatLetter, tryAgain, lessonDone, ...praise, //
  ];
}
