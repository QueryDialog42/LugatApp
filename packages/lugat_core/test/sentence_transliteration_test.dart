import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _dbPath = '../../data/build/lugat.db';

class _MemoryIndex implements DictionaryIndex {
  final Map<int, EntryFacts> entries = {};
  final Map<String, List<int>> keys = {};

  void add(EntryFacts e) {
    entries[e.id] = e;
    for (final text in {...e.latinForms, if (e.arabic != null) e.arabic!}) {
      for (final k in indexKeys(text).entries) {
        keys.putIfAbsent('${k.key.id}:${k.value}', () => []).add(e.id);
      }
    }
  }

  @override
  Iterable<int> lookup(KeyKind kind, String key) =>
      keys['${kind.id}:$key'] ?? const [];

  @override
  EntryFacts entry(int id) => entries[id]!;
}

EntryFacts _e(int id, String latin, String arabic, {int senses = 1}) =>
    EntryFacts(
      id: id,
      arabic: arabic,
      latinDisplay: latin,
      latinForms: [latin],
      senseCount: senses,
      formOrAltOf: false,
    );

SentenceTransliterator _over(List<EntryFacts> entries) {
  final index = _MemoryIndex();
  entries.forEach(index.add);
  final latin = {
    for (final e in entries)
      for (final f in e.latinForms) latinVoicingKey(f),
  };
  final arabic = {
    for (final e in entries)
      if (e.arabic != null) arabicRootKey(e.arabic!),
  };
  return SentenceTransliterator(DictionarySearch(
    index,
    QueryPlanner(
        latinRootExists: latin.contains, arabicRootExists: arabic.contains),
  ));
}

