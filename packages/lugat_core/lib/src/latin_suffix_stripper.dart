import 'latin_normalizer.dart';
import 'latin_suffixes.dart';
import 'pronoun.dart';
import 'suffix_types.dart';

const Set<String> _vowels = {'a', 'e', 'ı', 'i', 'o', 'ö', 'u', 'ü'};
const Set<String> _backVowels = {'a', 'ı', 'o', 'u'};
const Set<String> _voiceless = {'f', 's', 't', 'k', 'ç', 'ş', 'h', 'p'};
const List<String> _hints = ['a', 'e', 'u', 'ü'];
const Set<int> _apostrophes = {0x27, 0x60, 0xB4, 0x2BC, 0x2018, 0x2019};
const Set<int> _hyphens = {0x2D, 0x2010, 0x2011};

/// Rule-based suffix stripper for Latin transcriptions.
///
/// Strips suffixes in [latinAccentKey] space, maps each root candidate
/// through [rootKey] (by default [latinVoicingKey]) and only returns keys
/// accepted by [exists]. Verb roots are validated and returned as
/// infinitives.
class LatinSuffixStripper {
  /// Root validator in [rootKey] space.
  final RootExists exists;

  /// Maps a root candidate to the key passed to [exists] and returned as
  /// [StripCandidate.root].
  final String Function(String) rootKey;

  /// Maximum number of suffixes stripped from one word.
  final int maxSuffixes;

  /// Minimum root length in characters, excluding the infinitive ending.
  final int minRootLength;

  final Map<LatinSuffix, List<String>> _surfaces = {
    for (final s in latinSuffixes)
      s: {
        ..._allSurfaces(s.template),
        for (final h in _hints)
          for (final v in const [true, false])
            for (final e in const [true, false])
              _realizeLoose(s.template, h, v, e),
      }.toList(),
  };

  /// Creates a stripper validating roots with [exists].
  LatinSuffixStripper(
    this.exists, {
    this.maxSuffixes = 15,
    this.minRootLength = 2,
    this.rootKey = latinVoicingKey,
  });

  /// Returns validated root candidates for [word], best first. A case form
  /// of a pronoun (`onu`, see [latinPronounForm]) is the first one, whatever
  /// [minRootLength] is.
  List<StripCandidate> analyze(String word) {
    final key = latinAccentKey(word);
    if (key.isEmpty) return const [];
    final ctx = _Context(rootKey(key), _findBoundary(word, key));
    _search(ctx, _State.initial(key));
    var entries = ctx.best.values.toList();
    if (entries.any((e) => e.aligned)) {
      entries = entries.where((e) => e.aligned).toList();
    }
    entries.sort(_compareEntries);
    final pronoun = latinPronounForm(key);
    if (pronoun == null || !exists(pronoun.root)) {
      return [for (final e in entries) e.candidate];
    }
    return [
      pronoun,
      for (final e in entries)
        if (e.candidate.root != pronoun.root) e.candidate,
    ];
  }

  /// Returns a root analysis of a completion of [word] when its last
  /// letters are the start of a suffix that is not finished yet, or null.
  ///
  /// Each tail of at most [maxTail] letters is completed with every suffix
  /// surface that starts with it, and the completed word must strip to a
  /// root whose outermost suffix holds every added letter and at least one
  /// typed letter, with the same suffix order and harmony rules as
  /// [analyze]. So `yapd` completes to `yapdı`
  /// and `kitapl` to `kitaplar`, while a tail that no suffix starts with
  /// gives null. Nothing is looked up for the unfinished word itself.
  StripCandidate? completion(String word, {int maxTail = 5}) {
    final key = latinAccentKey(word);
    final tried = <String>{};
    for (var t = 1; t <= maxTail && key.length - t >= minRootLength; t++) {
      final head = key.substring(0, key.length - t);
      final tail = key.substring(key.length - t);
      for (final surface in _completions) {
        if (surface.length <= t || !surface.startsWith(tail)) continue;
        final completed = head + surface;
        if (!tried.add(completed)) continue;
        final added = surface.length - t;
        if (!_mayStrip(completed, added + 1)) continue;
        for (final c in analyze(completed)) {
          if (c.suffixes.isNotEmpty && c.suffixes.last.length > added) {
            return c;
          }
        }
      }
    }
    return null;
  }

  /// Whether [analyze] can give [word] a root with an outermost suffix of at
  /// least [minOuter] letters. False is certain; true still needs [analyze].
  /// [completion] asks this first, because almost every completed word of a
  /// query without results has no such root.
  bool _mayStrip(String word, int minOuter) {
    final key = latinAccentKey(word);
    final ctx = _Context(rootKey(key), _findBoundary(word, key));
    if (latinPronounForm(key) != null) return true;
    _search(ctx, _State.initial(key), minOuter: minOuter);
    return ctx.best.isNotEmpty;
  }

