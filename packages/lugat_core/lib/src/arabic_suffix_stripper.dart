import 'arabic_normalizer.dart';
import 'arabic_suffixes.dart';
import 'suffix_types.dart';

const List<String> _infinitives = ['مک', 'مق'];

const Map<String, String> _hardened = {
  'د': 'ت',
  'غ': 'ق',
  'ج': 'چ',
  'ب': 'پ',
};

const Set<String> _repairRules = {
  'progressive-narrowing',
  'softening-reversal',
  'final-he-restore',
  'singular-restore',
};

/// Rule-based suffix stripper for Arabic-script Ottoman words.
///
/// Works in [arabicRootKey] space on written orthography: no vowel harmony
/// or consonant softening. Only returns roots accepted by [exists]. Verb
/// roots are validated and returned as infinitives (stem + مک or مق).
class ArabicSuffixStripper {
  /// Root validator in [arabicRootKey] space.
  final RootExists exists;

  /// Maximum number of suffixes stripped from one word.
  final int maxSuffixes;

  /// Minimum root length in letters, excluding the infinitive ending.
  final int minRootLength;

  final Map<ArabicSuffix, List<String>> _surfaces = {
    for (final s in arabicSuffixes)
      s: {for (final x in s.surfaces) arabicRootKey(x)}.toList()..sort(),
  };

  /// Creates a stripper validating roots with [exists].
  ArabicSuffixStripper(
    this.exists, {
    this.maxSuffixes = 15,
    this.minRootLength = 2,
  });

  /// Returns validated root candidates for [word], best first.
  List<StripCandidate> analyze(String word) {
    final key = arabicRootKey(word);
    if (key.isEmpty) return const [];
    final best = <String, _Entry>{};
    _search(key, best, _State.initial(key));
    final entries = best.values.toList()..sort(_compareEntries);
    return [for (final e in entries) e.candidate];
  }

  /// Returns a root analysis of a completion of [word] when its last
  /// letters are the start of a suffix that is not finished yet, or null.
  ///
  /// Each tail of at most [maxTail] letters is completed with every suffix
  /// surface that starts with it, and the completed word must strip to a
  /// root whose outermost suffix holds every added letter and at least one
  /// typed letter, with the same suffix order and harmony rules as
  /// [analyze]. So `یاپیو` completes to `یاپیور`,
  /// while a tail that no suffix starts with
  /// gives null. Nothing is looked up for the unfinished word itself.
  StripCandidate? completion(String word, {int maxTail = 5}) {
    final key = arabicRootKey(word);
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
    final key = arabicRootKey(word);
    final best = <String, _Entry>{};
    _search(key, best, _State.initial(key), minOuter: minOuter);
    return best.isNotEmpty;
  }

  late final List<String> _completions = {
    for (final list in _surfaces.values) ...list,
  }.where((s) => s.isNotEmpty).toList()
    ..sort((a, b) => a.length.compareTo(b.length));

  void _search(String input, Map<String, _Entry> best, _State st,
      {int minOuter = 0}) {
    if (st.steps.length >= maxSuffixes) return;
    for (final suffix in arabicSuffixes) {
      if (!st.allows(suffix)) continue;
      for (final surface in _surfaces[suffix]!) {
        if (surface.length < minOuter ||
            st.form.length <= surface.length ||
            !st.form.endsWith(surface)) {
          continue;
        }
        final stem = st.form.substring(0, st.form.length - surface.length);
        final next = st.after(_Step(suffix, stem, surface));
        if (_canEmit(suffix)) _emit(input, best, next);
        _search(input, best, next);
      }
    }
  }

