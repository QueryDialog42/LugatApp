import 'latin_suffix_stripper.dart';
import 'latin_suffixes.dart';
import 'skeleton.dart';
import 'suffix_types.dart';

/// One skeleton analysis: a root skeleton and the suffix skeletons after it.
class SkeletonCandidate {
  /// The root's consonant skeleton, in [latinSkeleton] full space.
  final String rootSkeleton;

  /// Suffix skeletons, innermost first.
  final List<String> suffixes;

  /// Rule ids applied, innermost first.
  final List<String> rules;

  /// Creates a candidate.
  const SkeletonCandidate({
    required this.rootSkeleton,
    required this.suffixes,
    required this.rules,
  });

  /// The same analysis as a [StripCandidate], for Ottoman spelling.
  StripCandidate toStripCandidate() => StripCandidate(
        root: rootSkeleton,
        suffixes: suffixes,
        rules: rules,
      );

  @override
  String toString() =>
      'SkeletonCandidate($rootSkeleton + ${suffixes.join('+')})';
}

class _SuffixSkeleton {
  final LatinSuffix suffix;
  final String surface;

  const _SuffixSkeleton(this.suffix, this.surface);
}

final Map<String, List<_SuffixSkeleton>> _bySkeleton = () {
  final map = <String, List<_SuffixSkeleton>>{};
  for (final s in latinSuffixes) {
    for (final surface in latinSuffixSurfaces(s)) {
      final skeleton = latinSkeleton(surface).full;
      if (skeleton.isEmpty) continue;
      map.putIfAbsent(skeleton, () => []).add(_SuffixSkeleton(s, surface));
    }
  }
  return map;
}();

/// Strips suffix skeletons from [querySkeleton] and keeps the analyses whose
/// root skeleton is accepted by [exists].
///
/// This is how a consonant-only query such as `ktbmdn` reaches the root
/// `ktb`: the suffixes are matched as skeletons, so no vowel is needed.
List<SkeletonCandidate> stripSkeleton(
  String querySkeleton, {
  required RootExists exists,
  int maxSuffixes = 3,
  int minRootLength = 3,
}) {
  final best = <String, SkeletonCandidate>{};
  void search(String form, int minSlot, List<_Step> steps, _Flags flags) {
    if (steps.isNotEmpty && form.length >= minRootLength && exists(form)) {
      final inner = steps.reversed.toList();
      final candidate = SkeletonCandidate(
        rootSkeleton: form,
        suffixes: [for (final s in inner) s.surface],
        rules: [for (final s in inner) s.suffix.rule],
      );
      final key = '${candidate.rootSkeleton}\u0000${candidate.rules.join('+')}';
      best.putIfAbsent(key, () => candidate);
    }
    if (steps.length >= maxSuffixes) return;
    for (final entry in _bySkeleton.entries) {
      if (!form.endsWith(entry.key)) continue;
      final stem = form.substring(0, form.length - entry.key.length);
      if (stem.length < minRootLength) continue;
      for (final match in entry.value) {
        if (!_allows(match.suffix, steps, minSlot, flags)) continue;
        search(
          stem,
          _nextMinSlot(match.suffix),
          [...steps, _Step(match.suffix, match.surface)],
          flags.after(match.suffix),
        );
      }
    }
  }

  search(querySkeleton, 0, const [], const _Flags());
  final out = best.values.toList()
    ..sort((a, b) {
      final byCount = a.suffixes.length.compareTo(b.suffixes.length);
      if (byCount != 0) return byCount;
      final byRoot = b.rootSkeleton.length.compareTo(a.rootSkeleton.length);
      if (byRoot != 0) return byRoot;
      return a.rules.join('+').compareTo(b.rules.join('+'));
    });
  return out;
}

class _Step {
  final LatinSuffix suffix;
  final String surface;

  const _Step(this.suffix, this.surface);
}

class _Flags {
  final bool kiUsed;
  final bool nominal;
  final bool verbal;
  final bool foreign;

  const _Flags({
    this.kiUsed = false,
    this.nominal = false,
    this.verbal = false,
    this.foreign = false,
  });

  _Flags after(LatinSuffix s) => _Flags(
        kiUsed: kiUsed || s.slot == SuffixSlot.ki,
        nominal: nominal ||
            (s.slot.index >= SuffixSlot.caseMarker.index &&
                s.slot.index <= SuffixSlot.derivational.index &&
                s.rule != 'der-lAs'),
        verbal: verbal ||
            s.slot.index >= SuffixSlot.nominalizer.index ||
            s.rule == 'der-lAs',
        foreign: foreign || s.foreign,
      );
}

int _nextMinSlot(LatinSuffix s) => switch (s.slot) {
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

bool _allows(
  LatinSuffix s,
  List<_Step> steps,
  int minSlot,
  _Flags flags,
) {
  if (s.slot.index < minSlot) return false;
  if (s.person == PersonKind.short || s.person == PersonKind.verbBase) {
    return false;
  }
  if (s.slot == SuffixSlot.ki && !s.direct) return false;
  final outer = steps.isEmpty ? null : steps.last.suffix;
  if (outer != null) {
    if (outer.needsPoss3 && !s.poss3) return false;
    if (outer.direct) return false;
    if (s.needsOuterNeg && outer.rule != 'neg' && outer.rule != 'neg-aor') {
      return false;
    }
  } else if (s.needsOuterNeg) {
    return false;
  }
  if (s.slot == SuffixSlot.ki && flags.kiUsed) return false;
  if (s.slot == SuffixSlot.tense && flags.nominal) return false;
  if (flags.foreign && s.slot.index >= SuffixSlot.nominalizer.index) {
    return false;
  }
  if ((s.slot == SuffixSlot.negation || s.slot == SuffixSlot.voice) &&
      steps.isNotEmpty &&
      !flags.verbal) {
    return false;
  }
  return true;
}