void main() {
  group('on a small index', () {
    final t = _over([
      _e(1, 'kitâb', 'کتاب', senses: 2),
      _e(2, 'Kitâbî', 'كتابی', senses: 0),
      _e(3, 'ben', 'بن'),
      _e(4, 'beñ', 'بك', senses: 0),
      _e(5, 'bu', 'بو'),
    ]);

    test('keeps spacing and maps punctuation to Ottoman', () {
      final r = t.transliterate('ben, bu?');
      expect(r.toOttoman, isTrue);
      expect(r.text, 'بن، بو؟');
      expect([for (final w in r.tokens) w.isWord], [true, false, true, false]);
    });

    test('maps punctuation back to Latin', () {
      expect(t.transliterate('بن، بو؟').text, 'ben, bu?');
    });

    test('an unknown word keeps its source text and is not found', () {
      final w = t.transliterate('ben Zeynep').tokens.last;
      expect(w.found, isFalse);
      expect(w.text, 'Zeynep');
    });

    test('a word in the target script passes through', () {
      final r = t.transliterate('ben قلم');
      expect(r.toOttoman, isFalse);
      expect(r.tokens.first.options, ['ben']);
      expect(r.tokens.last.found, isFalse);
    });

    test('an ambiguous word offers every spelling, best first', () {
      final w = t.transliterate('ben').tokens.single;
      expect(w.ambiguous, isTrue);
      expect(w.options, ['بن', 'بك']);
    });

    test('Ottoman alternatives are only DB spellings of the best word', () {
      final t = _over([
        _e(1, 'deñiz', 'دكز'),
        _e(2, 'de', 'ده', senses: 0),
        _e(3, 'evde', 'اوده', senses: 0),
        _e(4, 'Evmek', 'اومك', senses: 0),
        _e(5, 'gitmek', 'كیتمك'),
        _e(6, 'gitmek', 'كتمك', senses: 0),
        _e(7, 'Git', 'گيت', senses: 0),
      ]);
      expect(t.transliterate('denize').tokens.single.options, ['دكزه']);
      expect(t.transliterate('evde').tokens.single.options, ['اوده']);
      expect(
          t.transliterate('gittik').tokens.single.options, ['كیتدک', 'كتدک']);
    });

    test('seni is always the Turkish word (user rule)', () {
      final t = _over([
        _e(1, "Senî'", 'سنیع', senses: 0),
        _e(2, 'seni', 'سنی', senses: 0),
        _e(3, 'sen', 'سن'),
        _e(4, 'sual', 'سوال'),
        _e(5, 'su’âl', 'سؤال'),
      ]);
      for (final w in ['seni', 'Seni', 'senî']) {
        final token = t.transliterate(w).tokens.single;
        expect(token.options, ['سنی'], reason: w);
        expect(token.readings, ['seni'], reason: w);
      }
      expect(t.transliterate('sual').tokens.single.options, ['سوال', 'سؤال']);
    });

    test('onu is the pronoun o, in both directions', () {
      final t = _over([
        _e(1, 'o', 'او'),
        _e(2, 'Önü', 'اوڭی', senses: 0),
        _e(3, 'ev', 'او'),
        _e(4, 'şu', 'شو', senses: 0),
        _e(5, 'şuûn', 'شئون'),
      ]);
      List<String> options(String w) =>
          t.transliterate(w).tokens.single.options;
      expect(options('onu'), ['اونی']);
      expect(options('önü').first, 'اوڭی');
      expect(options('اونی'), ['onu', 'evini']);
      expect(options('اوندن').first, 'ondan');
      expect(options('شونی').first, 'şunu');
      expect(options('شئونك').first, 'şuûnun');
    });

    test('sana, bana, sizi and benden are the pronouns', () {
      final t = _over([
        _e(1, "san'a", 'صنعا'),
        _e(2, 'Sanâ', 'صناء', senses: 0),
        _e(3, 'saña', 'سكا', senses: 0),
        _e(4, 'bana', 'بانه'),
        _e(5, 'baña', 'بكا', senses: 0),
        _e(6, 'sızı', 'صیزی'),
        _e(7, 'siz', 'سز', senses: 0),
        _e(8, '-siz', 'ـسز', senses: 0),
        _e(9, 'ben', 'بن'),
        _e(10, 'bende', 'بنده', senses: 2),
        _e(11, 'sizde', 'سزده', senses: 0),
        _e(12, 'beñ', 'بك', senses: 0),
      ]);
      List<String> options(String w) =>
          t.transliterate(w).tokens.single.options;
      expect(options('sana'), ['سكا']);
      expect(options('Sana'), ['سكا']);
      expect(options('Sanâ'), contains('صناء'));
      expect(options("san'a").first, 'صنعا');
      expect(options('sana-i'), isNot(contains(startsWith('سك'))));
      expect(options('bana'), ['بكا']);
      expect(options('sizi'), ['سزی']);
      expect(options('sızı').first, 'صیزی');
      expect(options('benden'), ['بندن']);
      expect(options('sizden'), ['سزدن']);
      expect(options('bende'), ['بنده']);
      expect(options('سكا').first, 'saña');
      expect(options('سزی').first, 'sizi');
    });

    test('سنی reads seni first, then the other words (user rule)', () {
      final t = _over([
        _e(1, 'Sünnî', 'سنی', senses: 0),
        _e(2, 'Sinî', 'سنی', senses: 0),
        _e(3, 'seni', 'سنی', senses: 0),
        _e(4, 'sen', 'سن'),
      ]);
      for (final w in ['سنی', 'سنى']) {
        expect(
            t.transliterate(w).tokens.single.options, ['seni', 'Sünnî', 'Sinî'],
            reason: w);
      }
    });

    test('Latin readings of an Ottoman word keep every analysis', () {
      expect(
          t.transliterate('كتابى').tokens.single.options, ['Kitâbî', 'kitâbı']);
    });

    test('each Ottoman option has its Latin reading', () {
      final w = t.transliterate('ben').tokens.single;
      expect(w.readings, ['ben', 'beñ']);
      expect(
          t.transliterate('kitabım').tokens.single.readings.first, 'kitâbım');
    });

    test('Latin options and passed-through words have no reading', () {
      expect(t.transliterate('كتابى').tokens.single.readings,
          everyElement(isNull));
      expect(t.transliterate('ben قلم').tokens.first.readings, [null]);
    });

    test('an exact entry comes before a stripped root (user decision)', () {
      expect(
          t.transliterate('كتابى').tokens.single.options, ['Kitâbî', 'kitâbı']);
    });

    test('a vav on its own reads ve, the other readings follow', () {
      final t = _over([
        _e(1, 'vav', 'و'),
        _e(2, 've', 'و'),
        _e(3, 'kalem', 'قلم'),
      ]);
      final r = t.transliterate('قلم و قلم');
      expect(r.text, 'kalem ve kalem');
      expect(r.tokens[2].options, ['ve', 'ü', 'vav']);
      expect(t.transliterate('kalem ve kalem').text, 'قلم و قلم');
    });

    test('the Persian conjunction follows the word before the vav', () {
      final t = _over([
        _e(1, 've', 'و'),
        _e(2, 'aşk', 'عشق'),
        _e(3, 'muhabbet', 'محبت'),
        _e(4, 'leyl', 'لیل'),
        _e(5, 'nehâr', 'نهار'),
        _e(6, 'dânâ', 'دانا'),
        _e(7, 'bînâ', 'بینا'),
        _e(8, 'nâme', 'نامه'),
        _e(9, 'u', 'او'),
      ]);
      List<String> vav(String s) => t.transliterate(s).tokens[2].options;
      expect(vav('عشق و محبت'), ['ve', 'u']);
      expect(vav('لیل و نهار'), ['ve', 'ü']);
      expect(vav('دانا و بینا'), ['ve', 'vu']);
      expect(vav('نامه و دانا'), ['ve', 'vü']);
      expect(t.transliterate('عشق و').tokens.last.options, ['ve']);
      expect(t.transliterate('عشق و محبت').text, 'aşk ve muhabbet');
    });

    test('a Latin Persian conjunction is written as a vav', () {
      final t = _over([
        _e(1, 'aşk', 'عشق'),
        _e(2, 'muhabbet', 'محبت'),
        _e(3, 'dânâ', 'دانا'),
        _e(4, 'bînâ', 'بینا'),
        _e(5, 'u', 'او'),
      ]);
      expect(t.transliterate('aşk u muhabbet').text, 'عشق و محبت');
      expect(t.transliterate('aşk u muhabbet').tokens[2].options, ['و', 'او']);
      expect(t.transliterate('dânâ vü bînâ').text, 'دانا و بینا');
      expect(t.transliterate('Vü').tokens.single.readings, ['Vü']);
    });

    test('a word-final keheh shows as kaf only through ottomanDisplay', () {
      final r = t.transliterate('kitâb');
      expect(r.text, 'کتاب');
      expect(
          ottomanDisplay(_over([_e(1, 'pek', 'پک')]).transliterate('pek').text),
          'پك');
    });
  });

  group('Arabic article on a small index', () {
    final t = _over([
      _e(1, 'sahib', 'صاحب'),
      _e(2, 'Hayrât', 'خيرات', senses: 0),
      _e(3, 'hayret', 'حيرت'),
      _e(4, 'hasenât', 'حسنات'),
      _e(5, 'fî', 'فی'),
      _e(6, 'hakîka', 'حقيقه'),
      _e(7, 'dâr', 'دار'),
      _e(8, 'selâm', 'سلام'),
      _e(9, 'el', 'ال'),
      _e(10, 'nûr', 'نور'),
    ]);

    String sources(SentenceTransliteration r) =>
        [for (final w in r.tokens) w.source].join();

    test('a Latin construction is split into its words', () {
      const s = "Sahibü'l-Hayrât ve'l-hasenât.";
      final r = t.transliterate(s);
      expect(r.text, 'صاحب الخيرات والحسنات.');
      expect(sources(r), s);
      expect([
        for (final w in r.tokens)
          if (w.isWord) w.source
      ], [
        'Sahibü',
        "'l-Hayrât",
        "ve'l-hasenât"
      ]);
      expect(r.tokens.where((w) => w.isWord).every((w) => w.found), isTrue);
    });

    test('an Ottoman construction is joined with the connecting vowel', () {
      final r = t.transliterate('صاحب الخيرات والحسنات.');
      expect(r.text, "sahibü'l-Hayrât ve'l-hasenât.");
      expect(sources(r), 'صاحب الخيرات والحسنات.');
    });

    test('the connecting vowel follows vowel harmony', () {
      expect(t.transliterate('دار الخيرات').text, "dâru'l-Hayrât");
      expect(t.transliterate('نور الخيرات').text, "nûru'l-Hayrât");
    });

    test('a final long vowel is shortened before the article', () {
      expect(t.transliterate('فی الحقيقه').text, "fi'l-hakîka");
      expect(t.transliterate("fi'l-hakîka").text, 'فی الحقيقه');
    });

    test('sun letters assimilate the article in Latin only', () {
      expect(t.transliterate('دار السلام').text, "dâru's-selâm");
      expect(t.transliterate("Dârü's-selâm").text, 'دار السلام');
      expect(t.transliterate('es-selâm').text, 'السلام');
      expect(t.transliterate('السلام').text, 'es-selâm');
    });

    test('li and the article are written لل', () {
      expect(t.transliterate("li'l-hasenât").text, 'للحسنات');
      expect(t.transliterate('للحسنات').text, "li'l-hasenât");
    });

    test('ayn and hamza apostrophes are not articles', () {
      expect(parseLatinArticle("va'z-ı"), isNull);
      expect(parseLatinArticle("Ka'b-ı"), isNull);
      expect(parseLatinArticle("Murabba'a-i"), isNull);
      expect(parseLatinArticle("Dârü'r-selâm"), isNull);
      expect(t.transliterate("Ka'b-ı").tokens, hasLength(1));
    });

    test('a word that is in the dictionary is not read as an article', () {
      final w = t.transliterate('اللر').tokens.single;
      expect(w.options.first, 'eller');
      expect(w.options, isNot(contains(startsWith("'"))));
    });

    test('an article word does not link to an inflected word', () {
      expect(t.transliterate('اللر الخيرات').text, 'eller el-Hayrât');
    });

    test('an unknown part keeps its source text, the rest is spelled', () {
      final r = t.transliterate("Sahibü'l-Zeynep");
      expect(r.tokens.first.text, 'صاحب');
      expect(r.tokens.last.found, isFalse);
      expect(r.tokens.last.text, "'l-Zeynep");
    });

    test('an exact hit comes before a root with a foreign suffix', () {
      expect(t.spell('hayrât', toOttoman: true).first.text, 'خيرات');
    });

    test('each article option reads with its article', () {
      final r = t.transliterate("Sahibü'l-Hayrât ve'l-hasenât");
      final words = r.tokens.where((w) => w.isWord).toList();
      expect(words[1].readings.first, 'el-Hayrât');
      expect(words[2].readings.first, "ve'l-hasenât");
    });
  });

  group('Persian izafet on a small index', () {
    final t = _over([
      _e(1, 'edebiyât', 'ادبیات'),
      _e(2, 'cedîde', 'جدیده'),
      _e(3, 'nâme', 'نامه'),
      _e(4, 'hümâyûn', 'همایون'),
      _e(5, 'ma\'nâ', 'معنی'),
      _e(6, 'temâşâ', 'تماشا'),
      _e(7, 'serây', 'سرای'),
      _e(8, 'emr', 'امر'),
    ]);

    test('after a consonant the izafet is not written', () {
      expect(t.transliterate('edebiyât-ı cedîde').text, 'ادبیات جدیده');
      expect(t.transliterate('emr-i').tokens.single.readings, ['emr-i']);
    });

    test('a silent h stays, then ۀ is offered', () {
      final w = t.transliterate('nâme-i hümâyûn').tokens.first;
      expect(w.options, ['نامه', 'نامۀ']);
      expect(w.readings, ['nâme-i', 'nâme-i']);
    });

    test('after ا a ی is written, and a final ی read â becomes ای', () {
      expect(t.transliterate('temâşâ-yı').text, 'تماشای');
      expect(t.transliterate("ma'nâ-yı").text, 'معنای');
    });

    test('a written izafet is read in Latin', () {
      expect(t.transliterate('نامۀ همایون').text, 'nâme-i hümâyûn');
      expect(t.transliterate('نامهٔ').text, 'nâme-i');
      expect(t.transliterate('تماشای').text, 'temâşâ-yı');
    });

    test('an izafet that is not written is not added', () {
      expect(t.transliterate('ادبیات جدیده').text, 'edebiyât cedîde');
    });

    test('a word ending in ای keeps its own reading first', () {
      expect(t.transliterate('سرای').tokens.single.options.first, 'serây');
    });

    test('an unwritten izafet on a silent h is the last option', () {
      final r = t.transliterate('نامه همایون');
      expect(r.text, 'nâme hümâyûn');
      expect(r.tokens.first.options.last, 'nâme-i');
      expect(t.transliterate('نامه').tokens.single.options,
          isNot(contains('nâme-i')));
    });

    test('pure functions', () {
      expect(parseLatinIzafet('edebiyât-ı')!.head, 'edebiyât');
      expect(parseLatinIzafet('ma\'nâ-yı')!.suffix, '-yı');
      expect(parseLatinIzafet('kitâb'), isNull);
      expect(arabicIzafetHead('ادبیات'), isNull);
      expect(latinIzafetForm('edebiyât', 'ادبیات'), 'edebiyât-ı');
      expect(latinIzafetForm('emr', 'امر'), 'emr-i');
      expect(latinIzafetForm('saha', 'ساحه'), 'saha-i');
      expect(latinIzafetForm('semâ', 'سما'), 'semâ-yı');
    });
  });

  group('test sentence fixes on a small index', () {
    final t = _over([
      _e(1, 'Mağfûr', 'مغفور'),
      _e(2, 'Mağfûrun Leh', 'مغفور له', senses: 0),
      _e(3, 'leh', 'له'),
      _e(4, 'ebed', 'ابد'),
      _e(5, 'Nisbeten', 'نسبة'),
      _e(6, 'han', 'خان', senses: 0),
      _e(7, 'hâin', 'خائن'),
      _e(8, 'rûh', 'روح'),
      _e(9, 'dîn', 'دین'),
      _e(10, 'Fâtiha', 'فاتحه'),
      _e(11, 'beden', 'بدن'),
    ]);

    test('two words the dictionary has as one headword are joined', () {
      final r = t.transliterate('مغفورٌ له خان');
      expect(r.text, 'Mağfûrun Leh han');
      expect(r.tokens.first.source, 'مغفورٌ له');
      expect(t.transliterate('روح و خان').tokens.length, 5);
    });

    test('a written tenvin is read on the head', () {
      expect(t.transliterate('مغفورٌ').tokens.single.options,
          ['Mağfûrun', 'Mağfûr']);
      expect(t.transliterate('ابداً').text, 'ebeden');
      expect(t.transliterate('بدناً').text, 'bedenen');
      expect(t.transliterate('نسبةً').text, 'Nisbeten');
      expect(t.transliterate('مغفور').text, 'Mağfûr');
    });

    test('an exact spelling comes before a normalized one', () {
      expect(t.transliterate('خان').tokens.single.options, ['han', 'hâin']);
    });

    test('a joined içün reads with the possessive vowel', () {
      expect(t.transliterate('روحیچون').text, 'rûhıyçün');
      expect(t.transliterate('دینیچون').text, 'dîniyçün');
      expect(t.transliterate('rûhiyçün').text, 'روحیچون');
      expect(t.transliterate('rûhıyçün').tokens.single.readings, ['rûhıyçün']);
    });

    test('a built reading does not take a linked article', () {
      expect(t.transliterate('روحیچون الفاتحه').text, 'rûhıyçün el-Fâtiha');
      expect(t.transliterate('روح الفاتحه').text, "rûhu'l-Fâtiha");
    });

    test('pure functions', () {
      expect(parseArabicTenvin('ابداً')?.head, 'ابد');
      expect(parseArabicTenvin('ابدًا')?.head, 'ابد');
      expect(parseArabicTenvin('مغفورٌ')?.mark, '\u064C');
      expect(parseArabicTenvin('مغفور'), isNull);
      expect(latinTenvinForm('mağfûr', 'مغفور', '\u064C'), 'mağfûrun');
      expect(latinTenvinForm('mülk', 'ملك', '\u064C'), 'mülkün');
      expect(latinTenvinForm('kalb', 'قلب', '\u064D'), 'kalbın');
      expect(latinTenvinForm('nisbe', 'نسبة', '\u064B'), 'nisbeten');
      expect(parseArabicIcun('روحیچون')?.head, 'روح');
      expect(parseArabicIcun('یچون'), isNull);
      expect(parseLatinIcun('rûhiyçün')?.head, 'rûh');
      expect(parseLatinIcun('için'), isNull);
      expect(latinIcunForm('rûh'), 'rûhıyçün');
    });
  });

  group('on the real DB', () {
    final skip = File(_dbPath).existsSync()
        ? false
        : 'missing $_dbPath; run tools/pipeline/04_build_db.py';
    late Database db;
    late SqliteDictionaryIndex index;
    late SentenceTransliterator t;

    setUpAll(() {
      if (skip != false) return;
      db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
      index = SqliteDictionaryIndex(db);
      t = SentenceTransliterator(index.search());
    });

    tearDownAll(() {
      if (skip != false) return;
      index.close();
      db.close();
    });

    test('Ottoman sentence to Latin', () {
      final r = t.transliterate('كتابى براقمشدم.');
      expect(r.text, 'Kitâbî bırakmıştım.');
      expect(r.tokens.first.options, contains('kitâbı'));
    }, skip: skip);

    test('the Arabic article in both directions', () {
      expect(t.transliterate("Sahibü'l-Hayrât ve'l-hasenât.").text,
          'صاحب الخيرات والحسنات.');
      expect(t.transliterate('صاحب الخيرات والحسنات.').text,
          "sahibü'l-Hayrât ve'l-hasenât.");
      expect(t.transliterate('فی الحقيقه').text, 'filhakîka');
    }, skip: skip);

    test('the Persian izafet', () {
      expect(t.transliterate('edebiyât-ı cedîde').text, 'ادبیات جدیده');
      expect(t.transliterate('nâme-i hümâyûn').tokens.first.options,
          containsAllInOrder(['نامه', 'نامۀ']));
      expect(t.transliterate("ma'nâ-yı").text, 'معنای');
      expect(t.transliterate('نامۀ همایون').text, 'Nâme-i hümâyûn');
    }, skip: skip);

    test('a vav on its own is ve', () {
      expect(t.transliterate('كتاب و قلم').tokens[2].options.first, 've');
    }, skip: skip);

    test('the Persian conjunction in both directions', () {
      expect(
          t.transliterate('عشق و محبت').tokens[2].options.take(2), ['ve', 'u']);
      expect(t.transliterate('دانا و بينا').tokens[2].options.take(2),
          ['ve', 'vu']);
      expect(t.transliterate('leyl ü nehâr').text, 'ليل و نهار');
      expect(t.transliterate('dânâ vü bînâ').text, 'دانا و بينا');
    }, skip: skip);

    test('a phrase the dictionary has keeps its headword', () {
      expect(t.transliterate('دار السلام').tokens.single.options,
          contains("Dâru's-Selâm"));
    }, skip: skip);

    test('Turkish el before a suffix is not an article', () {
      expect(t.transliterate('اللرينى').tokens.single.options,
          contains('ellerini'));
      expect(
          t.transliterate('اللرينى العقول').text, startsWith('âllarını el-'));
    }, skip: skip);

    test('the test sentence reads word for word (user example)', () {
      const expected = "Sâhibü'l-hayrât ve'l-hasenât merhûm ve "
          'mağfurun-leh Gâzi Sultân Süleyman Han rûhiyçün el-fâtiha';
      final r = t.transliterate('صاحب الخیرات والحسنات مرحوم و مغفورٌ له '
          'غازی سلطان سلیمان خان روحیچون الفاتحه');
      List<String> words(String s) =>
          [for (final w in s.split(RegExp(r'[\s-]+'))) latinAsciiKey(w)];
      expect(words(r.text), words(expected));
    }, skip: skip);

    test('Latin sentence to Ottoman', () {
      final r = t.transliterate('Kitabı buraya');
      expect(r.text, 'كتابی بورایه');
      expect(r.tokens.every((w) => w.found), isTrue);
    }, skip: skip);

    test('a suffix a is elif inside the word, he only at its end (user rule)',
        () {
      expect(t.transliterate('Kitâbı okuyacak').text, 'كتابی اوقویاجق');
      expect(t.transliterate('yazamadı').text, 'یازامادی');
      expect(t.transliterate('kitâba').text, 'کتابه');
    }, skip: skip);

    test('verb readings before a noun with the copula, aorist by its vowel',
        () {
      expect(t.transliterate('baktı').text, 'باقدی');
      expect(t.transliterate('kalır').text, 'قالیر');
      expect(t.transliterate('okuyabilirsiniz').text, 'اوقویابیلیرسکز');
    }, skip: skip);
  });
}