  late final List<String> _completions = {
    for (final list in _surfaces.values) ...list,
  }.where((s) => s.isNotEmpty).toList()
    ..sort((a, b) => a.length.compareTo(b.length));

  void _search(_Context ctx, _State st, {int minOuter = 0}) {
    if (st.steps.length >= maxSuffixes) return;
    final hyphenAt = ctx.boundary?.hyphen == true ? ctx.boundary!.at : null;
    for (final suffix in latinSuffixes) {
      if (!st.allows(suffix)) continue;
      for (final step in _match(st.form, suffix)) {
        final atHyphen = hyphenAt != null && step.stem.length == hyphenAt;
        if (atHyphen != suffix.hyphenOnly) continue;
        if (step.surface.length < minOuter) continue;
        final next = st.after(step);
        if (_canEmit(suffix)) _emit(ctx, next);
        _search(ctx, next);
      }
    }
  }

  Iterable<_Step> _match(String form, LatinSuffix suffix) sync* {
    for (final surface in _surfaces[suffix]!) {
      if (form.length <= surface.length || !form.endsWith(surface)) continue;
      final stem = form.substring(0, form.length - surface.length);
      final lastVowel = _lastVowel(stem);
      if (lastVowel == null) continue;
      final last = stem[stem.length - 1];
      final endsVowel = _vowels.contains(last);
      final voiceless = _voiceless.contains(last);
      final template = suffix.template;
      final rules = [suffix.rule];
      if (suffix.needsPoss3) rules.add('buffer-n');
      if (template.startsWith('(') && endsVowel) {
        final inner = template[1];
        if (!_vowels.contains(inner) && inner != 'A' && inner != 'I') {
          rules.add('buffer-$inner');
        }
      }
      final strict = _realize(template, lastVowel, voiceless, endsVowel);
      if (surface == strict) {
        yield _Step(suffix, stem, surface, rules, violation: false);
        continue;
      }
      final harmonyHint = _hints
          .where((h) => _realize(template, h, voiceless, endsVowel) == surface);
      final voicingOnly =
          _realize(template, lastVowel, !voiceless, endsVowel) == surface;
      final bothHint = _hints.where(
          (h) => _realize(template, h, !voiceless, endsVowel) == surface);
      if (harmonyHint.isNotEmpty) {
        rules.add(_harmonyRule(lastVowel, harmonyHint.first));
      } else if (voicingOnly) {
        rules.add('voicing-relaxed');
      } else if (bothHint.isNotEmpty) {
        rules.addAll(
            [_harmonyRule(lastVowel, bothHint.first), 'voicing-relaxed']);
      } else {
        final loose = suffix.slot.index < SuffixSlot.tense.index
            ? const <String>[]
            : _hints.where((h) =>
                _realizeLoose(template, h, voiceless, endsVowel) == surface);
        if (loose.isEmpty) continue;
        rules.add('harmony-relaxed');
      }
      yield _Step(suffix, stem, surface, rules, violation: true);
    }
  }

  void _emit(_Context ctx, _State st) {
    final inner = st.steps.reversed.toList();
    final first = inner.first;
    final aligned = ctx.boundary != null && ctx.boundary!.at == st.form.length;
    final apostrophe = aligned && !ctx.boundary!.hyphen;
    final vowelSuffix = _vowels.contains(first.surface[0]);
    final verbRoot = first.suffix.slot.index >= SuffixSlot.nominalizer.index;
    final roots = verbRoot
        ? _verbRoots(st.form, first, vowelSuffix)
        : st.verbal
            ? [
                ..._nounRoots(st.form, first, vowelSuffix),
                ..._verbRoots(st.form, first, vowelSuffix),
              ]
            : _nounRoots(st.form, first, vowelSuffix);
    for (final (stem, rawRoot, repairs) in roots) {
      if (stem.runes.length < minRootLength || _lastVowel(stem) == null) {
        continue;
      }
      final root = rootKey(rawRoot);
      if (root == ctx.input || !exists(root)) continue;
      final candidate = StripCandidate(
        root: root,
        suffixes: [for (final s in inner) s.surface],
        rules: [
          if (apostrophe) 'apostrophe',
          ...repairs,
          for (final s in inner) ...s.rules,
        ],
        harmonyViolation: inner.any((s) => s.violation),
        apostrophe: apostrophe,
      );
      final entry = _Entry(
          candidate, aligned, [for (final s in st.steps) s.suffix.slot.index]);
      final previous = ctx.best[root];
      if (previous == null || _compareEntries(entry, previous) < 0) {
        ctx.best[root] = entry;
      }
    }
  }
}

