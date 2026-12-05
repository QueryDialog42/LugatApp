# Ek Ayıklayıcı (Suffix Stripper)

Bu belge `packages/lugat_core` paketindeki kural tabanlı ek ayıklayıcıları anlatır:

- `LatinSuffixStripper`: `lib/src/latin_suffix_stripper.dart` (motor) ve `lib/src/latin_suffixes.dart` (ek tablosu)
- `ArabicSuffixStripper`: `lib/src/arabic_suffix_stripper.dart` (motor) ve `lib/src/arabic_suffixes.dart` (ek tablosu)
- Ortak tipler `lib/src/suffix_types.dart` dosyasındadır: `SuffixSlot`, `PersonKind`, `RootExists`, `StripCandidate`.

Amaç: kullanıcının yazdığı çekimli sözcükten (`kitâbı`, `kalemlerimizden`, `كتابلردن`) sözlükte bulunan **kökü** bulmak.

## 1. Temel ilkeler

- **Veritabanında yalnızca kökler durur.** Çekimli biçimler asla üretilip saklanmaz; sorgu anında kurallarla çözülür.
- **Her kök adayı doğrulanır.** Doğrulama `exists(key)` ile yapılır. Sözlükte olmayan aday döndürülmez.
- **Girdinin kendisi asla aday değildir.** Tam eşleşmeyi arama katmanı ayrıca ele alır.
- **Kör kesme yoktur.** Yalnızca ek sınırlarında kök sorgulanır. Testler (`no blind truncation`) `kalemden` için `kalemd`, `kal`, `ka` gibi ara dizgilerin hiç sorgulanmadığını kanıtlar.
- **Fiil kökleri mastarla döner.** Sözlük başlıkları mastardır (`yazmak`). Fiil gövdesi `gövde + mAk` olarak doğrulanır ve döndürülür; Arapça yazıda `+مک` / `+مق`.
- **Aday kimliği kök anahtarıdır.** Aynı köke giden birden çok çözümlemeden yalnızca en iyi sıralananı kalır.

### Anahtar uzayları

| Ayıklayıcı | Kök anahtarı | Not |
| --- | --- | --- |
| Latin | `latinVoicingKey` | `kitâb` → `kitap`, `reng` → `renk`. kitab/kitap, t/d, g/k, c/ç eşleşir; gösterim kaynağın yazımını korur. |
| Arapça | `arabicRootKey` | Gevşek Arapça anahtar, boşluksuz. Osmanlıca ekleri ve ek-fiili çoğu zaman ayrı yazar (`ويرمه دن`, `قلم ایدی`). |

Sınır tespiti (kesme işareti, izafet tireli yazımı) anahtardan değil **ham girdiden** okunur, çünkü `latinAccentKey` bu işaretleri siler.

## 2. Ek yuvaları (slot)

Ekler sağdan sola, en dıştan içe doğru soyulur. Yuva sırası, dıştan içe:

| # | Yuva (`SuffixSlot`) | Örnek (Latin) |
| --- | --- | --- |
| 1 | `conj` | bağlaç `ki` (`kalemki`) |
| 2 | `person` | -(y)Im, -sIn, -m, -n, -k, -lAr |
| 3 | `copTense` | -DIr, -(y)DI, -(y)mIş, -(y)sA, -(y)ken; ayrı yazılmış `idi`, `imiş`, `ise`, `iken` |
| 4 | `innerPerson` | ek-fiilden önceki 3. çoğul -lAr (`iderlerdi`) |
| 5 | `caseMarker` | -DAn, -DA, -(y)A, -(y)I, -(n)In, -(y)lA, `ile`, -CA, izafet |
| 6 | `possessive` | -(I)m, -(I)n, -(s)I, -(I)mIz, -(I)nIz, -lArI |
| 7 | `plural` | -lAr; Farsça -ân/-gân; Arapça -ât/-ûn/-în |
| 8 | `ki` | ilgi -ki, zaman -kü |
| 9 | `derivational` | -lI, -sIz, -lIk, -CI; nisbe -iyye/-iyet; Farsça yapım ekleri |
| 10 | `nominalizer` | sıfat-fiil, isim-fiil, mastar, zarf-fiil, -(y)IcI, eski -IcAk |
| 11 | `tense` | -(I)yor, -DI, -mIş, -(y)AcAk, geniş zaman, -sA, -mAlI, emir/istek |
| 12 | `negation` | -mA (-mI yalnızca -yor önünde) |
| 13 | `voice` | edilgen, ettirgen, işteş, -(y)Abil, -(y)Iver, yeterlik -(y)A |

