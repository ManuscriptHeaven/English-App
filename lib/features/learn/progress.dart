import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart';

/// One child who plays on this device, with their own stars and pace.
class Child {
  Child({required this.id, required this.name, required this.picture});

  factory Child.fromJson(Map<String, dynamic> json) =>
      Child(id: json['id'] as int, name: json['name'] as String, picture: json['picture'] as String)
        .._level = json['level'] == 2 ? 2 : 1
        .._days = json['days'] as int? ?? 0
        .._plays.addAll(Map<String, int>.from(json['plays'] as Map? ?? {}))
        .._spoken.addAll(Map<String, bool>.from(json['spoken'] as Map? ?? {}))
        .._plan = switch (json['plan']) {
          final Map<String, dynamic> plan => DayPlan.fromJson(plan),
          _ => null,
        };

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'picture': picture,
    'level': _level,
    'days': _days,
    'plays': _plays,
    'spoken': _spoken,
    'plan': ?_plan?.toJson(),
  };

  /// Pictures a child can choose to stand for them.
  static const pictures = ['lion', 'rabbit', 'cat', 'panda', 'fox', 'elephant', 'monkey', 'turtle'];

  final int id;
  String name;
  String picture;

  final _plays = <String, int>{};

  /// Lines the child was asked to say, and whether they were clear last time.
  final _spoken = <String, bool>{};
  int _level = 1;
  int _days = 0;
  DayPlan? _plan;

  /// One star for every lesson finished, repeats included.
  int get stars => _plays.values.fold(0, (a, b) => a + b);

  /// How many daily plans were finished.
  int get days => _days;
}

/// What one child does on one day: a new talk, a review, and something for fun.
class DayPlan {
  DayPlan({required this.day, required this.parts, Set<String>? done}) : done = done ?? {};

  factory DayPlan.fromJson(Map<String, dynamic> json) => DayPlan(
    day: json['day'] as String,
    parts: List<String>.from(json['parts'] as List),
    done: Set<String>.from(json['done'] as List),
  );

  Map<String, dynamic> toJson() => {'day': day, 'parts': parts, 'done': done.toList()};

  final String day;

  /// Lesson ids, in order.
  final List<String> parts;
  final Set<String> done;

  /// The next part, or null when the day is complete.
  String? get next => parts.where((p) => !done.contains(p)).firstOrNull;
  bool get complete => next == null;
}

/// Everything the app remembers. Kept on this device only.
class LearnProgress extends ChangeNotifier {
  LearnProgress._(this._prefs, this._now);

  static const _key = 'learn_children_v1';
  static const _effectsKey = 'learn_effects_on';

  // Before there were children: one shared progress.
  static const _oldPlaysKey = 'learn_progress_v1';
  static const _oldLevelKey = 'learn_level';

