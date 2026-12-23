import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart';

/// Which lessons were finished, kept on this device only.
class LearnProgress extends ChangeNotifier {
  LearnProgress._(this._prefs, this._plays, this._effectsOn);

  static const _key = 'learn_progress_v1';
  static const _effectsKey = 'learn_effects_on';

  static Future<LearnProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    var plays = <String, int>{};
    try {
      plays = Map<String, int>.from(jsonDecode(prefs.getString(_key) ?? '{}') as Map);
    } catch (_) {
      // A damaged save must never keep a child out of the app.
    }
    return LearnProgress._(prefs, plays, prefs.getBool(_effectsKey) ?? true);
  }

  final SharedPreferences _prefs;
  final Map<String, int> _plays;
  bool _effectsOn;

  int plays(LearnLesson lesson) => _plays[lesson.id] ?? 0;
  bool isDone(LearnLesson lesson) => plays(lesson) > 0;

  int doneIn(LearnTopic topic) => topic.lessons.where(isDone).length;
  List<LearnLesson> finished(LearnContent content) => content.path.where(isDone).toList();

  /// One star for every lesson the child has finished, repeats included.
  int get stars => _plays.values.fold(0, (a, b) => a + b);

  /// The first new lesson, or the least-played one once all are done.
  LearnLesson next(List<LearnLesson> lessons) =>
      lessons.reduce((best, l) => plays(l) < plays(best) ? l : best);

  Future<void> finish(LearnLesson lesson) async {
    _plays[lesson.id] = plays(lesson) + 1;
    notifyListeners();
    await _prefs.setString(_key, jsonEncode(_plays));
  }

  Future<void> reset() async {
    _plays.clear();
    notifyListeners();
    await _prefs.remove(_key);
  }

  bool get effectsOn => _effectsOn;
  set effectsOn(bool on) {
    _effectsOn = on;
    notifyListeners();
    _prefs.setBool(_effectsKey, on);
  }
}
