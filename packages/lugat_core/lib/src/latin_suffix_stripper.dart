import 'latin_normalizer.dart';
import 'latin_suffixes.dart';
import 'suffix_types.dart';

const Set<String> _vowels = {'a', 'e', 'ı', 'i', 'o', 'ö', 'u', 'ü'};
const Set<String> _backVowels = {'a', 'ı', 'o', 'u'};
const Set<String> _voiceless = {'f', 's', 't', 'k', 'ç', 'ş', 'h', 'p'};
const List<String> _hints = ['a', 'e', 'u', 'ü'];
const Set<int> _apostrophes = {0x27, 0x60, 0xB4, 0x2BC, 0x2018, 0x2019};

/// Rule-based suffix stripper for Latin transcriptions.
///
/// Works in [latinAccentKey] space and only returns roots accepted by
/// [exists].
class LatinSuffixStripper {
  /// Root validator in accent-key space.
  final RootExists exists;

  /// Maximum number of suffixes stripped from one word.
  final int maxSuffixes;

  /// Minimum root length in characters.
  final int minRootLength;

  final Map<LatinSuffix, List<String>> _surfaces = {
    for (final s in latinNominalSuffixes) s: _allSurfaces(s.template),
  };

  /// Creates a stripper validating roots with [exists].
  LatinSuffixStripper(
    this.exists, {
    this.maxSuffixes = 4,
    this.minRootLength = 2,
  });

  /// Returns validated root candidates for [word], best first.
  List<StripCandidate> analyze(String word) {
    final key = latinAccentKey(word);
    if (key.isEmpty) return const [];
    final ctx = _Context(key, _apostropheBoundary(word, key));
    _search(ctx, key, 0, const [], needPoss3: false, outerVowel: false);
    var out = ctx.best.values.toList();
    if (out.any((c) => c.apostrophe)) {
      out = out.where((c) => c.apostrophe).toList();
    }
    return out..sort(_compare);
  }

  void _search(
    _Context ctx,
    String form,
    int minSlot,
    List<_Step> outerSteps, {
    required bool needPoss3,
    required bool outerVowel,
  }) {
    if (outerSteps.length >= maxSuffixes) return;
    for (final suffix in latinNominalSuffixes) {
      if (suffix.slot.index < minSlot) continue;
      if (needPoss3 && !suffix.poss3) continue;
      if (suffix.vowelFollows && !outerVowel) continue;
      for (final step in _match(form, suffix)) {
        final steps = [...outerSteps, step];
        if (!suffix.needsPoss3) _emit(ctx, step.stem, steps);
        final nextMin = suffix.slot == LatinSlot.derivational
            ? suffix.slot.index
            : suffix.slot.index + 1;
        _search(ctx, step.stem, nextMin, steps,
            needPoss3: suffix.needsPoss3,
            outerVowel: _vowels.contains(step.surface[0]));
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
        yield _Step(stem, surface, rules, violation: false);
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
        continue;
      }
      yield _Step(stem, surface, rules, violation: true);
    }
  }

  void _emit(_Context ctx, String stem, List<_Step> outerSteps) {
    final inner = outerSteps.reversed.toList();
    final aligned = ctx.boundary == stem.length;
    final vowelSuffix = _vowels.contains(inner.first.surface[0]);
    for (final (root, repairs) in _rootVariants(stem, vowelSuffix)) {
      if (root.runes.length < minRootLength || _lastVowel(root) == null) {
        continue;
      }
      if (root == ctx.input || !exists(root)) continue;
      final candidate = StripCandidate(
        root: root,
        suffixes: [for (final s in inner) s.surface],
        rules: [
          if (aligned) 'apostrophe',
          ...repairs,
          for (final s in inner) ...s.rules,
        ],
        harmonyViolation: inner.any((s) => s.violation),
        apostrophe: aligned,
      );
      final previous = ctx.best[root];
      if (previous == null || _compare(candidate, previous) < 0) {
        ctx.best[root] = candidate;
      }
    }
  }
}

class _Context {
  final String input;
  final int? boundary;
  final Map<String, StripCandidate> best = {};

  _Context(this.input, this.boundary);
}

class _Step {
  final String stem;
  final String surface;
  final List<String> rules;
  final bool violation;

  _Step(this.stem, this.surface, this.rules, {required this.violation});
}

int? _apostropheBoundary(String word, String key) {
  final runes = word.runes.toList();
  final positions = [
    for (var i = 0; i < runes.length; i++)
      if (_apostrophes.contains(runes[i])) i,
  ];
  if (positions.length != 1) return null;
  final left = latinAccentKey(String.fromCharCodes(runes, 0, positions.single));
  if (left.isEmpty || left.length >= key.length || !key.startsWith(left)) {
    return null;
  }
  return left.length;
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

int _compare(StripCandidate a, StripCandidate b) {
  if (a.apostrophe != b.apostrophe) return a.apostrophe ? -1 : 1;
  if (a.harmonyViolation != b.harmonyViolation) {
    return a.harmonyViolation ? 1 : -1;
  }
  var c = a.suffixes.length.compareTo(b.suffixes.length);
  if (c != 0) return c;
  c = b.root.length.compareTo(a.root.length);
  if (c != 0) return c;
  c = a.root.compareTo(b.root);
  if (c != 0) return c;
  c = a.suffixes.join('+').compareTo(b.suffixes.join('+'));
  if (c != 0) return c;
  return a.rules.join('+').compareTo(b.rules.join('+'));
}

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
