const Map<String, String> _posLabels = {
  'noun': 'İsim',
  'adj': 'Sıfat',
  'adv': 'Zarf',
  'verb': 'Fiil',
  'name': 'Özel ad',
  'character': 'Harf',
  'suffix': 'Ek',
  'prefix': 'Önek',
  'pron': 'Zamir',
  'intj': 'Ünlem',
  'num': 'Sayı',
  'postp': 'Edat',
  'prep': 'Edat',
  'conj': 'Bağlaç',
  'particle': 'Edat',
  'phrase': 'Söz öbeği',
  'proverb': 'Atasözü',
  'det': 'Belirteç',
};

/// Placeholder shown where the source has no value.
const String missing = '—';

/// Turkish label for a source word-class code; the code itself if unknown.
String posLabel(String? pos) =>
    pos == null ? missing : (_posLabels[pos] ?? pos);