bool _canEmit(LatinSuffix s) =>
    !s.needsPoss3 &&
    (s.slot != SuffixSlot.ki || s.direct) &&
    s.person != PersonKind.short &&
    s.person != PersonKind.verbBase;

List<(String, String, List<String>)> _nounRoots(
    String stem, _Step first, bool vowelSuffix) {
  return [
    for (final (root, rules) in _rootVariants(stem, vowelSuffix))
      (root, root, rules),
    for (final tail in first.suffix.restore)
      (stem + tail, stem + tail, const ['singular-restore']),
  ];
}

List<(String, String, List<String>)> _verbRoots(
    String stem, _Step first, bool vowelSuffix) {
  final variants = _rootVariants(stem, vowelSuffix);
  if (first.suffix.rule == 'prog' && vowelSuffix) {
    final narrowed = first.surface[0];
    final wide = narrowed == 'ı' || narrowed == 'u' ? 'a' : 'e';
    variants.add(('$stem$wide', const ['progressive-narrowing']));
  }
  final last = stem[stem.length - 1];
  if (first.suffix.rule == 'prog' && !vowelSuffix && 'ıiuü'.contains(last)) {
    final wide = last == 'ı' || last == 'u' ? 'a' : 'e';
    variants.add((
      '${stem.substring(0, stem.length - 1)}$wide',
      const ['progressive-narrowing'],
    ));
  }
  return [
    for (final (verb, rules) in variants)
      (verb, verb + _infinitive(verb), [...rules, 'verb-infinitive']),
  ];
}

String _infinitive(String verbStem) =>
    _backVowels.contains(_lastVowel(verbStem)) ? 'mak' : 'mek';

class _Context {
  final String input;
  final _Boundary? boundary;
  final Map<String, _Entry> best = {};

  _Context(this.input, this.boundary);
}

class _Boundary {
  final int at;
  final bool hyphen;

  _Boundary(this.at, {required this.hyphen});
}

class _Entry {
  final StripCandidate candidate;
  final bool aligned;
  final List<int> slots;

  _Entry(this.candidate, this.aligned, this.slots);
}

class _Step {
  final LatinSuffix suffix;
  final String stem;
  final String surface;
  final List<String> rules;
  final bool violation;

  _Step(this.suffix, this.stem, this.surface, this.rules,
      {required this.violation});
}

class _State {
  final String form;
  final int minSlot;
  final List<_Step> steps;
  final bool kiUsed;
  final bool nominal;
  final bool verbal;
  final bool foreign;

  _State(this.form, this.minSlot, this.steps,
      {required this.kiUsed,
      required this.nominal,
      required this.verbal,
      required this.foreign});

  factory _State.initial(String form) => _State(form, 0, const [],
      kiUsed: false, nominal: false, verbal: false, foreign: false);

  LatinSuffix? get _outer => steps.isEmpty ? null : steps.last.suffix;

  bool allows(LatinSuffix s) {
    if (s.slot.index < minSlot) return false;
    final outer = _outer;
    if (outer != null) {
      if (outer.needsPoss3 && !s.poss3) return false;
      if (outer.slot == SuffixSlot.ki &&
          !outer.direct &&
          s.rule != 'loc' &&
          s.rule != 'gen') {
        return false;
      }
      if (outer.person == PersonKind.short && !s.shortBase) return false;
      if (outer.person == PersonKind.long && s.shortBase) return false;
      if (outer.person == PersonKind.verbBase &&
          s.slot != SuffixSlot.copTense &&
          s.slot != SuffixSlot.tense) {
        return false;
      }
      if (s.beforeProg && outer.rule != 'prog') return false;
      if (s.needsOuterNeg && outer.rule != 'neg' && outer.rule != 'neg-aor') {
        return false;
      }
    } else if (s.beforeProg || s.needsOuterNeg) {
      return false;
    }
    if (s.vowelFollows &&
        (steps.isEmpty || !_vowels.contains(steps.last.surface[0]))) {
      return false;
    }
    if (s.slot == SuffixSlot.ki && kiUsed) return false;
    if (outer != null && outer.direct) return false;
    if (s.slot == SuffixSlot.tense && nominal) return false;
    if (foreign && s.slot.index >= SuffixSlot.nominalizer.index) return false;
    if ((s.slot == SuffixSlot.negation || s.slot == SuffixSlot.voice) &&
        steps.isNotEmpty &&
        !verbal) {
      return false;
    }
    return true;
  }

