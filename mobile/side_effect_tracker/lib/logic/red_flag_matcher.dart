/// Finds emergency symptoms in a note, also misspelled or in other words (Student 2).
///
///   findRedFlags('My chset realy hurts and I cant breeth')
///   -> Chest pain ("chset realy hurts"), Difficulty breathing ("cant breeth")
///
/// Needs no internet. There are two kinds of rules:
///  - phrase: words next to each other ("shortness of breath")
///  - pair: two words close together in one sentence part (chest ... hurts)
///
/// The SAME rules as backend/app/red_flags.py. Both are tested with
/// backend/tests/red_flag_notes.json; if you change one, change the other too.
library;

const String chestPain = 'Chest pain';
const String difficultyBreathing = 'Difficulty breathing';
const String severeAllergy = 'Severe allergic reaction';

/// An emergency symptom and the words that show it (as the user typed them).
class RedFlagHit {
  const RedFlagHit({required this.flag, required this.found});

  final String flag;
  final String found;
}

class _Pair {
  const _Pair(this.flag, this.first, this.second, {this.joinedByAnd = true});

  final String flag;
  final Set<String> first;
  final Set<String> second;

  /// false: "head hurts and chest is fine" does not count; "pain in my arm and chest" does (_links).
  final bool joinedByAnd;
}

Set<String> _words(String text) => text.split(RegExp(r'\s+')).toSet();

/// Most words allowed between the two words of a pair; filler words do not count.
const int _maxWordsBetween = 2;

final Set<String> _filler = _words(
    "a an the my me i im i'm is are was were feel feels feeling felt it its in on of at to with from "
    'very really realy so such quite bit little kind sort left right side this that again still been has '
    'have look looks get gets getting got gotten all whole too');

/// The note is cut here: words on the two sides do not belong together.
final RegExp _clauseEnd = RegExp(
    r'[.;:!?,\n()]|\bbut\b|\balthough\b|\bthough\b',
    caseSensitive: false);
final RegExp _word = RegExp(r"[\p{L}\p{N}]+(?:'[\p{L}\p{N}]+)*", unicode: true);

final Set<String> _links =
    _words('in on across around is are was were look looks feel feels got');

/// "My chest does not hurt": one of these words inside a pair cancels the match.
final Set<String> _negations = _words(
    "no not without never none don't dont doesn't doesnt didn't didnt isn't isnt wasn't wasnt aren't "
    'arent denies stopped');

/// Common correct words that look like a typing mistake.
final Set<String> _notATypo = _words(
    'cheat cheap chess check heat heard hears smell smells spell spells spelling smelling threat '
    'sneezing pleasure barley allergy allergies');

final Set<String> _chest = _words('chest breastbone sternum');
final Set<String> _chestPain = _words(
    'pain pains pian painful hurt hurts hurting ache aches aching achy sore '
    'tight tightness tightening pressure heavy heaviness squeezing crushing '
    'stabbing stab burning discomfort killing');
final Set<String> _cannot = _words(
    "can't cant cannot couldn't couldnt unable hard harder hardly barely "
    'difficult difficulty difficulties trouble struggle struggling struggled '
    'problem problems');
final Set<String> _breathe =
    _words('breathe breath breathing breeth breth breathin');
final Set<String> _breathingIs = _words(
    'hard harder difficult difficulty difficulties trouble problem problems laboured labored');
final Set<String> _swollen =
    _words('swollen swelling swelled swells swell swole');
final Set<String> _mouthThroat = _words('tongue tounge lip lips lipps throat');
final Set<String> _closing =
    _words('closing closed closes tight tightening tightness');

final List<_Pair> _pairs = [
  _Pair(chestPain, _chest, _chestPain),
  _Pair(chestPain, _chestPain, _chest, joinedByAnd: false),
  _Pair(difficultyBreathing, _cannot, _breathe, joinedByAnd: false),
  _Pair(difficultyBreathing, _breathe, _breathingIs, joinedByAnd: false),
  _Pair(severeAllergy, _swollen, const {'face'}),
  _Pair(severeAllergy, const {'face'}, _swollen, joinedByAnd: false),
  _Pair(severeAllergy, _swollen, _mouthThroat),
  _Pair(severeAllergy, _mouthThroat, _swollen, joinedByAnd: false),
  _Pair(severeAllergy, const {'throat', 'airway'}, _closing,
      joinedByAnd: false),
];

const Map<String, List<String>> _phrases = {
  chestPain: [
    'having a heart attack',
    'like a heart attack',
    'heart hurts',
    'heart pain',
  ],
  difficultyBreathing: [
    'short of breath',
    'shortness of breath',
    'shortness breath',
    'short breath',
    'out of breath',
    'gasping for air',
    'gasping for breath',
    'get enough air',
    'breathless',
    'suffocating',
    'dyspnea',
    'dyspnoea',
  ],
  severeAllergy: [
    'allergic reaction',
    'allergy reaction',
    'severe allergic',
    'allergic shock',
    'anaphylaxis',
    'anafilaxis',
    'anaphylactic',
    'anafilactic',
    'anaphylactoid',
  ],
};