Yuva geçişleri:

- `derivational` ve `voice` kendini tekrarlayabilir.
- `ki` soyulduktan sonra içeride yeniden durum/iyelik/çokluk gelebilir (`evdekilerden`).
- `nominalizer` zaman yuvasını atlar; içinde yalnızca olumsuzluk ve çatı olabilir.
- Diğer yuvalar en fazla bir kez kullanılır.

### Kısıtlar (`_State.allows`)

1. **Zamir n'li durum ekleri** (-nDAn, -nDA, -nA, -nI, -nCA) yalnızca 3. kişi iyelikten sonra gelir.
2. **Kısa kişi ekleri** (-m, -n, -k, -nIz) yalnızca geçmiş zaman ve şart ekinden sonra gelir. Uzun kişi ekleri bu ikisinden sonra gelemez.
3. **3. çoğul -lAr** (kişi eki olarak) yalnızca bir zaman ekinden veya ek-fiilden sonra gelir.
4. **Zaman eki** bir isim ekinin (durum, iyelik, çokluk, -ki, yapım) içinde yer alamaz.
5. **Olumsuzluk ve çatı ekleri** yalnızca fiil bağlamında soyulur.
6. **-ki**, içinde bulunma veya ilgi hâli ister; bir sözcükte en fazla bir kez soyulur. Zaman -kü doğrudan köke bağlanır (`dünkü`).
7. **Yeterlik -(y)A** yalnızca olumsuzluk ekinin önünde gelir (`gelemez`).
8. **Yabancı ek Türkçe fiil yapısını sarmaz** (2026-12-05). Farsça/Arapça bir ek (çoğul, nisbe, Farsça yapım, izafet) soyulduktan sonra içeride `nominalizer` veya daha iç bir yuva soyulamaz. Örnek: `كلمات` → yalnızca `كلمه`; `كلمك` (gelmek) + -mA + -ât reddedilir. Latin karşılığı: `gelmeât` → aday yok.
9. **Yalnızca dış ek önünde geçerli yazımlar** (`needsOuter`/`vowelFollows`). Örnekler: -lIğ, -DIğ, -(y)AcAğ ve Arapça yazımdaki kısalmış biçimler (`س`, `د`, `م`, `غ`) ancak arkalarından başka bir ek geliyorsa soyulur.

Üst sınırlar: Latin `maxSuffixes: 4`, Arapça `maxSuffixes: 3`; ikisinde de `minRootLength: 2` (mastar eki hariç).

## 3. Latin ayıklayıcı

### Şablonlar

Ekler, büyük harfli ses birimleriyle (arşifonem) yazılmış şablonlardır:

| Simge | Açılım |
| --- | --- |
| `A` | a / e |
| `I` | ı / i / u / ü |
| `D` | d / t |
| `C` | c / ç |
| `(y)`, `(n)`, `(s)` | kaynaştırma ünsüzü; yalnızca ünlüden sonra bulunur |
| `(I)`, `(A)` | bağlantı ünlüsü; yalnızca ünsüzden sonra bulunur |

### Ünlü uyumu ve ünsüz benzeşmesi

Önce katı uyum ve benzeşme denenir. Uymayan ama sözlükte kökü bulunan çözümlemeler `harmonyViolation = true` ile döner ve kurallarına şunlardan biri eklenir:

- `harmony-relaxed`
- `inverse-harmony`
- `voicing-relaxed`

Kaynaştırma ünsüzleri ve bağlantı ünlüleri hiçbir zaman gevşetilmez.

### Kök onarımları

Onarımlar yalnızca ünlüyle başlayan bir ekten önce uygulanır.

| Kural | Örnek |
| --- | --- |
| `softening-reversal` | kitabı → kitap, rengi → renk |
| `vowel-drop-reinsert` | ağzı → ağız |
| `geminate-reduction` | hakkı → hak |
| `buffer-y-root` | suyu → su |
| `progressive-narrowing` | anlıyor → anlamak, diyor → demek, yiyor → yemek |
| `singular-restore` | kelimât → kelime (-ât önünde -e / -et geri eklenir) |

### Diğer kapsam