  _State after(_Step step) {
    final s = step.suffix;
    final nextMin = switch (s.slot) {
      SuffixSlot.derivational => s.slot.index,
      SuffixSlot.ki => SuffixSlot.caseMarker.index,
      SuffixSlot.nominalizer => SuffixSlot.derivational.index,
      SuffixSlot.tense => SuffixSlot.derivational.index,
      SuffixSlot.negation => SuffixSlot.voice.index,
      SuffixSlot.voice => switch (s.rule) {
          'abil' => SuffixSlot.negation.index,
          'voice-caus' || 'pot' => SuffixSlot.derivational.index,
          _ => SuffixSlot.voice.index,
        },
      _ => s.slot.index + 1,
    };
    final isNominal = s.slot.index >= SuffixSlot.caseMarker.index &&
        s.slot.index <= SuffixSlot.derivational.index &&
        s.rule != 'der-lAs';
    return _State(step.stem, nextMin, [...steps, step],
        kiUsed: kiUsed || s.slot == SuffixSlot.ki,
        nominal: nominal || isNominal,
        verbal: verbal ||
            s.slot.index >= SuffixSlot.nominalizer.index ||
            s.rule == 'der-lAs',
        foreign: foreign || s.foreign);
  }
}

_Boundary? _findBoundary(String word, String key) {
  final runes = word.runes.toList();
  for (final (marks, hyphen) in [(_apostrophes, false), (_hyphens, true)]) {
    final positions = [
      for (var i = 0; i < runes.length; i++)
        if (marks.contains(runes[i])) i,
    ];
    if (positions.length != 1) continue;
    final left =
        latinAccentKey(String.fromCharCodes(runes, 0, positions.single));
    if (left.isEmpty || left.length >= key.length || !key.startsWith(left)) {
      continue;
    }
    return _Boundary(left.length, hyphen: hyphen);
  }
  return null;
}

List<(String, List<String>)> _rootVariants(String stem, bool vowelSuffix) {
  final out = <(String, List<String>)>[(stem, const [])];
  if (!vowelSuffix) return out;
  void addWithHardening(String base, List<String> rules) {
    out.add((base, rules));
    for (final hard in _harden(base)) {
      out.add((hard, [...rules, 'softening-reversal']));
    }
  }

  for (final hard in _harden(stem)) {
    out.add((hard, const ['softening-reversal']));
  }
  final reinserted = _reinsertVowel(stem);
  if (reinserted != null) {
    addWithHardening(reinserted, const ['vowel-drop-reinsert']);
  }
  final n = stem.length;
  if (n >= 3 && stem[n - 1] == 'y' && _vowels.contains(stem[n - 2])) {
    out.add((stem.substring(0, n - 1), const ['buffer-y-root']));
  }
  if (n >= 3 && stem[n - 1] == stem[n - 2] && !_vowels.contains(stem[n - 1])) {
    addWithHardening(stem.substring(0, n - 1), const ['geminate-reduction']);
  }
  return out;
}

List<String> _harden(String s) {
  final n = s.length;
  final head = s.substring(0, n - 1);
  return switch (s[n - 1]) {
    'b' => ['${head}p'],
    'c' => ['${head}ç'],
    'd' => ['${head}t'],
    'ğ' => ['${head}k', '${head}g'],
    'g' when n >= 2 && s[n - 2] == 'n' => ['${head}k'],
    _ => const [],
  };
}

String? _reinsertVowel(String s) {
  final n = s.length;
  if (n < 3) return null;
  final c1 = s[n - 2];
  final c2 = s[n - 1];
  if (_vowels.contains(c1) || _vowels.contains(c2) || c1 == c2) return null;
  final vowel = _lastVowel(s);
  if (vowel == null) return null;
  return '${s.substring(0, n - 1)}${_closeVowel(vowel)}$c2';
}

String _harmonyRule(String stemVowel, String usedHint) =>
    _backVowels.contains(stemVowel) && !_backVowels.contains(usedHint)
        ? 'inverse-harmony'
        : 'harmony-relaxed';