  void _emit(String input, Map<String, _Entry> best, _State st) {
    final inner = st.steps.reversed.toList();
    final stem = st.form;
    if (stem.runes.length < minRootLength) return;
    final stems = [
      ..._stemVariants(stem),
      if (st.verbal && inner.first.suffix.rule == 'prog')
        for (final v in ['ه', 'ا'])
          ('$stem$v', const ['progressive-narrowing']),
    ];
    final roots = st.verbal
        ? [
            for (final (s, r) in stems)
              for (final inf in _infinitives) (s + inf, r),
          ]
        : [
            ...stems,
            for (final tail in inner.first.suffix.restore)
              (stem + tail, const ['singular-restore']),
          ];
    for (final (root, repairs) in roots) {
      if (root == input || !exists(root)) continue;
      final candidate = StripCandidate(
        root: root,
        suffixes: [for (final s in inner) s.surface],
        rules: [
          ...repairs,
          if (st.verbal) 'verb-infinitive',
          for (final s in inner) s.suffix.rule,
        ],
      );
      final entry =
          _Entry(candidate, [for (final s in st.steps) s.suffix.slot.index]);
      final previous = best[root];
      if (previous == null || _compareEntries(entry, previous) < 0) {
        best[root] = entry;
      }
    }
  }
}

List<(String, List<String>)> _stemVariants(String stem) {
  final head = stem.substring(0, stem.length - 1);
  final last = stem[stem.length - 1];
  final hard = _hardened[last];
  return [
    (stem, const <String>[]),
    if (hard != null) ('$head$hard', const ['softening-reversal']),
    if (last == 'ا' && head.length >= 2)
      ('${head}ه', const ['final-he-restore']),
  ];
}

int _repairCount(StripCandidate c) =>
    c.rules.where(_repairRules.contains).length;

bool _canEmit(ArabicSuffix s) =>
    !s.needsPoss3 &&
    s.slot != SuffixSlot.ki &&
    s.person != PersonKind.short &&
    s.person != PersonKind.verbBase;

class _Entry {
  final StripCandidate candidate;
  final List<int> slots;

  _Entry(this.candidate, this.slots);
}

class _Step {
  final ArabicSuffix suffix;
  final String stem;
  final String surface;

  _Step(this.suffix, this.stem, this.surface);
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

  bool allows(ArabicSuffix s) {
    if (s.slot.index < minSlot) return false;
    final outer = steps.isEmpty ? null : steps.last.suffix;
    if (outer == null) {
      if (s.beforeProg || s.needsOuter || s.needsOuterNeg) return false;
    } else {
      if (outer.needsPoss3 && !s.poss3) return false;
      if (outer.slot == SuffixSlot.ki &&
          !s.rule.startsWith('loc') &&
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
    }
    if (s.slot == SuffixSlot.ki && kiUsed) return false;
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
      SuffixSlot.nominalizer => SuffixSlot.negation.index,
      SuffixSlot.tense =>
        s.negIncluded ? SuffixSlot.voice.index : SuffixSlot.negation.index,
      SuffixSlot.negation => SuffixSlot.voice.index,
      SuffixSlot.voice => SuffixSlot.voice.index,
      _ => s.slot.index + 1,
    };
    final isNominal = s.slot.index >= SuffixSlot.caseMarker.index &&
        s.slot.index <= SuffixSlot.derivational.index;
    return _State(step.stem, nextMin, [...steps, step],
        kiUsed: kiUsed || s.slot == SuffixSlot.ki,
        nominal: nominal || isNominal,
        verbal: verbal || s.slot.index >= SuffixSlot.nominalizer.index,
        foreign: foreign || s.foreign);
  }
}

int _compareEntries(_Entry x, _Entry y) {
  final a = x.candidate;
  final b = y.candidate;
  final fa = a.rules.any(arabicForeignRules.contains);
  final fb = b.rules.any(arabicForeignRules.contains);
  if (fa != fb) return fa ? 1 : -1;
  var c = a.suffixes.length.compareTo(b.suffixes.length);
  if (c != 0) return c;
  c = b.root.length.compareTo(a.root.length);
  if (c != 0) return c;
  c = a.root.compareTo(b.root);
  if (c != 0) return c;
  c = _repairCount(a).compareTo(_repairCount(b));
  if (c != 0) return c;
  for (var i = 0; i < x.slots.length && i < y.slots.length; i++) {
    c = y.slots[i].compareTo(x.slots[i]);
    if (c != 0) return c;
  }
  c = a.suffixes.join('+').compareTo(b.suffixes.join('+'));
  if (c != 0) return c;
  return a.rules.join('+').compareTo(b.rules.join('+'));
}