- **Ek-fiil**: bitişik yazım ve ayrı yazılmış `idi`, `imiş`, `ise`, `iken`, `ile`.
- **Bağlaç `ki`**: `kalemki` → `kalem` (`conj-ki`). Ürün kararı: `ki` bağlaç maddesi yalnızca kullanıcı onu ayrıca yazdıysa gösterilir.
- **Fiil zinciri**:
  - zamanlar, olumsuzluk, -(y)Abil, yeterlik
  - en az iki harfli çatı ekleri
  - emir/istek
  - sıfat-fiil ve isim-fiiller
  - -(y)IcI, eski -IcAk
  - eski yazımda g ile yazılmış ön ğ (`itdügi`)
  - ek-fiil önünde 3. çoğul (`iderlerdi`)
- **İzafet** yalnızca tire varsa soyulur (`kelâm-ı`, `manzara-i`).
- **Kesme işareti** sınırı ham girdiden okunur (`Kalem'den`).
- **Tek harfli çatı ekleri** (edilgen -n, ettirgen -t) kullanıcı kararıyla kaldırıldı. Dilbilgisinin gerektirdiği diğer tek harfli ekler kaldı: -m, -n, -k ve geniş zaman -r.

## 4. Arapça yazım ayıklayıcı

Osmanlıca yazım ünlü uyumunu ve ötümlülüğü göstermez. Bu yüzden her ek, gözlenen **gerçek yazımlarının listesi** olarak tutulur (tam ve eksik yazım). Liste UD Ottoman Turkish BOUN ağaç bankasından `tool/ud_suffix_stats.dart` ile çıkarıldı.

### Yazım özellikleri

- **ڭ yerine ک** yazımı da kabul edilir.
- **Yazılmayan iyelik ünlüsü**: n'li durum ekinden önce iyelik ünlüsü yazılmayabilir (`كوزندن`, `حالنه`).
- **Eksik yazılmış 3. iyelik `س`**: yalnızca n'li durumdan önce (`آراسنده`).
- **Ünsüz yumuşaması yazıda görünür**; `softening-reversal` onarımı geri çevirir: `د→ت`, `غ→ق`, `ج→چ`, `ب→پ` (`ایدن` → `ایتمک`).
- **Sondaki ه eke girince ا yazılabilir**; `final-he-restore` onarımı geri çevirir (`صیراده` → `صیره`).
- **-ات** soyulunca tekil kök `ه` / `ت` eklenerek de denenir (`singular-restore`): `كلمات` → `كلمه`.
- **-یور önünde düşmüş gövde ünlüsü** `ه` / `ا` eklenerek geri getirilir (`progressive-narrowing`).
- **Eksik yazılmış olumsuzluk `م`** yalnızca dış ek önünde soyulur.
- **Tek harfli sıfat-fiil eki `ن`** (-en; `ایدن`) tutuldu. Kullanıcı 2026-12-05'te onayladı. Bu ek olmadan BOUN'da `eden` 23 kez kaçırılıyordu (ölçülmüş).

## 5. Sıralama

Adaylar şu ölçütlerle sıralanır; her ölçüt yalnızca öncekiler eşitse devreye girer.

| # | Ölçüt | Latin | Arapça |
| --- | --- | --- | --- |
| 1 | Kesme/tire sınırına hizalı olan önce | ✓ | — |
| 2 | Uyum/benzeşme ihlali olmayan önce | ✓ | — |
| 3 | Türkçe ekli çözümleme Farsça/Arapça ekliden önce | ✓ | ✓ |
| 4 | Daha az ek | ✓ | ✓ |
| 5 | Daha uzun kök | ✓ | ✓ |
| 6 | Alfabetik kök | ✓ | ✓ |
| 7 | Daha az kök onarımı | ✓ | ✓ |
| 8 | Daha iç yuva | ✓ | ✓ |
| 9 | Ek/kural metni | ✓ | ✓ |

Aynı kök için birden çok çözümleme olduğunda kural etiketlerini bu sıralama belirler. Etiketler bilgi amaçlıdır; doğruluğu garanti edilmez.

Bu sıralama yalnızca ayıklayıcının **kendi adayları** içindir. Arama sonuçlarının nihai sıralaması ayrıca önerilip kullanıcıya onaylatılacak.

## 6. Komut satırı araçları

```
cd packages/lugat_core
fvm dart run bin/export_keys.dart      # merged.jsonl → data/staging/keys/{latin_voicing,arabic_root}.txt
fvm dart run bin/strip.dart kitâbı قلمدن     # her sözcük için JSON aday listesi
```