int _compareEntries(_Entry x, _Entry y) {
  if (x.aligned != y.aligned) return x.aligned ? -1 : 1;
  final a = x.candidate;
  final b = y.candidate;
  if (a.harmonyViolation != b.harmonyViolation) {
    return a.harmonyViolation ? 1 : -1;
  }
  final fa = a.rules.any(latinForeignRules.contains);
  final fb = b.rules.any(latinForeignRules.contains);
  if (fa != fb) return fa ? 1 : -1;
  var c = a.suffixes.length.compareTo(b.suffixes.length);
  if (c != 0) return c;
  c = b.root.length.compareTo(a.root.length);
  if (c != 0) return c;
  c = a.root.compareTo(b.root);
  if (c != 0) return c;
  c = _repairCount(a).compareTo(_repairCount(b));
  if (c != 0) return c;
  final va = x.slots.first == SuffixSlot.voice.index;
  final vb = y.slots.first == SuffixSlot.voice.index;
  if (va != vb) return va ? 1 : -1;
  for (var i = 0; i < x.slots.length && i < y.slots.length; i++) {
    c = y.slots[i].compareTo(x.slots[i]);
    if (c != 0) return c;
  }
  c = a.suffixes.join('+').compareTo(b.suffixes.join('+'));
  if (c != 0) return c;
  return a.rules.join('+').compareTo(b.rules.join('+'));
}

const Set<String> _repairRules = {
  'softening-reversal',
  'vowel-drop-reinsert',
  'geminate-reduction',
  'buffer-y-root',
  'singular-restore',
  'progressive-narrowing',
};

int _repairCount(StripCandidate c) =>
    c.rules.where(_repairRules.contains).length;

String? _lastVowel(String s) {
  for (var i = s.length - 1; i >= 0; i--) {
    if (_vowels.contains(s[i])) return s[i];
  }
  return null;
}

String _closeVowel(String last) => switch (last) {
      'a' || 'ı' => 'ı',
      'e' || 'i' => 'i',
      'o' || 'u' => 'u',
      _ => 'ü',
    };

String _realize(String template, String hint, bool voiceless, bool endsVowel) {
  final out = StringBuffer();
  var last = hint;
  var prevVoiceless = voiceless;
  var i = 0;
  while (i < template.length) {
    var ch = template[i];
    if (ch == '(') {
      ch = template[i + 1];
      i += 3;
      final isVowel = ch == 'A' || ch == 'I' || _vowels.contains(ch);
      if (isVowel == endsVowel) continue;
    } else {
      i++;
    }
    final surface = switch (ch) {
      'A' => _backVowels.contains(last) ? 'a' : 'e',
      'I' => _closeVowel(last),
      'D' => prevVoiceless ? 't' : 'd',
      'C' => prevVoiceless ? 'ç' : 'c',
      _ => ch,
    };
    out.write(surface);
    if (_vowels.contains(surface)) last = surface;
    prevVoiceless = _voiceless.contains(surface);
  }
  return out.toString();
}

/// Realizes [template] with every harmony vowel written as [hint], so a
/// suffix whose close vowel was written wide still matches.
String _realizeLoose(
    String template, String hint, bool voiceless, bool endsVowel) {
  final out = StringBuffer();
  var prevVoiceless = voiceless;
  var i = 0;
  while (i < template.length) {
    var ch = template[i];
    if (ch == '(') {
      ch = template[i + 1];
      i += 3;
      final isVowel = ch == 'A' || ch == 'I' || _vowels.contains(ch);
      if (isVowel == endsVowel) continue;
    } else {
      i++;
    }
    final surface = switch (ch) {
      'A' || 'I' => hint,
      'D' => prevVoiceless ? 't' : 'd',
      'C' => prevVoiceless ? 'ç' : 'c',
      _ => ch,
    };
    out.write(surface);
    prevVoiceless = _voiceless.contains(surface);
  }
  return out.toString();
}

/// Every realized surface of [suffix]'s template.
List<String> latinSuffixSurfaces(LatinSuffix suffix) =>
    _allSurfaces(suffix.template);

List<String> _allSurfaces(String template) {
  final set = <String>{};
  for (final endsVowel in [false, true]) {
    for (final hint in _hints) {
      for (final voiceless in [false, true]) {
        set.add(_realize(template, hint, voiceless, endsVowel));
      }
    }
  }
  set.remove('');
  return set.toList()..sort();
}

/// Realizes the Latin suffix [template] after [preceding], the text it is
/// attached to.
///
/// Harmony follows the last vowel of [preceding] in [latinAccentKey] space
/// (`â` counts as `a`), and D/C follow its written final letter, so `DAn`
/// after `kitâb` gives `dan` and after `et` gives `ten`. Without a vowel in
/// [preceding], A and I are realized as back vowels.
String realizeLatinSuffix(String template, String preceding) {
  final key = latinAccentKey(preceding);
  final last = key.isEmpty ? '' : key[key.length - 1];
  return _realize(template, _lastVowel(key) ?? 'a', _voiceless.contains(last),
      _vowels.contains(last));
}
