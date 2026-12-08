import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

LatinSuffixStripper _stripper(Set<String> roots,
        {int maxSuffixes = 4, int minRootLength = 2}) =>
    LatinSuffixStripper({for (final r in roots) latinVoicingKey(r)}.contains,
        maxSuffixes: maxSuffixes, minRootLength: minRootLength);

const Set<String> _roots = {'kalem', 'kapı', 'kitap', 'ev', 'göz'};

void main() {
  final stripper = _stripper(_roots);

  group('nominal inflection', () {
    test('kalemden -> kalem', () {
      final c = stripper.analyze('kalemden').first;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['den']);
      expect(c.rules, ['abl']);
      expect(c.harmonyViolation, isFalse);
      expect(c.apostrophe, isFalse);
    });

    test('kalemlerimizden -> kalem with ler, imiz, den', () {
      final c = stripper.analyze('kalemlerimizden').first;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['ler', 'imiz', 'den']);
      expect(c.rules, ['plural', 'poss1pl', 'abl']);
    });

    test('kapıyı -> kapı with buffer y', () {
      final c = stripper.analyze('kapıyı').single;
      expect(c.root, 'kapı');
      expect(c.suffixes, ['yı']);
      expect(c.rules, ['acc', 'buffer-y']);
    });

    test('evinden -> ev via pronominal n', () {
      final c = stripper.analyze('evinden').first;
      expect(c.root, 'ev');
      expect(c.suffixes, ['i', 'nden']);
      expect(c.rules, ['poss3sg', 'abl', 'buffer-n']);
    });

    test('kapıdaydı -> kapı with copula past', () {
      final c = stripper.analyze('kapıdaydı').single;
      expect(c.root, 'kapı');
      expect(c.suffixes, ['da', 'ydı']);
      expect(c.rules, ['loc', 'cop-past', 'buffer-y']);
    });

    test('derivational suffixes stack', () {
      final c = stripper.analyze('gözlükçülüğü').first;
      expect(c.root, 'göz');
      expect(c.suffixes, ['lük', 'çü', 'lüğ', 'ü']);
    });

    test('uppercase and circumflex input is normalized', () {
      expect(stripper.analyze('KAPIYI').single.root, 'kapı');
    });
  });

  group('harmony and voicing', () {
    test('strict harmony has no violation', () {
      expect(stripper.analyze('kitapta').single.harmonyViolation, isFalse);
    });

    test('wrong vowel harmony is accepted but flagged', () {
      final c = stripper.analyze('kalemdan').single;
      expect(c.root, 'kalem');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, ['abl', 'harmony-relaxed']);
    });

    test('unassimilated D is accepted but flagged', () {
      final c = stripper.analyze('kitapda').single;
      expect(c.root, 'kitap');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, ['loc', 'voicing-relaxed']);
    });
  });

  group('rejections', () {
    test('exact headword returns empty list', () {
      expect(stripper.analyze('kalem'), isEmpty);
    });

    test('foreign suffix never wraps verbal morphology: gelmeât', () {
      final s = _stripper({'kelime', 'gelmek'});
      expect(s.analyze('gelmeât'), isEmpty);
      expect(s.analyze('kelimât').map((c) => c.root), ['kelime']);
    });

    test('nonsense returns empty list', () {
      expect(stripper.analyze('xqzzt'), isEmpty);
      expect(stripper.analyze('kalemxyz'), isEmpty);
      expect(stripper.analyze(''), isEmpty);
    });

    test('no blind truncation: only morpheme boundaries are queried', () {
      final queried = <String>{};
      final s = LatinSuffixStripper((k) {
        queried.add(k);
        return true;
      });
      s.analyze('kalemden');
      expect(queried, isNot(contains('kalemd')));
      expect(queried, isNot(contains('kal')));
      expect(queried, isNot(contains('ka')));
      expect(queried, isNot(contains('kalemden')));
    });

    test('root that is only a truncation is never returned', () {
      expect(_stripper({'kalemd', 'kal', 'ka'}).analyze('kalemden'), isEmpty);
    });

    test('pronominal n requires a third-person possessive', () {
      expect(stripper.analyze('kalemnden'), isEmpty);
    });

    test('buffer y requires a vowel-final stem', () {
      expect(stripper.analyze('kalemyi'), isEmpty);
    });

    test('maxSuffixes is honored', () {
      expect(_stripper(_roots, maxSuffixes: 2).analyze('kalemlerimizden'),
          isEmpty);
    });

    test('minRootLength is honored', () {
      expect(stripper.analyze('evde').single.root, 'ev');
      expect(_stripper(_roots, minRootLength: 3).analyze('evde'), isEmpty);
    });
  });

  group('ordering', () {
    test('fewer suffixes rank first and roots are unique', () {
      final result = _stripper({'kalem', 'kale'}).analyze('kalemden');
      expect(result.map((c) => c.root), ['kalem', 'kale']);
      expect(result[1].suffixes, ['m', 'den']);
    });

    test('violations rank after strict analyses', () {
      final result = _stripper({'kalem', 'kalemda'}).analyze('kalemdan');
      expect(result.first.harmonyViolation, isFalse);
      expect(result.last.harmonyViolation, isTrue);
    });

    test('output is deterministic', () {
      final s = _stripper({'kalem', 'kale', 'kalemler'});
      final a = s.analyze('kalemlerimizden').map((c) => c.toString()).toList();
      final b = s.analyze('kalemlerimizden').map((c) => c.toString()).toList();
      expect(a, b);
    });
  });

  group('root repairs', () {
    StripCandidate first(Set<String> roots, String word) =>
        _stripper(roots).analyze(word).first;

    test('kitabı -> kitap through the voicing key', () {
      final c = first({'kitap'}, 'kitabı');
      expect(c.root, 'kitap');
      expect(c.suffixes, ['ı']);
      expect(c.rules, isNot(contains('softening-reversal')));
    });

    test('b and p spellings share one key in both directions', () {
      expect(first({'kitab'}, 'kitâbı').root, 'kitap');
      expect(first({'kitab'}, 'kitapta').root, 'kitap');
      expect(first({'kitap'}, 'kitabdan').root, 'kitap');
      expect(
          _stripper({'kitap', 'kitab'}).analyze('kitabı').single.root, 'kitap');
    });

    test('t/d, k/g, ç/c spellings share one key', () {
      expect(first({'ahmed'}, 'ahmete').root, 'ahmet');
      expect(first({'reng'}, 'renkler').root, 'renk');
      expect(first({'ağac'}, 'ağaçta').root, 'ağaç');
    });

    test('voicing is only folded at syllable ends', () {
      expect(latinVoicingKey('kitâb'), 'kitap');
      expect(latinVoicingKey('kitabı'), 'kitabı');
      expect(latinVoicingKey('kütübhâne'), 'kütüphane');
      expect(latinVoicingKey('dal'), 'dal');
    });

    test('rengi -> renk (ng -> nk)', () {
      expect(first({'renk'}, 'rengi').root, 'renk');
    });

    test('çocuğu -> çocuk', () {
      expect(first({'çocuk'}, 'çocuğu').root, 'çocuk');
    });

    test('ağacı -> ağaç', () {
      expect(first({'ağaç'}, 'ağacı').root, 'ağaç');
    });

    test('ağzı -> ağız via vowel reinsertion', () {
      final c = first({'ağız'}, 'ağzı');
      expect(c.root, 'ağız');
      expect(c.rules.first, 'vowel-drop-reinsert');
    });

    test('şehri -> şehir', () {
      expect(first({'şehir'}, 'şehri').root, 'şehir');
    });

    test('kaydı -> kayıt via reinsertion and softening reversal', () {
      final c = first({'kayıt'}, 'kaydı');
      expect(c.root, 'kayıt');
      expect(c.rules.first, 'vowel-drop-reinsert');
    });

    test('hakkı -> hak via geminate reduction', () {
      final c = first({'hak'}, 'hakkı');
      expect(c.root, 'hak');
      expect(c.rules.first, 'geminate-reduction');
    });

    test('hakkı -> hakk when the data keeps the geminate', () {
      expect(first({'hakk'}, 'hakkı').root, 'hakk');
    });

    test('reddi -> ret via geminate reduction and softening reversal', () {
      expect(first({'ret'}, 'reddi').root, 'ret');
    });

    test('hâli -> hal with inverse harmony flagged', () {
      final c = first({'hal'}, 'hâli');
      expect(c.root, 'hal');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, contains('inverse-harmony'));
    });

    test('saati -> saat with inverse harmony flagged', () {
      final c = first({'saat'}, 'saati');
      expect(c.root, 'saat');
      expect(c.harmonyViolation, isTrue);
    });

    test('repairs only apply before a vowel-initial suffix', () {
      expect(_stripper({'ağız'}).analyze('ağzdan'), isEmpty);
      expect(_stripper({'şehir'}).analyze('şehrde'), isEmpty);
    });

    test('repairs never create roots from non-boundaries', () {
      expect(_stripper({'ağ', 'ağı', 'ağzı'}).analyze('ağzı'), isEmpty);
    });
  });

  group('apostrophe', () {
    test("Kalem'den -> kalem with apostrophe", () {
      final c = stripper.analyze("Kalem'den").single;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['den']);
      expect(c.apostrophe, isTrue);
      expect(c.rules, ['apostrophe', 'abl']);
    });

    test('typographic apostrophe is recognized', () {
      expect(stripper.analyze('Kalem’den').single.apostrophe, isTrue);
    });

    test('analyses not aligned with the apostrophe are dropped', () {
      final result = _stripper({'kalem', 'kale'}).analyze("Kalem'den");
      expect(result.map((c) => c.root), ['kalem']);
    });

    test('an apostrophe inside the root is not a boundary', () {
      final c = _stripper({'talim'}).analyze("ta'limi").single;
      expect(c.root, 'talim');
      expect(c.apostrophe, isFalse);
    });
  });

  group('verbs', () {
    final verbs = _stripper({
      'yazmak',
      'gitmek',
      'anlamak',
      'beklemek',
      'okumak',
      'söylemek',
    });

    StripCandidate first(String word) => verbs.analyze(word).first;

    test('yazıyor -> yazmak', () {
      final c = first('yazıyor');
      expect(c.root, 'yazmak');
      expect(c.suffixes, ['ıyor']);
      expect(c.rules, ['verb-infinitive', 'prog']);
    });

    test('yazmıyor -> yazmak with narrowed negation', () {
      final c = first('yazmıyor');
      expect(c.suffixes, ['mı', 'yor']);
      expect(c.rules, ['verb-infinitive', 'neg', 'prog']);
    });

    test('yazdım -> yazmak with short person', () {
      final c = first('yazdım');
      expect(c.suffixes, ['dı', 'm']);
      expect(c.rules, ['verb-infinitive', 'past', 'pers1sg']);
    });

    test('yazmayacaktım -> yazmak', () {
      final c = first('yazmayacaktım');
      expect(c.root, 'yazmak');
      expect(c.suffixes, ['ma', 'yacak', 'tı', 'm']);
    });

    test('yazmışız and yazacağım -> yazmak', () {
      expect(first('yazmışız').root, 'yazmak');
      expect(first('yazacağım').root, 'yazmak');
    });

    test('short person ending requires past or conditional', () {
      expect(verbs.analyze('yazmışk'), isEmpty);
    });

    test('gidiyor -> gitmek through the voicing key', () {
      final c = first('gidiyor');
      expect(c.root, 'gitmek');
      expect(c.rules, ['verb-infinitive', 'prog']);
    });

    test('anlıyor, bekliyor, söylüyor -> progressive narrowing', () {
      final c = first('anlıyor');
      expect(c.root, 'anlamak');
      expect(c.rules.first, 'progressive-narrowing');
      expect(first('bekliyor').root, 'beklemek');
      expect(first('söylüyor').root, 'söylemek');
    });

    test('okur and yazmaz -> aorist', () {
      expect(first('okur').root, 'okumak');
      final c = first('yazmaz');
      expect(c.root, 'yazmak');
      expect(c.rules, ['verb-infinitive', 'neg-aor']);
    });

    test('participles and verbal nouns take nominal suffixes', () {
      final c = first('yazdığım');
      expect(c.root, 'yazmak');
      expect(c.suffixes, ['dığ', 'ım']);
      expect(first('yazmaktan').suffixes, ['tan']);
      expect(_stripper({'yaz'}).analyze('yazmaktan'), isEmpty);
      expect(_stripper({'yazmak'}).analyze('yazmağa').single.suffixes, ['a']);
    });

    test('infinitive headword itself returns empty list', () {
      expect(verbs.analyze('yazmak'), isEmpty);
    });

    test('the suffix limit covers the longest Turkish word', () {
      final long = LatinSuffixStripper((k) => k == 'muvaffakiyet');
      expect(long.maxSuffixes, 15);
      final c = long.analyze(
        'muvaffakiyetsizlikleştiricileştireveremeyeceklerimizdenmiş',
      );
      expect(c.single.suffixes, hasLength(15));
      expect(c.single.root, 'muvaffakiyet');
    });

    test('tense suffixes do not follow nominal suffixes', () {
      expect(verbs.analyze('yazlardı'), isEmpty);
      expect(verbs.analyze('yazlarıyor').where((c) => c.root == 'yazmak'),
          isEmpty);
    });
  });

  group('copula persons and -ki', () {
    test('kalemdeydim -> kalem', () {
      final c = stripper.analyze('kalemdeydim').single;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['de', 'ydi', 'm']);
      expect(c.rules, ['loc', 'cop-past', 'buffer-y', 'pers1sg']);
    });

    test('kalemdeki and kalemdekiler -> kalem', () {
      final c = stripper.analyze('kalemdeki').single;
      expect(c.suffixes, ['de', 'ki']);
      expect(c.rules, ['loc', 'rel-ki']);
      expect(stripper.analyze('kalemdekiler').single.suffixes,
          ['de', 'ki', 'ler']);
    });

    test('evdekini -> ev with pronominal n after -ki', () {
      final c = stripper.analyze('evdekini').single;
      expect(c.root, 'ev');
      expect(c.suffixes, ['de', 'ki', 'ni']);
    });

    test('kalemki -> kalem with the conjunction ki', () {
      final c = stripper.analyze('kalemki').single;
      expect(c.root, 'kalem');
      expect(c.rules, ['conj-ki']);
    });

    test('relative -ki wins over the conjunction after a locative', () {
      expect(stripper.analyze('kalemdeki').single.rules, ['loc', 'rel-ki']);
    });
  });

  group('Persian and Arabic morphology', () {
    test('şairan -> şair via Persian plural', () {
      final c = _stripper({'şair'}).analyze('şâirân').single;
      expect(c.root, 'şair');
      expect(c.rules, ['persian-plural-an']);
    });

    test('bendegân -> bende', () {
      expect(_stripper({'bende'}).analyze('bendegân').single.root, 'bende');
    });

    test('kelimât -> kelime via singular restoration', () {
      final c = _stripper({'kelime'}).analyze('kelimât').single;
      expect(c.root, 'kelime');
      expect(c.rules, ['singular-restore', 'arabic-plural-at']);
    });

    test('harekât -> hareket and hayvanat -> hayvan', () {
      expect(_stripper({'hareket'}).analyze('harekât').single.root, 'hareket');
      expect(_stripper({'hayvan'}).analyze('hayvanat').single.root, 'hayvan');
    });

    test('Arabic plurals take Turkish suffixes', () {
      final c = _stripper({'tahkik'}).analyze('tahkikatı').single;
      expect(c.suffixes, ['at', 'ı']);
    });

    test('müminîn -> mümin, Turkish analysis wins on the same root', () {
      final c = _stripper({'mümin'}).analyze('mü\'minîn').single;
      expect(c.root, 'mümin');
    });

    test('foreign analyses rank after Turkish ones', () {
      final result = _stripper({'kelim', 'kelimat'}).analyze('kelimatın');
      expect(result.map((c) => c.root), ['kelimat', 'kelim']);
    });

    test('izafet is stripped only at a hyphen', () {
      final c = _stripper({'kelam'}).analyze('kelâm-ı').single;
      expect(c.root, 'kelam');
      expect(c.rules, ['izafet']);
      expect(c.apostrophe, isFalse);
      expect(_stripper({'dünya'}).analyze('dünyâ-yı').single.rules,
          ['izafet', 'buffer-y']);
    });

    test('Turkish suffixes are not stripped at a hyphen', () {
      expect(_stripper({'kelam'}).analyze('kelâm-dan'), isEmpty);
    });
  });

  group('known gaps closed', () {
    final verbs = _stripper({'yazmak', 'okumak', 'görmek', 'bilmek'});

    test('multi-word light-verb compounds: cezb etti -> cezb etmek', () {
      final s = _stripper({'cezbetmek'});
      expect(s.analyze('cezb etti').single.root, 'cezbetmek');
      final c = s.analyze('cezb ediyor').single;
      expect(c.root, 'cezbetmek');
    });

    test('voice: passive, causative, reciprocal', () {
      expect(verbs.analyze('yazıldı').first.rules,
          ['verb-infinitive', 'voice-pass', 'past']);
      expect(verbs.analyze('okundu').map((c) => c.root),
          isNot(contains('okumak')));
      expect(verbs.analyze('bilindi').first.root, 'bilmek');
      expect(verbs.analyze('yazdırmadı').first.suffixes, ['dır', 'ma', 'dı']);
      expect(verbs.analyze('yazdırıldı').first.suffixes, ['dır', 'ıl', 'dı']);
      expect(verbs.analyze('görüştük').first.root, 'görmek');
    });

    test('a lexicalized voice form wins when it is a headword', () {
      final c = _stripper({'yazmak', 'yazdırmak'}).analyze('yazdırdı').first;
      expect(c.root, 'yazdırmak');
    });

    test('voice suffixes need a verbal context', () {
      expect(_stripper({'kalem'}).analyze('kalemildi'), isEmpty);
    });

    test('imperative and optative', () {
      expect(verbs.analyze('yazınız').map((c) => c.root), contains('yazmak'));
      expect(verbs.analyze('okuyun').first.rules,
          ['verb-infinitive', 'imp2pl', 'buffer-y']);
      expect(
          verbs.analyze('yazsın').first.rules, ['verb-infinitive', 'imp3sg']);
      expect(
          verbs.analyze('yazalım').first.rules, ['verb-infinitive', 'opt1pl']);
    });

    test('temporal -kü attaches directly', () {
      final s = _stripper({'dün', 'bugün'});
      expect(s.analyze('dünkü').single.rules, ['rel-ki']);
      expect(s.analyze('bugünküler').single.suffixes, ['kü', 'ler']);
      expect(s.analyze('dünkünü').single.suffixes, ['kü', 'nü']);
    });

    test('agentive -(y)IcI derives from verbs', () {
      final c = verbs.analyze('yazıcılar').first;
      expect(c.root, 'yazmak');
      expect(c.suffixes, ['ıcı', 'lar']);
    });

    test('ties on the same root prefer the innermost slot', () {
      final c = _stripper({'kalem'}).analyze('kalemim').single;
      expect(c.rules, ['poss1sg']);
    });

    test('a word-final -Ir or -Ar is the aorist, not a bare causative', () {
      expect(_stripper({'kalmak'}).analyze('kalır').single.rules,
          ['verb-infinitive', 'aor']);
      expect(_stripper({'çıkmak'}).analyze('çıkar').single.rules,
          ['verb-infinitive', 'aor']);
    });
  });

  group('Ottoman orthography and Persian/Arabic derivation', () {
    test('separately written copula: kalem idi, kapı imiş, kalem iken', () {
      final c = stripper.analyze('kalem idi').single;
      expect(c.root, 'kalem');
      expect(c.rules, ['cop-past']);
      expect(stripper.analyze('kalem idim').single.suffixes, ['idi', 'm']);
      expect(stripper.analyze('kapı imiş').single.root, 'kapı');
      expect(stripper.analyze('kalem ise').single.root, 'kalem');
      expect(stripper.analyze('kalem iken').single.root, 'kalem');
    });

    test('separately written ile', () {
      expect(stripper.analyze('kalem ile').single.rules, ['ins']);
    });

    test('nisbe -iyye / -iyet', () {
      expect(_stripper({'insan'}).analyze('insaniyet').single.root, 'insan');
      expect(_stripper({'hür'}).analyze('hürriyet').single.root, 'hür');
      expect(_stripper({'osman'}).analyze('osmaniye').single.root, 'osman');
    });

    test('Persian derivational suffixes', () {
      expect(
          _stripper({'dost'}).analyze('dostâne').single.rules, ['persian-ane']);
      expect(_stripper({'dahi'}).analyze('dâhiyâne').single.rules,
          ['persian-ane', 'buffer-y']);
      expect(_stripper({'gül'}).analyze('gülistân').single.root, 'gül');
      expect(_stripper({'günah'}).analyze('günahkârlar').single.suffixes,
          ['kar', 'lar']);
      expect(_stripper({'dehşet'}).analyze('dehşetnâk').single.root, 'dehşet');
      expect(_stripper({'paşa'}).analyze('paşazâde').single.root, 'paşa');
    });

    test('a headword compound beats a Persian-suffix analysis', () {
      final result = _stripper({'kitab', 'kitabhane'}).analyze('kitabhaneler');
      expect(result.first.root, 'kitaphane');
    });

    test('no single-letter voice suffixes', () {
      final verbs = _stripper({'okumak', 'beklemek'});
      expect(verbs.analyze('okuttu').map((c) => c.root),
          isNot(contains('okumak')));
      expect(verbs.analyze('bekletti').map((c) => c.root),
          isNot(contains('beklemek')));
    });
  });

  group('cases found in the UD Ottoman treebanks', () {
    test('izafet after a vowel: manzara-i, icma-ı', () {
      expect(
          _stripper({'manzara'}).analyze('manzara-i').single.rules, ['izafet']);
      expect(_stripper({'icma'}).analyze('icma-ı').single.root,
          latinVoicingKey('icma'));
    });

    test('potential and abilitative: olabilir, olamaz, olamayacağı', () {
      final s = _stripper({'olmak'});
      expect(s.analyze('olabilir').first.root, 'olmak');
      expect(s.analyze('olamaz').first.rules,
          ['verb-infinitive', 'pot', 'neg-aor']);
      expect(s.analyze('olamayacağı').first.root, 'olmak');
      expect(s.analyze('olaydı').map((c) => c.rules),
          everyElement(isNot(contains('pot'))));
    });

    test('old Ottoman forms: işidicek, itdügi, iderlerdi', () {
      expect(_stripper({'işitmek'}).analyze('işidicek').first.root, 'işitmek');
      final it = _stripper({'itmek'});
      expect(it.analyze('itdügi').first.root, 'itmek');
      expect(it.analyze('iderlerdi').first.suffixes, ['er', 'ler', 'di']);
    });

    test('irregular stems: suyunu, diyor, yiyor', () {
      expect(_stripper({'su'}).analyze('suyunu').first.root, 'su');
      expect(_stripper({'demek'}).analyze('diyor').first.root, 'demek');
      expect(_stripper({'yemek'}).analyze('yiyorlar').first.root, 'yemek');
    });
  });
}