- `export_keys.dart`, `data/staging/merged.jsonl` dosyasından kök anahtar kümelerini üretir.
  - Latin anahtarları `latin[]`, `latin_display` ve Latin başlıklardan gelir.
  - Arapça anahtarları `arabic_script` ve Arapça başlıklardan gelir.
  - Ölçülen değerler (2026-12-05): 8.374 madde; 7.636 Latin, 7.858 Arapça anahtar.
  - Arapça anahtarlardan 36'sı İngilizce Vikisözlük'ten doldurulmuş maddelerden gelir ve insan doğrulaması bekler.
- `strip.dart`, girdinin yazısına göre (Arapça/Latin) ayıklayıcı seçer. Her sözcük için `key`, `exactRoot`, `existsCalls` ve `candidates` alanlarını yazdırır.

## 7. Derlem ölçümü

Komut:

```
fvm dart run tool/ud_eval.dart ../../data/raw/ud_ota_boun/*.conllu ../../data/raw/ud_ota_dudu/*.conllu
```

Değerlendirmede kök kümesi derlemin kendi lemmalarıdır, gerçek sözlük verisi değildir. Ölçüm 2026-12-05'te, kısıt 8 eklendikten sonra yapıldı:

| Ayıklayıcı | Çekimli belirteç | Kök bulundu | İlk sırada | Aday yok |
| --- | --- | --- | --- | --- |
| Latin BOUN | 3.567 | %97,2 | %92,9 | %1,8 |
| Latin DUDU | 11.192 | %93,2 | %87,7 | %5,8 |
| Arapça BOUN | 1.362 | %85,7 | %82,8 | %12,4 |

- Kısıt 8'den önce Arapça BOUN %85,9 / %83,0 idi. Fark yaklaşık 3 belirteçtir. Bunlar yanlış bir çözümlemeyle tesadüfen doğru köke ulaşan örneklerdir; örneğin `اولنان` = ol-an + Farsça -ân (`olanân`). Doğru çözümleme (ol-un-an) tek harfli edilgen `ن` gerektirir; bu ek kullanıcı kararıyla yok.
- En kötü durum hızı (masaüstü JIT): sözcük başına 0,09–0,46 ms ve 8–24 `exists()` çağrısı. Bu ölçüm kısıt 8'den önce yapıldı; yeniden ölçülmedi.

## 8. Bilinen sınırlar

1. **Arapça kırık çoğullar** (küffâr → kâfir, ulemâ → âlim) ek değil kalıp değişimidir; ayıklayıcının işi değildir. Vikisözlük bunların çoğunu ayrı başlık olarak verir. Kırık çoğul **üretilmez**.
2. **Tam/eksik yazım farkları** (`شمدی`/`شیمدی`, `چالیشیور`/`چالشمق`) iskelet aramasının işidir. Veritabanı kurulunca doğrulanacak.
3. **Ünlüyle biten gövdelerde edilgen -n / ettirgen -t** (`yuvarlandı`, `denilen`, `okundu`) kaçırılır. Bu, kullanıcının açık kararıdır. Ölçülen bedel: BOUN'da yaklaşık 10 belirteç.
4. **Çok ekli sözcükler**: 3'ten (Arapça) veya 4'ten (Latin) fazla eki olanlar kaçırılır (`اولهمایهجغی`, `etrafındakilerin`). Sınırı yükseltmek açık bir seçenektir; önce hız ve gürültü ölçülmeli.
5. **Ele alınmayanlar**:
   - Farsça önekler (bî-, nâ-)
   - Arapça harf-i tarif el-/'l- (fi'l-hakika)
   - ünsüzle biten zaman sözcüklerinde -ki (`sabahki`)
   - zamir biçimleri (`benimki`)
6. **Kaynağa dayanmayan Farsça ekler**:
   - Bellekten eklenenler (**doğrulanmadı**): -nâk, -zâde, -vâr, -bâz, -keş, -perest, -şinâs.
   - Kaynakla doğrulananlar: -âne, -dâr, -gâh, -istân, -kâr, -zâr.
7. **Eksik veri yanlış çözümleme doğurabilir.** Kök sözlükte yoksa ayıklayıcı, var olan daha kısa bir köke dilbilgisel olarak geçerli ama anlamca yanlış bir çözümleme bulabilir.
   - Örnek: `قلم` veride yok, bu yüzden `قلمدن` → `قل` (gûl) + `م` + `دن` döner.
   - Aynı nedenle `kalem` de veride yok; `kalemlerimizden` ve `kalemki` için aday çıkmaz.
8. **Veri küçük** (~8,4 bin madde). Pek çok çağdaş başlık yok: `kalem`, `kitap`, `hak` yok; `kitâb`, `hakk` var. 186 maddenin Arapça yazımı yok.