/// How many letter changes turn a into b (add, remove, change, or swap two neighbours).
int editDistance(String a, String b) {
  var older = <int>[];
  var before = <int>[];
  var row = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    older = before;
    before = row;
    row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      var best = before[j] + 1;
      if (row[j - 1] + 1 < best) best = row[j - 1] + 1;
      final change = before[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      if (change < best) best = change;
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        final swap = older[j - 2] + 1;
        if (swap < best) best = swap;
      }
      row[j] = best;
    }
  }
  return row[b.length];
}

/// Is [typed] the word [wanted], allowing for a typing mistake?
/// Short words must be exact: "can breathe" is not "cant breathe".
/// 5-7 letters may have one mistake, longer words two. The first letter must be right
/// (except when the first two letters are swapped).
bool isSameWord(String typed, String wanted) {
  if (typed == wanted) return true;
  if (wanted.length < 5 || wanted.contains("'") || _notATypo.contains(typed)) {
    return false;
  }
  final swappedStart =
      typed.length > 1 && typed[0] == wanted[1] && typed[1] == wanted[0];
  if (typed[0] != wanted[0] && !swappedStart) return false;
  final allowed = wanted.length < 8 ? 1 : 2;
  return (typed.length - wanted.length).abs() <= allowed &&
      editDistance(typed, wanted) <= allowed;
}

bool _oneOf(String typed, Set<String> wanted) =>
    wanted.any((w) => isSameWord(typed, w));

/// Sentence parts: the words of each part with their place in the note.
List<List<Match>> _clauses(String text) {
  final parts = <List<Match>>[];
  var start = 0;
  void addPart(int stop) {
    // Search from [start] in the whole text, so that the places fit the whole note.
    final words = _word
        .allMatches(text.substring(0, stop), start)
        .toList(growable: false);
    if (words.isNotEmpty) parts.add(words);
  }

  for (final end in _clauseEnd.allMatches(text)) {
    addPart(end.start);
    start = end.end;
  }
  addPart(text.length);
  return parts;
}

/// Lower-case words; "can not" and "not able" count as "cannot".
List<String> _lowerWords(List<Match> clause) {
  final words = [for (final m in clause) m[0]!.toLowerCase()];
  for (var i = 0; i + 1 < words.length; i++) {
    final canNot =
        (words[i] == 'can' || words[i] == 'could') && words[i + 1] == 'not';
    final notAble = words[i] == 'not' && words[i + 1] == 'able';
    if (canNot || notAble) {
      words[i] = 'cannot';
      words[i + 1] = 'it';
    }
  }
  return words;
}

/// Place of the second word of the pair, or -1. [i] is the place of the first word.
int _secondWord(_Pair pair, List<String> words, int i) {
  var between = 0;
  for (var j = i + 1; j < words.length; j++) {
    final word = words[j];
    if (_oneOf(word, pair.second)) {
      final bloodPressure = word == 'pressure' && words[j - 1] == 'blood';
      final together = pair.joinedByAnd ||
          words[j - 1] != 'and' ||
          words.sublist(i + 1, j).any(_links.contains);
      if (together && !bloodPressure) return j;
    }
    if (_negations.contains(word)) return -1;
    if (!_filler.contains(word)) between++;
    if (between > _maxWordsBetween) return -1;
  }
  return -1;
}

/// Emergency symptoms in the note. "No chest pain" is found too: one alert too many
/// is better than one too few (see docs/alert_rules.md).
List<RedFlagHit> findRedFlags(String note) {
  // The length stays the same, so the places found also fit the original text.
  final text = note.replaceAll('’', "'").replaceAll('‘', "'");
  final spans = <({int start, int end, String flag})>[];

  for (final clause in _clauses(text)) {
    final words = _lowerWords(clause);
    void add(String flag, int i, int j) =>
        spans.add((start: clause[i].start, end: clause[j].end, flag: flag));

    for (final pair in _pairs) {
      for (var i = 0; i < words.length; i++) {
        if (!_oneOf(words[i], pair.first)) continue;
        final j = _secondWord(pair, words, i);
        if (j != -1) add(pair.flag, i, j);
      }
    }
    for (final entry in _phrases.entries) {
      for (final phrase in entry.value) {
        final wanted = phrase.split(' ');
        for (var i = 0; i + wanted.length <= words.length; i++) {
          var same = true;
          for (var k = 0; k < wanted.length && same; k++) {
            same = isSameWord(words[i + k], wanted[k]);
          }
          if (same) add(entry.key, i, i + wanted.length - 1);
        }
      }
    }
  }

  final hits = <RedFlagHit>[];
  final seen = <(String, String)>{};
  for (final span in spans) {
    // Skip "tongue are swollen" when "lips and tongue are swollen" was already found.
    final insideLonger = spans.any((o) =>
        o.flag == span.flag &&
        o.start <= span.start &&
        span.end <= o.end &&
        (o.start != span.start || o.end != span.end));
    final found = note.substring(span.start, span.end);
    if (!insideLonger && seen.add((span.flag, found))) {
      hits.add(RedFlagHit(flag: span.flag, found: found));
    }
  }
  return hits;
}
