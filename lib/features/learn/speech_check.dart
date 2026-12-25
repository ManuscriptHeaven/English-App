import 'dart:math';

/// The child counts as having said the line when this share of it was heard.
///
/// Young voices are often misheard, and "wrong" for a good try hurts more than
/// "well done" for a rough one, so the check is generous.
const _enoughOfLine = 0.5;

/// A word counts as heard when this share of its sounds was.
const _enoughSounds = 0.6;

/// How a spoken line compares with the line the child was asked to say.
class SpeechResult {
  const SpeechResult(this.heard, {required this.good});

  /// Long words weigh more: hearing "please" in "Yes, please." says more than
  /// hearing "I" somewhere.
  factory SpeechResult._of(List<String> sounds, List<bool> heard) {
    var all = 0, found = 0;
    for (var i = 0; i < heard.length; i++) {
      all += sounds[i].length;
      if (heard[i]) found += sounds[i].length;
    }
    return SpeechResult(heard, good: found >= all * _enoughOfLine);
  }

  /// One entry for each word of the line, split at spaces.
  final List<bool> heard;

  /// Whether the child counts as having said the line.
  final bool good;
}

/// Compares [said], what the phone understood, with [line].
///
/// With [ownWords] the child puts in something of their own, as in "My name is
/// Pip." Only how it starts counts: "My name is", "I am" or "I like".
///
/// Null when there is nothing to compare: the phone only understands English,
/// so "Assalamu alaikum" on its own can not be checked.
SpeechResult? checkSpeech(String line, String said, {bool ownWords = false}) {
  final words = line.split(' ');
  final sounds = [for (final w in words) _notEnglish.contains(_letters(w)) ? '' : _sounds(w)];
  if (sounds.join().length < 3) return null;
  final got = _alignedShare(sounds, _sounds(said));
  final heard = [for (var i = 0; i < words.length; i++) sounds[i].isEmpty || got[i] >= _enoughSounds];
  if (!ownWords) return SpeechResult._of(sounds, heard);
  final start = line.startsWith('I ') ? 2 : 3;
  final opening = SpeechResult._of(sounds.take(start).toList(), heard.take(start).toList());
  return opening.good
      ? SpeechResult(List.filled(words.length, true), good: true)
      : SpeechResult(heard, good: false);
}

/// Words the voice says in Arabic. Always taken as said well.
/// The same list as ARABIC in tool/build_learning_assets.py.
const _notEnglish = {
  'assalamu',
  'alaikum',
  'wa',
  'assalam',
  'salam',
  'bismillah',
  'alhamdulillah',
  'allah',
  'mashaallah',
  'inshaallah',
  'jazakallah',
  'khair',
  'eid',
  'mubarak',
  'ramadan',
};

String _letters(String word) => word.toLowerCase().replaceAll(RegExp('[^a-z]'), '');

const _numbers = {
  '1': 'one',
  '2': 'two',
  '3': 'three',
  '4': 'four',
  '5': 'five',
  '6': 'six',
  '7': 'seven',
  '8': 'eight',
  '9': 'nine',
  '10': 'ten',
};

const _shortForms = {"n't": ' not', "'m": ' am', "'re": ' are', "'ll": ' will', "'s": ' is'};

/// Spellings that sound alike, or that children and accents often swap.
const _alike = [
  ('tion', 'shn'),
  ('igh', 'i'),
  ('ph', 'f'),
  ('wh', 'w'),
  ('ck', 'k'),
  ('kn', 'n'),
  ('wr', 'r'),
  ('ce', 'se'),
  ('ci', 'si'),
  ('cy', 'sy'),
  ('th', 'd'),
  ('sh', 's'),
  ('ch', 's'),
  ('qu', 'kw'),
  ('x', 'ks'),
  ('c', 'k'),
  ('q', 'k'),
  ('z', 's'),
  ('j', 's'),
  ('v', 'b'),
  ('y', 'i'),
];

/// A rough spelling of how [text] sounds, without spaces, so it does not matter
/// where the phone thinks one word ends and the next begins.
String _sounds(String text) {
  var t = text
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAllMapped(RegExp(r'\d+'), (m) => _numbers[m[0]] ?? '');
  for (final MapEntry(:key, :value) in _shortForms.entries) {
    t = t.replaceAll(key, value);
  }
  return t.replaceAll('-', ' ').replaceAll(RegExp('[^a-z ]'), '').split(' ').map((word) {
    var w = word.length > 3 && word.endsWith('e') ? word.substring(0, word.length - 1) : word;
    for (final (from, to) in _alike) {
      w = w.replaceAll(from, to);
    }
    return w.replaceAllMapped(RegExp(r'(.)\1'), (m) => m[1]!);
  }).join();
}

const _vowels = 'aeiou';
const _similar = ['td', 'pbf', 'kg', 'mn', 'sd', 'lr', 'wu'];

/// What it costs to take sound [a] for [b], and how much of [a] was then heard.
({double cost, double heard}) _swap(String a, String b) {
  if (a == b) return (cost: 0, heard: 1);
  if (_vowels.contains(a) && _vowels.contains(b)) return (cost: 0.3, heard: 0.3);
  if (_similar.any((g) => g.contains(a) && g.contains(b))) return (cost: 0.4, heard: 0.5);
  return (cost: 1.2, heard: 0);
}

/// Lines up the sounds of [words] with [said] as well as possible and returns
/// how much of each word was found.
List<double> _alignedShare(List<String> words, String said) {
  // A sound in the middle of a word costs more than one between two words, or
  // the letters of a short word are "found" scattered over a whole sentence.
  const missing = 0.8, extra = 0.5, inside = 1.0;
  final all = words.join();
  final owner = [for (var i = 0; i < words.length; i++) ...List.filled(words[i].length, i)];
  final n = all.length, m = said.length;
  double extraAt(int i) => i > 0 && i < n && owner[i - 1] == owner[i] ? extra + inside : extra;
  final cost = [for (var i = 0; i <= n; i++) List.filled(m + 1, 0.0)];
  for (var i = 1; i <= n; i++) {
    cost[i][0] = i * missing;
  }
  for (var j = 1; j <= m; j++) {
    cost[0][j] = j * extra;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      cost[i][j] = [
        cost[i - 1][j - 1] + _swap(all[i - 1], said[j - 1]).cost,
        cost[i - 1][j] + missing,
        cost[i][j - 1] + extraAt(i),
      ].reduce(min);
    }
  }
  final found = List.filled(words.length, 0.0);
  var i = n, j = m;
  while (i > 0 && j > 0) {
    final swap = _swap(all[i - 1], said[j - 1]);
    if ((cost[i][j] - cost[i - 1][j - 1] - swap.cost).abs() < 1e-9) {
      found[owner[i - 1]] += swap.heard;
      i--;
      j--;
    } else if ((cost[i][j] - cost[i - 1][j] - missing).abs() < 1e-9) {
      i--;
    } else {
      if (extraAt(i) > extra) found[owner[i]] -= inside;
      j--;
    }
  }
  return [for (var w = 0; w < words.length; w++) words[w].isEmpty ? 0 : found[w] / words[w].length];
}
