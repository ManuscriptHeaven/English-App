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
        .._spoken.addAll({
          for (final MapEntry(:key, :value) in (json['spoken'] as Map? ?? {}).entries)
            key as String: SpokenLine.fromJson(value as Object),
        })
        .._log.addAll({
          for (final MapEntry(:key, :value) in (json['log'] as Map? ?? {}).entries)
            key as String: DayLog.fromJson(value as Map<String, dynamic>),
        })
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
    'spoken': {for (final e in _spoken.entries) e.key: e.value.toJson()},
    'log': {for (final e in _log.entries) e.key: e.value.toJson()},
    'plan': ?_plan?.toJson(),
  };

  /// Pictures a child can choose to stand for them.
  static const pictures = ['lion', 'rabbit', 'cat', 'panda', 'fox', 'elephant', 'monkey', 'turtle'];

  final int id;
  String name;
  String picture;

  final _plays = <String, int>{};

  /// Lines the child was asked to say.
  final _spoken = <String, SpokenLine>{};

  /// What the child did on each of the last days, by date.
  final _log = <String, DayLog>{};
  int _level = 1;
  int _days = 0;
  DayPlan? _plan;

  /// One star for every lesson finished, repeats included.
  int get stars => _plays.values.fold(0, (a, b) => a + b);

  /// How many daily plans were finished.
  int get days => _days;

  bool hasDone(String id) => (_plays[id] ?? 0) > 0;

  /// The days this child played, newest first.
  List<(String, DayLog)> get log => [
    for (final day in _log.keys.toList()..sort((a, b) => b.compareTo(a))) (day, _log[day]!),
  ];
  DayLog? on(DateTime day) => _log[dayKey(day)];

  int get clearLines => _spoken.values.where((s) => s.clearNow).length;

  /// Lines that were not clear last time, the hardest first.
  List<(String, SpokenLine)> get hardLines => [
    for (final e in _spoken.entries)
      if (!e.value.clearNow) (e.key, e.value),
  ]..sort((a, b) => b.$2.missed.compareTo(a.$2.missed));

  /// Lines that were hard once and are clear now, the latest first.
  List<String> get learnedLines => [
    for (final e in _spoken.entries.toList().reversed)
      if (e.value.clearNow && e.value.missed > 0) e.key,
  ];
}

/// How well one line went so far.
class SpokenLine {
  SpokenLine({this.tries = 0, this.clear = 0, this.clearNow = false});

  /// Version 2.2 and 2.3 only kept whether the last try was clear.
  factory SpokenLine.fromJson(Object json) => switch (json) {
    [final int tries, final int clear, final bool now] => SpokenLine(
      tries: tries,
      clear: clear,
      clearNow: now,
    ),
    _ => SpokenLine(tries: 1, clear: json == true ? 1 : 0, clearNow: json == true),
  };
  Object toJson() => [tries, clear, clearNow];

  int tries;
  int clear;

  /// Whether the last try was clear.
  bool clearNow;
  int get missed => tries - clear;
}

/// What a child did on one day.
class DayLog {
  DayLog();
  factory DayLog.fromJson(Map<String, dynamic> json) => DayLog()
    ..finished.addAll(List<String>.from(json['finished'] as List))
    ..said = json['said'] as int
    ..clear = json['clear'] as int;
  Map<String, dynamic> toJson() => {'finished': finished, 'said': said, 'clear': clear};

  /// Ids of finished lessons and talks for two, in order.
  final finished = <String>[];

  /// Checked sentences, and how many of them were clear.
  int said = 0;
  int clear = 0;
}

String dayKey(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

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
    _count(child, id);
    final plan = child._plan;
    // A planned lesson counts for the day, however it was opened.
    if (plan != null && plan.day == _today && plan.parts.contains(id) && plan.done.add(id) && plan.complete) {
      child._days++;
    }
    return _save();
  }

  /// Both children get a star. A grown-up who joined in is not kept.
  Future<void> finishTogether(LearnDuo talk, Iterable<Child> players) {
    for (final p in players) {
      _count(p, talk.id);
    }
    return _save();
  }

  void _count(Child child, String id) {
    child._plays[id] = (child._plays[id] ?? 0) + 1;
    _todayOf(child).finished.add(id);
  }

  static const _daysKept = 60;

  DayLog _todayOf(Child child) {
    final log = child._log.putIfAbsent(_today, DayLog.new);
    if (child._log.length > _daysKept) {
      final days = child._log.keys.toList()..sort();
      days.take(days.length - _daysKept).forEach(child._log.remove);
    }
    return log;
  }

  Future<void> reset(Child child) {
    child
      .._plays.clear()
      .._spoken.clear()
      .._log.clear()
      .._plan = null
      .._days = 0;
    return _save();
  }

  // ---------------------------------------------------------------- speaking

  /// Remembers whether [line] was clear, so unclear ones come back in reviews.
  /// [by] is the child who said it, if not the one who is playing.
  Future<void> spoke(String line, {required bool clear, Child? by}) {
    final who = by ?? child;
    // Taken out and put back, so the latest line is last.
    who._spoken[line] = (who._spoken.remove(line) ?? SpokenLine())
      ..tries += 1
      ..clear += clear ? 1 : 0
      ..clearNow = clear;
    _todayOf(who)
      ..said += 1
      ..clear += clear ? 1 : 0;
    return _save();
  }

  List<String> get linesToPractise => [for (final (line, _) in child.hardLines) line];

  // --------------------------------------------------- today, for this child

  DateTime get now => _now();
  String get _today => dayKey(now);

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