  static Future<LearnProgress> load({DateTime Function() now = DateTime.now}) async {
    final p = LearnProgress._(await SharedPreferences.getInstance(), now);
    try {
      final json = jsonDecode(p._prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      p._children.addAll([
        for (final c in json['children'] as List? ?? const []) Child.fromJson(c as Map<String, dynamic>),
      ]);
      p._current = p._children.where((c) => c.id == json['current']).firstOrNull ?? p._children.firstOrNull;
    } catch (_) {
      // A damaged save must never keep a child out of the app.
      p._children.clear();
    }
    return p;
  }

  final SharedPreferences _prefs;
  final DateTime Function() _now;
  final _children = <Child>[];
  Child? _current;

  // ---------------------------------------------------------------- children

  static const maxChildren = 6;

  List<Child> get children => List.unmodifiable(_children);
  bool get hasChildren => _children.isNotEmpty;

  /// The child who is playing. Only valid once there is one.
  Child get child => _current!;

  Map<String, int> get _oldPlays {
    try {
      return Map<String, int>.from(jsonDecode(_prefs.getString(_oldPlaysKey) ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  /// Stars earned before children had names. The first child added keeps them.
  int get waitingStars => _oldPlays.values.fold(0, (a, b) => a + b);

  Future<void> addChild(String name, String picture) async {
    final id = _children.fold(0, (m, c) => c.id > m ? c.id : m) + 1;
    final child = Child(id: id, name: name, picture: picture);
    final first = _children.isEmpty;
    if (first) {
      child._plays.addAll(_oldPlays);
      child._level = _prefs.getInt(_oldLevelKey) == 2 ? 2 : 1;
    }
    _children.add(child);
    _current = child;
    await _save();
    if (first) await _prefs.remove(_oldPlaysKey);
  }

  Future<void> changeChild(Child child, String name, String picture) {
    child
      ..name = name
      ..picture = picture;
    return _save();
  }

  /// The last child stays: the app always needs someone who plays.
  Future<void> removeChild(Child child) async {
    if (_children.length < 2) return;
    _children.remove(child);
    if (_current == child) _current = _children.first;
    await _save();
  }

  Future<void> choose(Child child) {
    _current = child;
    return _save();
  }

  Future<void> _save() {
    notifyListeners();
    return _store();
  }

  Future<void> _store() => _prefs.setString(
    _key,
    jsonEncode({
      'current': _current?.id,
      'children': [for (final c in _children) c.toJson()],
    }),
  );

  // ----------------------------------------------- lessons, for this child

  int plays(LearnLesson lesson) => child._plays[lesson.id] ?? 0;
  bool isDone(LearnLesson lesson) => plays(lesson) > 0;

  int doneIn(LearnTopic topic) => topic.lessons.where(isDone).length;
  List<LearnLesson> finished(LearnContent content) => content.allLessons.where(isDone).toList();
  int get stars => child.stars;

  /// The first new lesson, or the least-played one once all are done.
  LearnLesson next(List<LearnLesson> lessons) =>
      lessons.reduce((best, l) => plays(l) < plays(best) ? l : best);

  Future<void> finish(LearnLesson lesson) {
    final id = lesson.id;
    child._plays[id] = (child._plays[id] ?? 0) + 1;
    final plan = child._plan;
    // A planned lesson counts for the day, however it was opened.
    if (plan != null && plan.day == _today && plan.parts.contains(id) && plan.done.add(id) && plan.complete) {
      child._days++;
    }
    return _save();
  }

  Future<void> reset() {
    child
      .._plays.clear()
      .._spoken.clear()
      .._plan = null
      .._days = 0;
    return _save();
  }

  // ------------------------------------------------ speaking, for this child

  /// Remembers whether [line] was clear, so unclear ones come back in reviews.
  Future<void> spoke(String line, {required bool clear}) {
    child._spoken[line] = clear;
    return _save();
  }

  int get clearLines => child._spoken.values.where((clear) => clear).length;
  List<String> get linesToPractise => [
    for (final e in child._spoken.entries)
      if (!e.value) e.key,
  ];

  // --------------------------------------------------- today, for this child

  String get _today {
    final d = _now();
    return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  }

  /// Today's plan: one talk, a review of older ones, and one other lesson.
  /// Made on the first look of the day and then left as it is.
  DayPlan today(LearnContent content) {
    final plan = child._plan;
    if (plan != null && plan.day == _today && plan.parts.every(content.has)) {
      return plan;
    }
    final fresh = DayPlan(
      day: _today,
      parts: [next(content.talks).id, LearnContent.reviewId, next(content.extras).id],
    );
    child._plan = fresh;
    // Quietly: this runs while the home screen is being drawn.
    _store().ignore();
    return fresh;
  }

  // ---------------------------------------------------------------- settings

  /// The level shown on the home screen, remembered between visits.
  int get level => child._level;
  set level(int level) {
    child._level = level;
    _save();
  }

  bool get effectsOn => _prefs.getBool(_effectsKey) ?? true;
  set effectsOn(bool on) {
    _prefs.setBool(_effectsKey, on);
    notifyListeners();
  }
}
